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

variable "advertiser_publish_dns" {
  description = "Publish the public advertiser hostname after installing its TLS virtual host."
  type        = bool
  default     = false
}

variable "advertiser_create_turnstile" {
  description = "Create a hostname-scoped Turnstile widget for advertiser authentication."
  type        = bool
  default     = false
}

variable "advertiser_sender_dns" {
  description = "Optional existing-domain mail policy and public DKIM data for the ConoHa sender. Import existing records before enabling."
  type = object({
    spf           = string
    dkim_selector = string
    dkim          = string
    dmarc         = string
  })
  default = null

  validation {
    condition = var.advertiser_sender_dns == null ? true : (
      startswith(var.advertiser_sender_dns.spf, "v=spf1 ") &&
      can(regex("^[a-zA-Z0-9-]+$", var.advertiser_sender_dns.dkim_selector)) &&
      startswith(var.advertiser_sender_dns.dkim, "v=DKIM1;") &&
      startswith(var.advertiser_sender_dns.dmarc, "v=DMARC1;")
    )
    error_message = "Set one complete SPF policy, a public DKIM selector/key, and one complete DMARC policy."
  }
}
