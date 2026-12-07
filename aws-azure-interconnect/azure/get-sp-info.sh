#!/bin/bash
# Helper script to get Service Principal details for "azure-devops-project"
# Run this after logging into Azure CLI: az login

set -e

SP_NAME="azure-devops-project"

echo "========================================="
echo "Getting Service Principal info for: $SP_NAME"
echo "========================================="

# Get SP App ID (client ID)
APP_ID=$(az ad sp show --id "$SP_NAME" --query appId -o tsv 2>/dev/null)
if [ -z "$APP_ID" ]; then
    echo "ERROR: Service Principal '$SP_NAME' not found."
    echo "List all SPs: az ad sp list --query '[].{name:displayName, appId:appId}' -o table"
    exit 1
fi
echo "App ID (Client ID): $APP_ID"

# Get Tenant ID
TENANT_ID=$(az account show --query tenantId -o tsv)
echo "Tenant ID: $TENANT_ID"

# Get Subscription ID
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
echo "Subscription ID: $SUBSCRIPTION_ID"

echo ""
echo "========================================="
echo "Environment variables to export:"
echo "========================================="
echo "export ARM_CLIENT_ID=\"$APP_ID\""
echo "export ARM_CLIENT_SECRET=\"<your-sp-secret>\""
echo "export ARM_TENANT_ID=\"$TENANT_ID\""
echo "export ARM_SUBSCRIPTION_ID=\"$SUBSCRIPTION_ID\""

echo ""
echo "========================================="
echo "Check/Assign RBAC role (Contributor on subscription):"
echo "========================================="
echo "az role assignment list --assignee $APP_ID --scope /subscriptions/$SUBSCRIPTION_ID -o table"
echo ""
echo "To assign Contributor role if missing:"
echo "az role assignment create --assignee $APP_ID --role Contributor --scope /subscriptions/$SUBSCRIPTION_ID"

echo ""
echo "========================================="
echo "If you need to create/reset the client secret:"
echo "========================================="
echo "az ad sp credential reset --name $SP_NAME --credential-description 'terraform-interconnect' --years 2"