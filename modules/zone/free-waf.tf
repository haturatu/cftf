variable "free_managed_waf" {
  description = "Deploy the Cloudflare Free Managed Ruleset across the zone."
  type = object({
    id               = optional(string)
    key              = optional(string, "free_waf")
    name             = optional(string, "Managed WAF")
    description      = optional(string, "Cloudflare Free Managed Ruleset")
    rule_description = optional(string, "Protect proxied hostnames")
  })
  default = null
  validation {
    condition = var.free_managed_waf == null || try(
      length(trimspace(var.free_managed_waf.key)) > 0 &&
      (var.free_managed_waf.id == null || can(regex("^[0-9a-fA-F]{32}$", var.free_managed_waf.id))) &&
      !contains(keys(var.managed_entrypoints), var.free_managed_waf.key) &&
      alltrue([for ruleset in values(var.managed_entrypoints) : ruleset.phase != "http_request_firewall_managed"]), false
    )
    error_message = "Free Managed WAF must use a unique key and managed firewall phase with a valid entrypoint ID."
  }
}

locals {
  free_waf_entrypoints = var.free_managed_waf == null ? {} : {
    (var.free_managed_waf.key) = {
      id          = var.free_managed_waf.id
      name        = var.free_managed_waf.name
      description = var.free_managed_waf.description
      phase       = "http_request_firewall_managed"
      rules_json = jsonencode([{
        action            = "execute"
        action_parameters = { id = "77454fe2d30c4220b5701f6fdfb893ba" }
        expression        = "true"
        description       = var.free_managed_waf.rule_description
        enabled           = true
      }])
    }
  }
  effective_managed_entrypoints = merge(var.managed_entrypoints, local.free_waf_entrypoints)
}
