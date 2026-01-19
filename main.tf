# Configure the Azure Provider
terraform {
  required_version = ">= 1.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

# Create Azure Resource Group
resource "azurerm_resource_group" "rg" {
  name     = var.rg_name
  location = var.rg_location
}

# App Service Plan (replaces deprecated azurerm_app_service_plan)
resource "azurerm_service_plan" "asp" {
  name                = var.app_svc_plan
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  os_type             = "Linux"
  sku_name            = var.app_svc_plan_sku
}

# Linux Web App (replaces deprecated azurerm_app_service)
resource "azurerm_linux_web_app" "apsvc" {
  name                = var.app_svc_name
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  service_plan_id     = azurerm_service_plan.asp.id

  site_config {
    application_stack {
      dotnet_version = "8.0"
    }

    /* 
    App Service access limited to FrontDoor Only using service tag
    https://docs.microsoft.com/en-us/azure/frontdoor/front-door-faq#how-do-i-lock-down-the-access-to-my-backend-to-only-azure-front-door
    */
    ip_restriction_default_action = "Deny"

    ip_restriction {
      name        = "AllowFrontDoor"
      service_tag = "AzureFrontDoor.Backend"
      priority    = 100
      action      = "Allow"
      headers {
        x_azure_fdid = [azurerm_cdn_frontdoor_profile.fd_profile.resource_guid]
      }
    }
  }

  app_settings = {
  }
}

# Azure Front Door Standard/Premium Profile (replaces deprecated azurerm_frontdoor)
resource "azurerm_cdn_frontdoor_profile" "fd_profile" {
  name                = var.front_door_name
  resource_group_name = azurerm_resource_group.rg.name
  sku_name            = "Premium_AzureFrontDoor" # Required for WAF
}

# Front Door Endpoint
resource "azurerm_cdn_frontdoor_endpoint" "fd_endpoint" {
  name                     = var.front_door_name
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id
}

# Front Door Origin Group (replaces backend pool)
resource "azurerm_cdn_frontdoor_origin_group" "fd_origin_group" {
  name                     = "appOriginGroup"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id

  load_balancing {
    sample_size                 = 4
    successful_samples_required = 3
  }

  health_probe {
    path                = "/"
    protocol            = "Https"
    interval_in_seconds = 30
    request_type        = "HEAD"
  }

  session_affinity_enabled = false
}

# Front Door Origin (replaces backend)
resource "azurerm_cdn_frontdoor_origin" "fd_origin" {
  name                          = "appOrigin"
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.fd_origin_group.id

  enabled                        = true
  host_name                      = azurerm_linux_web_app.apsvc.default_hostname
  http_port                      = 80
  https_port                     = 443
  origin_host_header             = azurerm_linux_web_app.apsvc.default_hostname
  priority                       = 1
  weight                         = 1000
  certificate_name_check_enabled = true
}

# Front Door Route (replaces routing rule)
resource "azurerm_cdn_frontdoor_route" "fd_route" {
  name                          = "appRoute"
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.fd_endpoint.id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.fd_origin_group.id
  cdn_frontdoor_origin_ids      = [azurerm_cdn_frontdoor_origin.fd_origin.id]

  supported_protocols    = ["Http", "Https"]
  patterns_to_match      = ["/*"]
  forwarding_protocol    = "HttpsOnly"
  link_to_default_domain = true
  https_redirect_enabled = true

  cache {
    query_string_caching_behavior = "UseQueryString"
    compression_enabled           = true
    content_types_to_compress     = ["text/html", "text/javascript", "text/css", "application/javascript", "application/json"]
  }
}

# Front Door WAF Policy (replaces deprecated azurerm_frontdoor_firewall_policy)
resource "azurerm_cdn_frontdoor_firewall_policy" "fd_waf_policy" {
  name                              = "demowafpolicy"
  resource_group_name               = azurerm_resource_group.rg.name
  sku_name                          = azurerm_cdn_frontdoor_profile.fd_profile.sku_name
  enabled                           = true
  mode                              = "Prevention"
  custom_block_response_status_code = 403
  custom_block_response_body        = "YmxvY2tlZCBieSBmcm9udGRvb3I=" # base64 for "blocked by frontdoor"

  managed_rule {
    type    = "DefaultRuleSet"
    version = "1.0"
    action  = "Block"
  }

  managed_rule {
    type    = "Microsoft_BotManagerRuleSet"
    version = "1.0"
    action  = "Block"
  }
}

# Security Policy to associate WAF with Front Door endpoint
resource "azurerm_cdn_frontdoor_security_policy" "fd_security_policy" {
  name                     = "appSecurityPolicy"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.fd_profile.id

  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.fd_waf_policy.id

      association {
        domain {
          cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.fd_endpoint.id
        }
        patterns_to_match = ["/*"]
      }
    }
  }
}

# Outputs
output "frontdoor_endpoint_hostname" {
  description = "The hostname of the Front Door endpoint"
  value       = azurerm_cdn_frontdoor_endpoint.fd_endpoint.host_name
}

output "app_service_hostname" {
  description = "The default hostname of the App Service"
  value       = azurerm_linux_web_app.apsvc.default_hostname
}
