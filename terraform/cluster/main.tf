terraform {
  required_version = ">= 1.6"
}

variable "cluster_name" {
  description = "Name of the k3d cluster (its kube context becomes k3d-<name>)"
  type        = string
  default     = "three-tier"
}

variable "agents" {
  description = "Number of worker (agent) nodes"
  type        = number
  default     = 1
}

# Creates a k3s cluster inside Docker: 1 server (control plane) + N agents (workers).
# Changing the name or the agent count replaces this resource: delete, then create.
resource "terraform_data" "k3d" {
  input = {
    name   = var.cluster_name
    agents = var.agents
    triggers_replace = [var.cluster_name, var.agents]
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      k3d cluster create ${var.cluster_name} --servers 1 --agents ${var.agents} -p "30080:30080@server:0" --wait
      timeout 180 bash -c 'until [ "$(kubectl get nodes --no-headers 2>/dev/null | grep -c " Ready")" -eq ${var.agents + 1} ]; do sleep 3; done'
      kubectl get nodes -o wide
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = "k3d cluster delete ${self.input.name} || true"
  }
}

output "context" {
  value = "k3d-${var.cluster_name}"
}
