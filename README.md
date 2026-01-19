# Using Terraform to deploy and configure Azure Front Door Standard/Premium with an Azure App Service

This project provides end-to-end Terraform scripts for provisioning a WAF-enabled Azure Front Door Standard/Premium profile with an Azure Linux Web App backend, routing rules, and caching configuration.

## Features

- **Azure Front Door Premium** profile with Web Application Firewall (WAF) enabled
- **Azure Linux Web App** with .NET 8.0 runtime
- **App Service Plan** (Linux) with configurable SKU
- Front Door **origin group** with health probes and load balancing
- **Routing rules** with HTTPS redirect and caching enabled
- **WAF Policy** with managed rule sets (DefaultRuleSet and BotManagerRuleSet)
- **Security policy** associating WAF with the Front Door endpoint
- App Service **access restrictions** limiting traffic to Azure Front Door only (using service tag and Front Door ID header validation)

## Architecture

```
Internet → Azure Front Door (Premium + WAF) → Azure Linux Web App
```

## Getting Started

### Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) >= 1.0
- [Azure CLI](https://docs.microsoft.com/en-us/cli/azure/install-azure-cli)
- Azure subscription with appropriate permissions
- AzureRM Provider >= 4.0

### Installation

```shell
git clone https://github.com/Azure-Samples/frontdoor-appservice-vnet-terraform.git
cd frontdoor-appservice-vnet-terraform
```

### Configuration

Update `terraform.tfvars` with your values:

```hcl
subscription_id  = "<your-subscription-id>"
rg_name          = "terraform-rg"
rg_location      = "italynorth"
app_svc_plan     = "app-service-plan-linux"
app_svc_plan_sku = "P1v2"
app_svc_name     = "voting-app-service"
front_door_name  = "votingdemofd"
```

### Quickstart

There are [different ways](https://www.terraform.io/docs/providers/azurerm/guides/service_principal_client_secret.html) to authenticate with the Azure provider via Terraform. This example uses Azure CLI authentication.

```shell
az login
az account set -s <subscription_id>

terraform init
terraform validate
terraform plan
terraform apply
```

Alternatively, use a Service Principal:

```shell
az ad sp create-for-rbac --role="Contributor" --scopes="/subscriptions/<your-subscription-id>"

export ARM_SUBSCRIPTION_ID=<subscription-id>
export ARM_CLIENT_ID=<app-id>
export ARM_CLIENT_SECRET=<password>
export ARM_TENANT_ID=<tenant-id>

terraform init
terraform plan
terraform apply
```

## Deployed Resources

After running `terraform apply`, the following resources are created:

| Resource | Type | Description |
|----------|------|-------------|
| Resource Group | `azurerm_resource_group` | Container for all resources |
| App Service Plan | `azurerm_service_plan` | Linux-based hosting plan |
| Linux Web App | `azurerm_linux_web_app` | .NET 8.0 web application |
| Front Door Profile | `azurerm_cdn_frontdoor_profile` | Premium tier CDN profile |
| Front Door Endpoint | `azurerm_cdn_frontdoor_endpoint` | Public endpoint for traffic |
| Origin Group | `azurerm_cdn_frontdoor_origin_group` | Backend pool with health probes |
| Origin | `azurerm_cdn_frontdoor_origin` | App Service as backend |
| Route | `azurerm_cdn_frontdoor_route` | Routing rules with caching |
| WAF Policy | `azurerm_cdn_frontdoor_firewall_policy` | Managed WAF rules |
| Security Policy | `azurerm_cdn_frontdoor_security_policy` | WAF association |

## Outputs

| Output | Description |
|--------|-------------|
| `frontdoor_endpoint_hostname` | The hostname of the Front Door endpoint |
| `app_service_hostname` | The default hostname of the App Service |

## Configuration Details

### Front Door Profile (Premium)
- SKU: `Premium_AzureFrontDoor` (required for WAF)
- Endpoint with custom domain support

### Origin Group
- Health probe: HTTPS, HEAD request, 30-second interval
- Load balancing: 4 samples, 3 successful required
- Session affinity: Disabled

### Routing
- Supported protocols: HTTP and HTTPS
- Pattern: `/*`
- Forwarding protocol: HTTPS only
- HTTPS redirect: Enabled
- Caching: Enabled with query string caching

### WAF Policy
- Mode: Prevention
- Custom block response: 403 with "blocked by frontdoor" message
- Managed rules:
  - DefaultRuleSet 1.0
  - Microsoft_BotManagerRuleSet 1.0

### App Service Security
- Access restricted to Azure Front Door only via:
  - Service tag: `AzureFrontDoor.Backend`
  - X-Azure-FDID header validation (Front Door resource GUID)

## Validation

### From Azure Portal

- [x] Resource group created with specified name
- [x] App Service Plan (Linux) provisioned
- [x] Linux Web App with .NET 8.0 stack deployed
- [x] Front Door Premium profile created
- [x] WAF policy with managed rules (DefaultRuleSet_1.0, Microsoft_BotManagerRuleSet_1.0)
- [x] Origin group with health probes configured
- [x] Routing rule with HTTPS redirect and caching
- [x] Security policy associating WAF with endpoint
- [x] App Service access restricted to Front Door only

## Migration Notes

This project has been updated from the classic Azure Front Door resources to the new Azure Front Door Standard/Premium (CDN-based) resources:

| Deprecated Resource | New Resource |
|---------------------|--------------|
| `azurerm_frontdoor` | `azurerm_cdn_frontdoor_profile` + `azurerm_cdn_frontdoor_endpoint` |
| `azurerm_frontdoor_firewall_policy` | `azurerm_cdn_frontdoor_firewall_policy` |
| `azurerm_app_service_plan` | `azurerm_service_plan` |
| `azurerm_app_service` | `azurerm_linux_web_app` |
| Backend pools | `azurerm_cdn_frontdoor_origin_group` + `azurerm_cdn_frontdoor_origin` |
| Routing rules | `azurerm_cdn_frontdoor_route` |

## Resources

- [Azure Front Door Standard/Premium Terraform](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/cdn_frontdoor_profile)
- [Azure Front Door Documentation](https://docs.microsoft.com/en-us/azure/frontdoor/)
- [Limit access to Backend from Azure Front Door](https://docs.microsoft.com/en-us/azure/frontdoor/front-door-faq#how-do-i-lock-down-the-access-to-my-backend-to-only-azure-front-door)
- [Azure Linux Web Apps](https://docs.microsoft.com/en-us/azure/app-service/overview)
