terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "my_ip" {
  description = "workstation public IP as CIDR, e.g. 203.0.113.7/32"
}

# Latest Ubuntu 24.04 image, published by Canonical
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_key_pair" "k8s" {
  key_name   = "k8s-key"
  public_key = file("~/.ssh/k8s.pub")
}

resource "aws_security_group" "k8s" {
  name = "k8s-nodes"

  ingress {
    description = "SSH from my workstation"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }
  ingress {
    description = "kubectl from my workstation (API server)"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }
  ingress {
    description = "the app NodePort, from my workstation"
    from_port   = 30080
    to_port     = 30080
    protocol    = "tcp"
    cidr_blocks = [var.my_ip, var.browser_ip]
  }
  ingress {
    description = "nodes talk to each other on any port"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self       = true
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "node" {
  for_each               = toset(["cp", "worker"])
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t3.medium"
  key_name               = aws_key_pair.k8s.key_name
  vpc_security_group_ids = [aws_security_group.k8s.id]

  credit_specification {
    cpu_credits = "standard"            # playground rule
  }
  root_block_device {
    volume_type = "gp2"            # playground rule
    volume_size = 20
  }
  tags = {
    Name = "k8s-${each.key}"
  }
}

output "public_ips" {
  value = { for k, n in aws_instance.node : k => n.public_ip }
}
output "private_ips" {
  value = { for k, n in aws_instance.node : k => n.private_ip }
}

variable "browser_ip" {
  description = "my computer's public IP as CIDR, for the app's NodePort only"
}
