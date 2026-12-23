variable "aws_region" {
  description = "AWS region. Interconnect-multicloud with Azure is offered in us-east-1, ap-southeast-2 and eu-central-1."
  type        = string
  default     = "us-east-1"
}

# Target account role assumption configuration
variable "target_account_id" {
  description = "AWS account ID to assume role in (e.g., 774133226694)"
  type        = string
  default     = "774133226694"
}

variable "target_role_name" {
  description = "Name of the IAM role to assume in the target account"
  type        = string
  default     = "TerraformDeploymentRole"
}

variable "target_role_arn" {
  description = "Full ARN of the IAM role to assume in the target account. Overrides target_account_id and target_role_name if set."
  type        = string
  default     = ""
}

variable "target_role_session_name" {
  description = "Session name for the assumed role"
  type        = string
  default     = "terraform-interconnect"
}

variable "vpc_cidr" {
  type    = string
  default = "10.10.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.10.0.0/24"
}

variable "azure_vnet_cidr" {
  description = "Azure VNet range. Used only to allow ICMP from Azure to the EC2 instance."
  type        = string
  default     = "10.20.0.0/16"
}

variable "dx_gateway_asn" {
  description = "Amazon-side ASN of the Direct Connect gateway."
  type        = number
  default     = 64512
}

variable "vpg_asn" {
  description = "Amazon-side ASN of the Virtual Private Gateway. Kept different from the DX gateway ASN on purpose to avoid an ASN clash on association."
  type        = number
  default     = 64513
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed to SSH to the EC2 instance, e.g. 203.0.113.10/32. No default so you choose deliberately."
  type        = string
}

variable "ssh_public_key_path" {
  description = "Path to your SSH public key (create one with: ssh-keygen -t ed25519)."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "tags" {
  type = map(string)
  default = {
    Project   = "aws-azure-interconnect"
    ManagedBy = "terraform"
  }
}
