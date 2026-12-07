variable "subscription_id" {
  description = "Azure subscription ID. Leave null to use the ARM_SUBSCRIPTION_ID environment variable."
  type        = string
  default     = null
}

# Service Principal Authentication
# Use the "azure-devops-project" Service Principal for authentication
# Set these variables OR use environment variables:
#   ARM_CLIENT_ID       = Service Principal App ID (client ID)
#   ARM_CLIENT_SECRET   = Service Principal password/secret
#   ARM_TENANT_ID       = Azure AD tenant ID
#   ARM_SUBSCRIPTION_ID = Azure subscription ID
variable "client_id" {
  description = "Service Principal App ID (client ID). Leave null to use ARM_CLIENT_ID env var."
  type        = string
  default     = null
  sensitive   = true
}

variable "client_secret" {
  description = "Service Principal password/secret. Leave null to use ARM_CLIENT_SECRET env var."
  type        = string
  default     = null
  sensitive   = true
}

variable "tenant_id" {
  description = "Azure AD tenant ID. Leave null to use ARM_TENANT_ID env var."
  type        = string
  default     = null
  sensitive   = true
}

variable "location" {
  type    = string
  default = "eastus"
}

variable "resource_group_name" {
  type    = string
  default = "AzureResourceGroup"
}

variable "vnet_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "workload_subnet_cidr" {
  type    = string
  default = "10.20.0.0/24"
}

variable "gateway_subnet_cidr" {
  type    = string
  default = "10.20.255.0/27"
}

variable "aws_vpc_cidr" {
  description = "AWS VPC range. Used only to allow ICMP from AWS to the Azure VM."
  type        = string
  default     = "10.10.0.0/16"
}

variable "vm_size" {
  description = "Check availability first: az vm list-skus --location eastus --size Standard_D2alds_v7 --zone -o table"
  type        = string
  default     = "Standard_D2alds_v7"
}

variable "vm_zone" {
  type    = string
  default = "1"
}

variable "admin_username" {
  type    = string
  default = "virtualadmin"
}

variable "ssh_public_key_path" {
  description = "Path to your SSH public key (create one with: ssh-keygen -t ed25519)."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "admin_password" {
  description = "Optional. Leave null for key-only login. If set, password login is also enabled. Pass it with TF_VAR_admin_password, never in a file."
  type        = string
  default     = null
  sensitive   = true
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed to SSH to the Azure VM, e.g. 203.0.113.10/32. No default so you choose deliberately."
  type        = string
}

variable "er_gateway_sku" {
  description = "ExpressRoute gateway SKU. Non-zonal SKUs (Standard) are being phased out, so the AZ SKU is the safe default."
  type        = string
  default     = "ErGw1AZ"
}

variable "interconnect_circuit_id" {
  description = "Resource ID of the Azure Multicloud Interconnect circuit. Leave null on the first apply; set it after the circuit exists (README, step 7)."
  type        = string
  default     = null
}

variable "tags" {
  type = map(string)
  default = {
    Project   = "aws-azure-interconnect"
    ManagedBy = "terraform"
  }
}
