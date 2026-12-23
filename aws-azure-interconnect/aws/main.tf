data "aws_availability_zones" "available" {
  provider = aws.target
  state    = "available"
}

# Latest Canonical Ubuntu 24.04 LTS AMI, resolved via the public SSM parameter
data "aws_ssm_parameter" "ubuntu_ami" {
  provider = aws.target
  name     = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# ---------------------------------------------------------------
# VPC, Internet Gateway, subnet, route table
# ---------------------------------------------------------------
resource "aws_vpc" "main" {
  provider             = aws.target
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "AWS-VPC" }
}

resource "aws_internet_gateway" "main" {
  provider = aws.target
  vpc_id   = aws_vpc.main.id

  tags = { Name = "AWS-VPC-IG" }
}

resource "aws_subnet" "public" {
  provider                = aws.target
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = { Name = "PublicSubnet" }
}

resource "aws_route_table" "public" {
  provider = aws.target
  vpc_id   = aws_vpc.main.id

  tags = { Name = "AWS-VPC-Public-RT" }
}

resource "aws_route" "internet" {
  provider               = aws.target
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  provider      = aws.target
  subnet_id     = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ---------------------------------------------------------------
# Virtual Private Gateway + route propagation
# ---------------------------------------------------------------
resource "aws_vpn_gateway" "vpg" {
  provider          = aws.target
  amazon_side_asn   = var.vpg_asn

  tags = { Name = "AWS-VPC-VPG" }
}

resource "aws_vpn_gateway_attachment" "vpg" {
  provider         = aws.target
  vpc_id           = aws_vpc.main.id
  vpn_gateway_id   = aws_vpn_gateway.vpg.id
}

# Routes learned from Azure (10.20.0.0/16) appear in the public route table
resource "aws_vpn_gateway_route_propagation" "public" {
  provider         = aws.target
  vpn_gateway_id   = aws_vpn_gateway_attachment.vpg.vpn_gateway_id
  route_table_id   = aws_route_table.public.id
}

# ---------------------------------------------------------------
# Direct Connect Gateway (the attach point for AWS Interconnect-multicloud)
# ---------------------------------------------------------------
resource "aws_dx_gateway" "azure" {
  provider          = aws.target
  name              = "AWS-Azure-DGW"
  amazon_side_asn   = tostring(var.dx_gateway_asn)
}

resource "aws_dx_gateway_association" "vpg" {
  provider              = aws.target
  dx_gateway_id         = aws_dx_gateway.azure.id
  associated_gateway_id = aws_vpn_gateway.vpg.id

  # Prefixes AWS advertises to Azure
  allowed_prefixes = [var.vpc_cidr]

  depends_on = [aws_vpn_gateway_attachment.vpg]
}

# ---------------------------------------------------------------
# Test EC2 instance
# ---------------------------------------------------------------
resource "aws_security_group" "ec2" {
  provider  = aws.target
  name        = "aws-vpc-test-ec2-sg"
  description = "SSH from admin IP, ICMP from Azure VNet"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "aws-vpc-test-ec2-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  provider            = aws.target
  security_group_id   = aws_security_group.ec2.id
  description         = "SSH"
  ip_protocol         = "tcp"
  from_port           = 22
  to_port             = 22
  cidr_ipv4           = var.allowed_ssh_cidr
}

resource "aws_vpc_security_group_ingress_rule" "icmp_from_azure" {
  provider            = aws.target
  security_group_id   = aws_security_group.ec2.id
  description         = "ICMP from Azure VNet"
  ip_protocol         = "icmp"
  from_port           = -1
  to_port             = -1
  cidr_ipv4           = var.azure_vnet_cidr
}

resource "aws_vpc_security_group_egress_rule" "all" {
  provider            = aws.target
  security_group_id   = aws_security_group.ec2.id
  ip_protocol         = "-1"
  cidr_ipv4           = "0.0.0.0/0"
}

resource "aws_key_pair" "lab" {
  provider    = aws.target
  key_name    = "aws-azure-lab"
  public_key  = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_instance" "test" {
  provider                    = aws.target
  ami                         = data.aws_ssm_parameter.ubuntu_ami.value
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.ec2.id]
  key_name                    = aws_key_pair.lab.key_name
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  tags = { Name = "aws-ec2-test" }

  # Public access needs the default route to exist first
  depends_on = [aws_route.internet, aws_route_table_association.public]
}
