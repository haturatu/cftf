variable "rate_limit" {
  description = "Optional Free-plan per-IP zone rate limit."
  type = object({
    id                 = optional(string)
    key                = optional(string, "global_rate_limit")
    name               = optional(string, "Global HTTP Rate Limit")
    description        = optional(string, "IP-based limit for all HTTP traffic")
    ref                = optional(string, "global_ip_rate_limit")
    rule_description   = optional(string, "Limit all HTTP requests per IP")
    expression         = optional(string, "true")
    requests           = number
    period             = optional(number, 10)
    mitigation_timeout = optional(number, 10)
    enabled            = optional(bool, true)
  })
  default = null
  validation {
    condition = var.rate_limit == null || try(
      var.rate_limit.requests > 0 && floor(var.rate_limit.requests) == var.rate_limit.requests &&
      var.rate_limit.period == 10 && var.rate_limit.mitigation_timeout == 10 &&
      length(trimspace(var.rate_limit.key)) > 0 && length(trimspace(var.rate_limit.expression)) > 0 &&
      (var.rate_limit.id == null || can(regex("^[0-9a-fA-F]{32}$", var.rate_limit.id))) &&
      !contains(keys(var.rulesets), var.rate_limit.key) &&
      alltrue([for ruleset in values(var.rulesets) : ruleset.phase != "http_ratelimit"]), false
    )
    error_message = "The Free rate limit requires a positive integer threshold, a 10-second period and timeout, and no other http_ratelimit entrypoint."
  }
}

locals {
  rate_limit_rulesets = var.rate_limit == null ? {} : {
    (var.rate_limit.key) = {
      id          = var.rate_limit.id
      name        = var.rate_limit.name
      description = var.rate_limit.description
      kind        = "zone"
      phase       = "http_ratelimit"
      rules_json = jsonencode([{
        ref         = var.rate_limit.ref
        description = var.rate_limit.rule_description
        expression  = var.rate_limit.expression
        action      = "block"
        enabled     = var.rate_limit.enabled
        ratelimit = {
          characteristics     = ["cf.colo.id", "ip.src"]
          period              = var.rate_limit.period
          requests_per_period = var.rate_limit.requests
          mitigation_timeout  = var.rate_limit.mitigation_timeout
        }
      }])
    }
  }
  base_rulesets = merge(var.rulesets, local.rate_limit_rulesets, local.sdk_cache_rulesets)
}
