# AWS <-> Azure private connectivity lab (Terraform)

```
aws/    VPC, IGW, subnet, route table, VPG, Direct Connect gateway, EC2
azure/  RG, VNet, subnets, VM, NSG, ExpressRoute gateway, gateway connection
```

## What is and isn't in Terraform

Terraform covers everything except the Interconnect handshake itself:

| Step | Tool |
|---|---|
| AWS network, DX gateway, EC2 | Terraform (`aws/`) |
| Azure network, VM, ExpressRoute gateway | Terraform (`azure/`) |
| AWS Interconnect-multicloud connection (activation key) | AWS console |
| Azure Multicloud Interconnect circuit (redeem key) | Azure portal |
| Gateway-to-circuit connection | Terraform (`azure/`, optional variable) |

I could not confirm a native Terraform resource for the two Interconnect objects
(AWS has CloudFormation support; the Terraform registry docs I found don't list one),
so those two steps are manual. Re-check the provider changelogs before automating them.

## Prerequisites

- Terraform >= 1.5, Azure CLI, AWS CLI
- An SSH key: `ssh-keygen -t ed25519`
- AWS credentials configured (`aws configure` or `aws sso login`) in the **master account**
- IAM role `TerraformDeploymentRole` (or custom) in **target account 774133226694** with trust policy allowing the master account to assume it
- **Azure Service Principal** (e.g., "azure-devops-project") with Contributor role on the subscription

### Cross-Account Role Setup (AWS)

The Terraform configuration uses two AWS providers:
1. **Master account provider** - uses your configured AWS credentials (from `~/.aws/credentials`, `aws sso login`, or environment variables)
2. **Target account provider** - assumes a role in account `774133226694` using the master account credentials

**Required IAM trust policy in target account (774133226694):**
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": "arn:aws:iam::<MASTER_ACCOUNT_ID>:root"
      },
      "Action": "sts:AssumeRole",
      "Condition": {}
    }
  ]
}
```

Replace `<MASTER_ACCOUNT_ID>` with your master account ID.

### Azure Service Principal Setup

You have a Service Principal named **"azure-devops-project"**. You need its:
- **App ID (Client ID)** - `az ad sp show --id <sp-name> --query appId -o tsv`
- **Client Secret** - Created when you created the SP, or create new: `az ad sp credential reset --name <sp-name>`
  ```sh
  # or try this one to reset client secret
  az ad app credential reset \
  --id <name> \
  --years 2
  ```

- **Tenant ID** - `az account show --query tenantId -o tsv`
- **Subscription ID** - `az account show --query id -o tsv`

**Required RBAC role:** Assign `Contributor` (or `Owner`) on the subscription:
```bash
az role assignment create --assignee <SP_APP_ID> --role Contributor --scope /subscriptions/<SUBSCRIPTION_ID>
```

## 1. Configure Azure Authentication (Service Principal)

### Option A: Environment Variables (Recommended for CI/CD and production)
```bash
# bash / zsh
export ARM_CLIENT_ID="<your-sp-app-id>"
export ARM_CLIENT_SECRET="<your-sp-secret>"
export ARM_TENANT_ID="<your-tenant-id>"
export ARM_SUBSCRIPTION_ID="<your-subscription-id>"
```

### Option B: Azure CLI (for local development)
```bash
az login --service-principal -u <SP_APP_ID> -p <SP_SECRET> --tenant <TENANT_ID>
# Then Terraform will use the Azure CLI credentials automatically
```

### Option C: terraform.tfvars (NOT recommended for secrets in production)
Edit `azure/terraform.tfvars`:
```hcl
subscription_id = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
client_id       = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
client_secret   = "your-sp-secret"
tenant_id       = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

## 2. Verify VM Size Availability

Check the VM size exists in your zone (otherwise change `vm_size` in tfvars):

```bash
az vm list-skus --location eastus --size Standard_D2alds_v7 --zone -o table
```

## 2. Deploy AWS

```bash
cd aws-azure-interconnect/aws
cp terraform.tfvars.example terraform.tfvars   # edit allowed_ssh_cidr and verify target_account_id
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

Note the `dx_gateway_id` and `ec2_private_ip` outputs. The DX gateway association can take several minutes.

The Terraform configuration will:
1. Use your master account AWS credentials (from `~/.aws/credentials`, `aws sso login`, or environment variables)
2. Assume the `TerraformDeploymentRole` role in target account `774133226694`
3. Create all resources in the target account

## 3. Deploy Azure (start this early, the gateway takes 30-45 min)

```bash
cd ../azure
cp terraform.tfvars.example terraform.tfvars   # edit allowed_ssh_cidr
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

**Authentication note:** The Azure provider will automatically use:
1. Environment variables (`ARM_CLIENT_ID`, `ARM_CLIENT_SECRET`, `ARM_TENANT_ID`, `ARM_SUBSCRIPTION_ID`) if set
2. Azure CLI credentials if logged in with `az login --service-principal`
3. Variables from `terraform.tfvars` if configured

## 4. AWS: create the Interconnect (console)

Direct Connect -> AWS Interconnect-Multicloud -> Create -> Microsoft Azure.
Region `us-east-1`, Azure region East US, 1 Gbps, DX gateway `AWS-Azure-DGW`,
your Azure subscription ID. Save the activation key.

## 5. Azure: create the circuit and redeem the key (portal)

Hybrid Connectivity -> Multicloud Interconnect -> Create, resource group `AzureResourceGroup`,
circuit `Azure-AWS-Interconnect-Circuit`, provider AWS, 1 Gbps, then redeem the key.
Do one activation-key flow from start to finish before starting any other.

## 6. Wait for provisioning

Circuit provider status should read Provisioned and the AWS interconnect Available.

## 7. Connect the circuit to the gateway

```bash
az network express-route show -g AzureResourceGroup -n Azure-AWS-Interconnect-Circuit --query id -o tsv
```

Put that ID in `azure/terraform.tfvars` as `interconnect_circuit_id`, then:

```bash
terraform apply
```

If Terraform rejects the circuit type, create the connection in the portal instead
(circuit -> Settings -> Connections, type Multicloud Interconnect, name
`express-route-interconnect-connection`, gateway `azure-virtual-network-gateway`, weight 0).

## 8. Validate

- AWS route table `AWS-VPC-Public-RT` shows `10.20.0.0/16` propagated via the VPG
- Azure VM NIC effective routes show `10.10.0.0/16` via the virtual network gateway
- From EC2: `ping <azure vm_private_ip>`; from Azure VM: `ping <ec2_private_ip>`

## Clean up

Delete the connection (`terraform destroy -target` is not needed: removing `interconnect_circuit_id` and applying does it),
then delete the Azure circuit and the AWS interconnect in the portals, then
`terraform destroy` in `azure/` and `aws/`. Interconnect and gateways bill while they exist.

## Notes

- VPG ASN is 64513 (DX gateway 64512) to avoid an ASN clash; change `vpg_asn` if you need the default.
- Azure VM uses SSH key login. Set `TF_VAR_admin_password` if you also want password login.
- State files contain sensitive values; keep them out of git (`.gitignore` included).
- Not applied against a live account by me: run `terraform validate` and `plan` first.
