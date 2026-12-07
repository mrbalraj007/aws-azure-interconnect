locals {
  gateway_is_zonal = endswith(var.er_gateway_sku, "AZ")
}

# ---------------------------------------------------------------
# Resource group, VNet, subnets
# ---------------------------------------------------------------
resource "azurerm_resource_group" "main" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

resource "azurerm_virtual_network" "main" {
  name                = "azure-vnet"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = [var.vnet_cidr]
  tags                = var.tags
}

resource "azurerm_subnet" "workload" {
  name                 = "workload"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.workload_subnet_cidr]
}

# The name must be exactly "GatewaySubnet"
resource "azurerm_subnet" "gateway" {
  name                 = "GatewaySubnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [var.gateway_subnet_cidr]
}

# ---------------------------------------------------------------
# Network security: SSH from admin IP, ICMP from the AWS VPC
# ---------------------------------------------------------------
resource "azurerm_network_security_group" "vm" {
  name                = "azure-vm-nsg"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = var.tags

  security_rule {
    name                       = "Allow-SSH"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.allowed_ssh_cidr
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Allow-ICMP-from-AWS"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Icmp"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = var.aws_vpc_cidr
    destination_address_prefix = "*"
  }
}

# ---------------------------------------------------------------
# Test VM
# ---------------------------------------------------------------
resource "azurerm_public_ip" "vm" {
  name                = "azure-vm-pip"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = [var.vm_zone]
  tags                = var.tags
}

resource "azurerm_network_interface" "vm" {
  name                = "azure-vm-nic"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  tags                = var.tags

  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.workload.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.vm.id
  }
}

resource "azurerm_network_interface_security_group_association" "vm" {
  network_interface_id      = azurerm_network_interface.vm.id
  network_security_group_id = azurerm_network_security_group.vm.id
}

resource "azurerm_linux_virtual_machine" "vm" {
  name                  = "azure-vm"
  resource_group_name   = azurerm_resource_group.main.name
  location              = azurerm_resource_group.main.location
  size                  = var.vm_size
  zone                  = var.vm_zone
  admin_username        = var.admin_username
  network_interface_ids = [azurerm_network_interface.vm.id]
  tags                  = var.tags

  admin_password                  = var.admin_password
  disable_password_authentication = var.admin_password == null

  admin_ssh_key {
    username   = var.admin_username
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Premium_LRS"
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }

  depends_on = [azurerm_network_interface_security_group_association.vm]
}

# ---------------------------------------------------------------
# ExpressRoute virtual network gateway (takes roughly 30-45 minutes)
# ---------------------------------------------------------------
resource "azurerm_public_ip" "er_gateway" {
  name                = "azure-er-gateway-pip"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = local.gateway_is_zonal ? ["1", "2", "3"] : null
  tags                = var.tags
}

resource "azurerm_virtual_network_gateway" "er" {
  name                = "azure-virtual-network-gateway"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  type                = "ExpressRoute"
  sku                 = var.er_gateway_sku
  tags                = var.tags

  ip_configuration {
    name                          = "default"
    public_ip_address_id          = azurerm_public_ip.er_gateway.id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = azurerm_subnet.gateway.id
  }

  timeouts {
    create = "90m"
    update = "90m"
    delete = "60m"
  }
}

# ---------------------------------------------------------------
# Connection: gateway <-> Multicloud Interconnect circuit
# Created only once you supply the circuit ID (README, step 7).
# ---------------------------------------------------------------
resource "azurerm_virtual_network_gateway_connection" "interconnect" {
  count = var.interconnect_circuit_id == null ? 0 : 1

  name                = "express-route-interconnect-connection"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location

  type                       = "ExpressRoute"
  virtual_network_gateway_id = azurerm_virtual_network_gateway.er.id
  express_route_circuit_id   = var.interconnect_circuit_id
  routing_weight             = 0
  tags                       = var.tags
}
