# terraform/variables.tf
variable "namespace" {
  description = "Namespace for the three-tier app"
  type        = string
  default     = "three-tier"
}

variable "postgres_user" {
  type = string
}

variable "postgres_password" {
  type      = string
  sensitive = true
}

variable "postgres_db" {
  type = string
}
