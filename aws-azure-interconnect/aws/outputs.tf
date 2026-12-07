output "vpc_id" {
  value = aws_vpc.main.id
}

output "dx_gateway_id" {
  description = "Pick this Direct Connect gateway when creating the AWS Interconnect-multicloud connection."
  value       = aws_dx_gateway.azure.id
}

output "dx_gateway_name" {
  value = aws_dx_gateway.azure.name
}

output "vpg_id" {
  value = aws_vpn_gateway.vpg.id
}

output "ec2_public_ip" {
  value = aws_instance.test.public_ip
}

output "ec2_private_ip" {
  description = "Use this address as the target when pinging from the Azure VM."
  value       = aws_instance.test.private_ip
}

output "ssh_command" {
  value = "ssh -i ${trimsuffix(var.ssh_public_key_path, ".pub")} ubuntu@${aws_instance.test.public_ip}"
}
