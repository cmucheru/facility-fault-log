variable "region" {
  type    = string
  default = "eu-west-1"
}

variable "project" {
  type    = string
  default = "faultlog"
}

variable "instance_type" {
  type        = string
  default     = "t3.small" # 2 GB: app, database and monitoring share this VM
  description = "Check that your AWS plan allows this type and what it costs."
}

variable "admin_cidr" {
  type        = string
  description = "Your public IP as x.x.x.x/32. Only this address may SSH in."
  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "admin_cidr must be a single IPv4 address ending in /32."
  }
}

variable "ssh_public_key" {
  type        = string
  description = "Contents of your .pub file. Never the private key."
}

