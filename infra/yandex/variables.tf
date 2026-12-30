variable "folder_id" {
  type        = string
  description = "Yandex Cloud folder for the lab resources."
}

variable "operator_cidr" {
  type        = string
  description = "IPv4 CIDR permitted to reach the Kubernetes API, typically the operator's public IP with /32."

  validation {
    condition     = can(cidrnetmask(var.operator_cidr))
    error_message = "Provide a valid IPv4 CIDR for the Kubernetes API."
  }
}

variable "name" {
  type        = string
  description = "Prefix for resources created by this installation."
  default     = "team-finder"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,28}[a-z0-9]$", var.name))
    error_message = "Use 2 to 30 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "zone" {
  type        = string
  description = "Availability zone for the zonal cluster and its worker."
  default     = "ru-central1-a"
}

variable "kubernetes_version" {
  type        = string
  description = "Kubernetes minor version in the REGULAR release channel."
  default     = "1.34"
}

variable "domain" {
  type        = string
  description = "Base domain for app and api. The test default can be reached with curl --resolve."
  default     = "team-finder.test"
}

variable "dns_zone_id" {
  type        = string
  description = "Optional ID of an existing public Yandex Cloud DNS zone for domain."
  default     = null
}

variable "node_cores" {
  type        = number
  description = "Worker vCPU count."
  default     = 2
}

variable "node_memory" {
  type        = number
  description = "Worker memory in GiB."
  default     = 8
}

variable "gwin_namespace" {
  type        = string
  description = "Kubernetes namespace for the Gwin controller."
  default     = "gwin-space"
}
