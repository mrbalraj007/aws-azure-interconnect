output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "vnet_id" {
  value = azurerm_virtual_network.main.id
}

output "er_gateway_id" {
  value = azurerm_virtual_network_gateway.er.id
}

output "vm_public_ip" {
  value = azurerm_public_ip.vm.ip_address
}

output "vm_private_ip" {
  description = "Use this address as the target when pinging from the AWS EC2 instance."
  value       = azurerm_network_interface.vm.private_ip_address
}

output "ssh_command" {
  value = "ssh -i ${trimsuffix(var.ssh_public_key_path, ".pub")} ${var.admin_username}@${azurerm_public_ip.vm.ip_address}"
}
