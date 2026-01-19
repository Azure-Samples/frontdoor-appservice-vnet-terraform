variable "subscription_id" {
  type        = string
  description = "The Azure subscription ID"
}

variable "rg_name" {
  type        = string
  description = "Name of the resource group"
}

variable "rg_location" {
  type        = string
  description = "Azure region for the resource group"
}

variable "app_svc_plan" {
  type        = string
  description = "Name of the App Service Plan"
}

variable "app_svc_plan_sku" {
  type        = string
  description = "SKU name for the App Service Plan (e.g., P1v2, P2v2, P3v2)"
  default     = "P1v2"
}

variable "app_svc_name" {
  type        = string
  description = "Name of the App Service (must be globally unique)"
}

variable "front_door_name" {
  type        = string
  description = "Name of the Azure Front Door profile and endpoint (must be globally unique)"
}
