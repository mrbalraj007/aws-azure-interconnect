# 🌐 AWS ↔ Azure Private Connectivity Lab

> **Terraform-powered cross-cloud networking** — Deploy a private, dedicated connection between AWS and Azure using **AWS Direct Connect Gateway** + **Azure ExpressRoute** via **Multicloud Interconnect**.

[![Terraform](https://img.shields.io/badge/Terraform-1.5+-7B42BC?logo=terraform&logoColor=white)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-Direct%20Connect-FF9900?logo=amazon-aws&logoColor=white)](https://aws.amazon.com/directconnect/)
[![Azure](https://img.shields.io/badge/Azure-ExpressRoute-0078D4?logo=microsoft-azure&logoColor=white)](https://azure.microsoft.com/services/expressroute/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Status](https://img.shields.io/badge/Status-Active-brightgreen)](https://github.com/dc-ops/aws-azure-interconnect)

---

## 📐 Architecture Overview

```mermaid
flowchart LR
    subgraph AWS["☁️ AWS (us-east-1)"]
        VPC(("VPC\n10.10.0.0/16"))
        IGW(("Internet Gateway"))
        SUB(("Public Subnet\n10.10.0.0/24"))
        VPG(("Virtual Private Gateway\nASN 64513"))
        DXGW(("Direct Connect Gateway\nASN 64512"))
        EC2(("EC2 Test Instance\nubuntu@public-ip"))
        
        VPC --> IGW
        VPC --> SUB
        VPC -.-> VPG
        VPG -.-> DXGW
        SUB --> EC2
    end
    
    subgraph Azure["☁️ Azure (East US)"]
        RG(("Resource Group\nAWS-Azure-Multi-Setup"))
        VNET(("VNet\n10.20.0.0/16"))
        WSUB(("Workload Subnet\n10.20.0.0/24"))
        GSUB(("GatewaySubnet\n10.20.255.0/27"))
        ERGW(("ExpressRoute Gateway\nErGw1AZ"))
        VM(("Azure VM\nvirtualadmin@public-ip"))
        CIRCUIT(("Multicloud Interconnect\nCircuit"))
        
        RG --> VNET
        VNET --> WSUB
        VNET --> GSUB
        GSUB --> ERGW
        WSUB --> VM
        ERGW -.-> CIRCUIT
    end
    
    DXGW -. 1Gbps-Dedicated-Link .- CIRCUIT
    
    classDef aws fill:#FF9900,color:#fff,stroke:#CC7700
    classDef azure fill:#0078D4,color:#fff,stroke:#005A9E
    classDef link stroke:#28A745,stroke-width:3px,stroke-dasharray: 5 5
    
    class VPC,IGW,SUB,VPG,DXGW,EC2 aws
    class RG,VNET,WSUB,GSUB,ERGW,VM,CIRCUIT azure
    class DXGW,CIRCUIT link
```

### 🔑 Key Components

| Component | Technology | Purpose |
|-----------|------------|---------|
| **AWS Network** | VPC, IGW, Subnet, Route Table | Foundation networking in `us-east-1` |
| **AWS Edge** | Virtual Private Gateway (ASN 64513) | BGP termination for DX Gateway |
| **AWS Connect** | Direct Connect Gateway (ASN 64512) | Attach point for Multicloud Interconnect |
| **Azure Network** | VNet, Workload + Gateway Subnets | Foundation networking in `East US` |
| **Azure Edge** | ExpressRoute Gateway (ErGw1AZ) | BGP termination for circuit |
| **Cross-Cloud** | AWS Interconnect + Azure Multicloud Circuit | **Private 1 Gbps dedicated link** |
| **Test Workloads** | EC2 (Ubuntu 24.04) + Azure VM (Ubuntu 24.04) | Connectivity validation |

---

## ✨ Features

- 🏗️ **Infrastructure as Code** — Fully automated with Terraform (≥1.5)
- 🔐 **Cross-Account AWS** — Assumes role in target account from master account
- 🔑 **Azure Service Principal** — Secure authentication via `ARM_*` env vars or Azure CLI
- 🌍 **Multi-Region Ready** — Configurable AWS/Azure regions
- ⚡ **Zonal Gateway** — Uses `ErGw1AZ` (zone-redundant) by default
- 🛡️ **Security Groups** — SSH from admin IP, ICMP cross-cloud only
- 🔍 **Validation Built-in** — Outputs SSH commands + private IPs for testing
- 💰 **Cost Aware** — Resources tagged for billing; gateways bill while running

---

## 📋 Prerequisites

| Tool | Version | Purpose |
|------|---------|---------|
| ![Terraform](https://img.shields.io/badge/-Terraform-7B42BC?logo=terraform&logoColor=white) | ≥ 1.5 | Infrastructure provisioning |
| ![AWS CLI](https://img.shields.io/badge/-AWS_CLI-FF9900?logo=amazon-aws&logoColor=white) | Latest | AWS authentication |
| ![Azure CLI](https://img.shields.io/badge/-Azure_CLI-0078D4?logo=microsoft-azure&logoColor=white) | Latest | Azure authentication |
| ![SSH](https://img.shields.io/badge/-OpenSSH-000?logo=openssh&logoColor=white) | - | Key generation (`ed25519`) |

### 🔐 AWS Setup (Cross-Account)

```
┌─────────────────────────────────────────────────────────────┐
│  Master Account (Your Credentials)                          │
│  ├── ~/.aws/credentials  OR  aws sso login                  │
│  └── Assume Role →                                          │
└─────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────┐
│  Target Account (xxx13322xxxx)                              │
│  ├── IAM Role: TerraformDeploymentRole                      │
│  ├── Permissions: AdministratorAccess                       │
│  └── Trust Policy: Allows master account to assume          │
└─────────────────────────────────────────────────────────────┘
```

**Trust Policy** (attach to `TerraformDeploymentRole` in target account):
```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "AWS": "arn:aws:iam::<MASTER_ACCOUNT_ID>:root" },
    "Action": "sts:AssumeRole"
  }]
}
```

### 🔐 Azure Setup (Service Principal)

#### Option A: Environment Variables (Recommended for CI/CD and production)
```bash
# bash / zsh
export ARM_CLIENT_ID="<your-sp-app-id>"
export ARM_CLIENT_SECRET="<your-sp-secret>"
export ARM_TENANT_ID="<your-tenant-id>"
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
```
```sh
cd aws
cp terraform.tfvars.example terraform.tfvars  # Edit: allowed_ssh_cidr
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

#### Option B: Azure CLI (for local development)
**Outputs to save:**
- `dx_gateway_id` → Use when creating AWS Interconnect
- `ec2_private_ip` → Ping target from Azure VM

#### 3️⃣ Deploy Azure Infrastructure (Start Early ⏱️ 30-45 min)

```bash
az login --service-principal -u <SP_APP_ID> -p <SP_SECRET> --tenant <TENANT_ID>
# Then Terraform will use the Azure CLI credentials automatically
```
```sh
cd ../azure
cp terraform.tfvars.example terraform.tfvars  # Edit: allowed_ssh_cidr
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

#### Option C: terraform.tfvars (NOT recommended for secrets in production)
Edit `azure/terraform.tfvars`:
```hcl
subscription_id = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
client_id       = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
client_secret   = "your-sp-secret"
tenant_id       = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```
**Outputs to save:**
- `vm_private_ip` → Ping target from AWS EC2
- `er_gateway_id` → Reference for circuit connection

<!--

```bash
# Create or use existing SP: "azure-devops-project"
SP_NAME="azure-devops-project"

# Get credentials
export ARM_CLIENT_ID=$(az ad sp show --id $SP_NAME --query appId -o tsv)
export ARM_CLIENT_SECRET=$(az ad sp credential reset --name $SP_NAME --query password -o tsv)
export ARM_TENANT_ID=$(az account show --query tenantId -o tsv)
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

# Assign Contributor role
az role assignment create \
  --assignee $ARM_CLIENT_ID \
  --role Contributor \
  --scope /subscriptions/$ARM_SUBSCRIPTION_ID
```
-->

---

## 🚀 Quick Start

### 1️⃣ Clone & Configure

```bash
git clone https://github.com/mrbalraj007/aws-azure-interconnect
cd aws-azure-interconnect/aws-azure-interconnect
```

### 2️⃣ Deploy AWS Infrastructure

```bash
cd aws
cp terraform.tfvars.example terraform.tfvars  # Edit: allowed_ssh_cidr
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

**Outputs to save:**
- `dx_gateway_id` → Use when creating AWS Interconnect
- `ec2_private_ip` → Ping target from Azure VM

### 3️⃣ Deploy Azure Infrastructure (Start Early ⏱️ 30-45 min)

```bash
cd ../azure
cp terraform.tfvars.example terraform.tfvars  # Edit: allowed_ssh_cidr
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

**Outputs to save:**
- `vm_private_ip` → Ping target from AWS EC2
- `er_gateway_id` → Reference for circuit connection

---

## 🔗 Manual Interconnect Handshake (2 Steps)

> ⚠️ **Not yet supported by Terraform providers** — requires console/portal actions.

### Step 4: AWS Console — Create Interconnect
```
Direct Connect → Interconnect-Multicloud → Create
├── Provider: Microsoft Azure
├── AWS Region: us-east-1
├── Azure Region: East US
├── Bandwidth: 1 Gbps
├── Direct Connect Gateway: AWS-Azure-DGW (from output)
└── Azure Subscription ID: <your-subscription-id>

💾 SAVE THE ACTIVATION KEY
```

### Step 5: Azure Portal — Create & Redeem Circuit
```
Hybrid Connectivity → Multicloud Interconnect → Create
├── Resource Group: AzureResourceGroup
├── Circuit Name: Azure-AWS-Interconnect-Circuit
├── Provider: AWS
├── Bandwidth: 1 Gbps
└── 🔑 REDEEM ACTIVATION KEY (from Step 4)

⏳ Wait for: Circuit = "Provisioned", AWS Interconnect = "Available"
```

---

## 🔌 Connect Circuit to Gateway

```bash
# Get circuit resource ID
CIRCUIT_ID=$(az network express-route show \
  -g AzureResourceGroup \
  -n Azure-AWS-Interconnect-Circuit \
  --query id -o tsv)

# Add to tfvars and apply
echo "interconnect_circuit_id = \"$CIRCUIT_ID\"" >> azure/terraform.tfvars
cd azure && terraform apply
```

**Alternative (Portal):**
1. Go to Circuit → Settings → Connections
2. Add: Type **Multicloud Interconnect**, Name `express-route-interconnect-connection`
3. Gateway: `azure-virtual-network-gateway`, Weight: `0`

---

## ✅ Validate Connectivity

```bash
# From AWS EC2 → Azure VM
ssh -i ~/.ssh/id_ed25519 ubuntu@<EC2_PUBLIC_IP>
ping <AZURE_VM_PRIVATE_IP>   # 10.20.0.x

# From Azure VM → AWS EC2
ssh -i ~/.ssh/id_ed25519 virtualadmin@<AZURE_VM_PUBLIC_IP>
ping <EC2_PRIVATE_IP>        # 10.10.0.x
```

**Expected Route Propagation:**
| Location | Route | Via |
|----------|-------|-----|
| AWS Route Table (`AWS-VPC-Public-RT`) | `10.20.0.0/16` | VPG (BGP) |
| Azure VM NIC Effective Routes | `10.10.0.0/16` | ExpressRoute Gateway |

---

## 🧹 Cleanup (Reverse Order!)

```bash
# 1. Remove circuit connection (Terraform)
cd azure
terraform apply -var="interconnect_circuit_id="  # Removes connection

# 2. Delete Azure Circuit (Portal)
# Hybrid Connectivity → Multicloud Interconnect → Delete

# 3. Delete AWS Interconnect (Console)
# Direct Connect → Interconnect-Multicloud → Delete

# 4. Destroy Terraform resources
cd ../azure && terraform destroy
cd ../aws && terraform destroy
```

> 💰 **Note:** Interconnect + Gateways bill hourly while they exist. Delete promptly after testing.

---

## 📁 Project Structure

```
aws-azure-interconnect/
├── README.md                    # This file
├── aws/                         # AWS Terraform Configuration
│   ├── main.tf                  # VPC, IGW, VPG, DX Gateway, EC2
│   ├── variables.tf             # Input variables
│   ├── outputs.tf               # Outputs (DX GW ID, EC2 IPs, SSH cmd)
│   ├── versions.tf              # Provider versions
│   └── terraform.tfvars.example # Example configuration
└── azure/                       # Azure Terraform Configuration
    ├── main.tf                  # RG, VNet, Subnets, VM, ER Gateway, Connection
    ├── variables.tf             # Input variables (incl. SP auth)
    ├── outputs.tf               # Outputs (ER GW ID, VM IPs, SSH cmd)
    ├── versions.tf              # Provider versions
    └── terraform.tfvars.example # Example configuration
```

---

## ⚙️ Configuration Reference

### AWS Variables (`aws/variables.tf`)

| Variable | Default | Description |
|----------|---------|-------------|
| `aws_region` | `us-east-1` | AWS region (Interconnect supported: us-east-1, ap-southeast-2, eu-central-1) |
| `target_account_id` | `xxx13322xxxx` | Target AWS account ID |
| `target_role_name` | `TerraformDeploymentRole` | IAM role to assume |
| `vpc_cidr` | `10.10.0.0/16` | VPC CIDR block |
| `public_subnet_cidr` | `10.10.0.0/24` | Public subnet CIDR |
| `dx_gateway_asn` | `64512` | DX Gateway Amazon-side ASN |
| `vpg_asn` | `64513` | VPG Amazon-side ASN (different to avoid clash) |
| `allowed_ssh_cidr` | **Required** | Your IP/32 for SSH access |
| `ssh_public_key_path` | `~/.ssh/id_ed25519.pub` | SSH public key path |
| `instance_type` | `t3.micro` | EC2 instance type |

### Azure Variables (`azure/variables.tf`)

| Variable | Default | Description |
|----------|---------|-------------|
| `location` | `eastus` | Azure region |
| `resource_group_name` | `AzureResourceGroup` | RG name |
| `vnet_cidr` | `10.20.0.0/16` | VNet CIDR |
| `workload_subnet_cidr` | `10.20.0.0/24` | Workload subnet |
| `gateway_subnet_cidr` | `10.20.255.0/27` | GatewaySubnet (must be /27 or larger) |
| `vm_size` | `Standard_D2alds_v7` | VM SKU (check availability!) |
| `vm_zone` | `1` | Availability zone |
| `admin_username` | `virtualadmin` | VM admin username |
| `er_gateway_sku` | `ErGw1AZ` | ExpressRoute Gateway SKU |
| `allowed_ssh_cidr` | **Required** | Your IP/32 for SSH access |
| `interconnect_circuit_id` | `null` | Circuit ID (set after Step 5) |

---

## 🐛 Troubleshooting

| Issue | Solution |
|-------|----------|
| **VM size unavailable** | Run `az vm list-skus --location eastus --size <SIZE> --zone -o table` and pick available SKU |
| **DX Gateway association stuck** | Can take 5-10 min; check AWS console for status |
| **ER Gateway creation timeout** | Default 90 min timeout; increase in `main.tf` if needed |
| **Circuit not "Provisioned"** | Wait 10-20 min after key redemption; check both portals |
| **BGP routes not propagating** | Verify ASN mismatch (VPG=64513, DXGW=64512); check route propagation enabled |
| **SSH connection refused** | Check `allowed_ssh_cidr` matches your current public IP |

---

## 📚 References

- [Youtube --> AWS and Azure Mulicloud Interconnect - Architecture and Hands-on Lab](https://www.youtube.com/watch?v=r6KkEAAAH4U)
- [AWS Direct Connect Multicloud Interconnect](https://docs.aws.amazon.com/directconnect/latest/UserGuide/interconnect-multicloud.html)
- [Azure ExpressRoute Multicloud Interconnect](https://learn.microsoft.com/azure/expressroute/expressroute-multicloud-interconnect)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Terraform AzureRM Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)

---

## 📄 License

MIT License — See [LICENSE](LICENSE) for details.

---

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

---

<div align="center">

**Built with ❤️ using Terraform**

[![GitHub Stars](https://img.shields.io/github/stars/mrbalraj007/aws-azure-interconnect?style=social)](https://github.com/mrbalraj007/aws-azure-interconnect)
[![GitHub Forks](https://img.shields.io/github/forks/mrbalraj007/aws-azure-interconnect?style=social)](https://github.com/mrbalraj007/aws-azure-interconnect/fork)
[![GitHub Issues](https://img.shields.io/github/issues/mrbalraj007/aws-azure-interconnect)](https://github.com/mrbalraj007/aws-azure-interconnect/issues)

</div>
