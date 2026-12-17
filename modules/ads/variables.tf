variable "account_id" {
  description = "Cloudflare account ID."
  type        = string
}

variable "zone_id" {
  description = "Cloudflare zone ID."
  type        = string
}

variable "zone_name" {
  description = "DNS name of the zone."
  type        = string
}

variable "admin_email" {
  description = "Only this email address can access the ad administration application."
  type        = string
  sensitive   = true
  validation {
    condition     = can(regex("^[^@[:space:]]+@[^@[:space:]]+$", var.admin_email))
    error_message = "Set the administrator's email address."
  }
}

variable "origin_addresses" {
  description = "Named IPv4 addresses of Nginx servers that can reach the application over WireGuard."
  type        = map(string)
  validation {
    condition     = length(var.origin_addresses) > 0 && alltrue([for address in values(var.origin_addresses) : can(cidrnetmask("${address}/32"))])
    error_message = "Provide at least one IPv4 origin."
  }
}

variable "bucket_name" {
  description = "R2 bucket for published ad creatives."
  type        = string
  default     = "adserver-media"
}
