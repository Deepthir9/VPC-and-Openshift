variable "ibmcloud_api_key" {
  description = "IBM Cloud API key used to authenticate with IBM Cloud services. Store this in a secrets vault or supply it via the TF_VAR_ibmcloud_api_key environment variable — never hardcode it."
  type        = string
  sensitive   = true
}

variable "prefix" {
  description = "Prefix prepended to the name of every provisioned resource. Must be lowercase alphanumeric and begin with a letter."
  type        = string
  default     = "ocp-platform"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,19}$", var.prefix))
    error_message = "prefix must be 1–20 characters, start with a lowercase letter, and contain only lowercase letters, numbers, and hyphens."
  }
}

variable "region" {
  description = "IBM Cloud region where all resources are provisioned (e.g. us-south, eu-de, au-syd)."
  type        = string
  default     = "us-south"
}

variable "resource_group_name" {
  description = "Name of an existing IBM Cloud resource group into which all resources are placed."
  type        = string
}

variable "ocp_version" {
  description = "OpenShift version to deploy (e.g. 4.17). Leave null to use the current IBM Cloud default."
  type        = string
  default     = null
}

variable "worker_machine_type" {
  description = "VPC worker node flavour (e.g. bx2.4x16, cx2.8x16). See https://cloud.ibm.com/docs/openshift?topic=openshift-vpc-flavors."
  type        = string
  default     = "bx2.4x16"
}

variable "workers_per_zone" {
  description = "Number of worker nodes per availability zone. Minimum 2 is recommended for production."
  type        = number
  default     = 2

  validation {
    condition     = var.workers_per_zone >= 1
    error_message = "workers_per_zone must be at least 1."
  }
}

variable "disable_public_endpoint" {
  description = "Set to true to create a private-only cluster (no public API endpoint). Requires VPN or Direct Link connectivity to reach the cluster."
  type        = bool
  default     = false
}

variable "resource_tags" {
  description = "List of user-defined tags applied to every resource for cost tracking and governance."
  type        = list(string)
  default     = []
}
