variable "sdk_cache" {
  description = "Optional short browser cache for public SDK files."
  type = object({
    ruleset_id  = optional(string)
    hostname    = string
    ref         = string
    key         = optional(string, "http_request_cache_settings")
    path_prefix = optional(string, "/sdk/")
    browser_ttl = optional(number, 60)
  })
  default = null
  validation {
    condition = var.sdk_cache == null || try(
      length(trimspace(var.sdk_cache.hostname)) > 0 && startswith(var.sdk_cache.path_prefix, "/") &&
      length(trimspace(var.sdk_cache.ref)) > 0 && var.sdk_cache.browser_ttl >= 0 &&
      floor(var.sdk_cache.browser_ttl) == var.sdk_cache.browser_ttl &&
      (var.sdk_cache.ruleset_id == null || can(regex("^[0-9a-fA-F]{32}$", var.sdk_cache.ruleset_id))) &&
      !contains(keys(var.rulesets), var.sdk_cache.key) &&
      (var.rate_limit == null || var.rate_limit.key != var.sdk_cache.key) &&
      alltrue([for ruleset in values(var.rulesets) : ruleset.phase != "http_request_cache_settings"]), false
    )
    error_message = "SDK cache requires a host, path, ref, nonnegative integer TTL, and a unique cache phase."
  }
}

locals {
  sdk_cache_rulesets = var.sdk_cache == null ? {} : {
    (var.sdk_cache.key) = {
      id          = var.sdk_cache.ruleset_id
      name        = "default"
      description = ""
      kind        = "zone"
      phase       = "http_request_cache_settings"
      rules_json = jsonencode([{
        action = "set_cache_settings"
        action_parameters = {
          browser_ttl = { default = var.sdk_cache.browser_ttl, mode = "override_origin" }
          cache       = true
          edge_ttl    = { mode = "bypass_by_default" }
        }
        description = "Revalidate ad SDK files within one minute"
        enabled     = true
        expression  = "(http.host eq ${jsonencode(var.sdk_cache.hostname)} and starts_with(http.request.uri.path, ${jsonencode(var.sdk_cache.path_prefix)}))"
        ref         = var.sdk_cache.ref
      }])
    }
  }
}
