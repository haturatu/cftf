variable "news_cache" {
  description = "An Alleycat news hostname whose origin supplies cache TTLs for public responses."
  type = object({
    hostname           = string
    locales            = set(string)
    cache_ruleset_id   = optional(string)
    rewrite_ruleset_id = optional(string)
  })
  default = null

  validation {
    condition = var.news_cache == null || try(
      can(regex("^[a-z0-9]([a-z0-9.-]*[a-z0-9])?$", var.news_cache.hostname)) &&
      endswith(var.news_cache.hostname, ".${var.zone.name}") &&
      length(var.news_cache.locales) > 0 &&
      alltrue([for locale in var.news_cache.locales : can(regex("^[a-z]{2}(-[a-z0-9]{2,8})?$", locale))]) &&
      alltrue([for id in [var.news_cache.cache_ruleset_id, var.news_cache.rewrite_ruleset_id] : id == null || can(regex("^[0-9a-fA-F]{32}$", id))]),
      false
    )
    error_message = "News cache requires a hostname in this zone, valid URL locale segments, and optional 32-character ruleset IDs."
  }
}

locals {
  news_hostname = try(var.news_cache.hostname, "")
  news_locales  = try(sort(tolist(var.news_cache.locales)), [])
  news_exact_paths = concat(
    ["/styles.css", "/site.js", "/favicon.png", "/hero.svg", "/feed.xml", "/feed.json", "/sitemap.xml", "/robots.txt"],
    flatten([for locale in local.news_locales : [
      "/${locale}/", "/${locale}/about/", "/${locale}/sources/", "/sitemap-${locale}.xml",
    ]]),
  )
  news_path_filters = concat(
    ["http.request.uri.path in {${join(" ", [for path in local.news_exact_paths : jsonencode(path)])}}"],
    flatten([for locale in local.news_locales : [
      "http.request.uri.path strict wildcard \"/${locale}/posts/*/\"",
      "http.request.uri.path strict wildcard \"/${locale}/archive/*\"",
    ]]),
    [
      "http.request.uri.path strict wildcard \"/assets/styles.*.css\"",
      "http.request.uri.path strict wildcard \"/assets/site.*.js\"",
      "starts_with(http.request.uri.path, \"/og/\")",
      "starts_with(http.request.uri.path, \"/uploads/\")",
    ],
  )
  news_public_request = "http.request.method in {\"GET\" \"HEAD\"} and not any(http.request.headers.names[*] eq \"authorization\") and (${join(" or ", local.news_path_filters)})"
  news_host_match     = "http.host eq ${jsonencode(local.news_hostname)}"
  news_cache_match    = "(${local.news_public_request} and http.request.uri.query eq \"\")"
  news_phase_rules = {
    http_request_cache_settings = [
      {
        ref               = "news_public_content_cache"
        description       = "Use origin TTLs for public news content"
        action            = "set_cache_settings"
        expression        = "(${local.news_host_match} and ${local.news_cache_match})"
        enabled           = true
        action_parameters = { cache = true, edge_ttl = { mode = "bypass_by_default" }, browser_ttl = { mode = "respect_origin" }, cache_key = { cache_deception_armor = true } }
      },
      {
        ref               = "news_bypass_other_requests"
        description       = "Bypass cache for other requests on the news hostname"
        action            = "set_cache_settings"
        expression        = "(${local.news_host_match} and not ${local.news_cache_match})"
        enabled           = true
        action_parameters = { cache = false }
      },
    ]
    http_request_transform = [
      {
        ref         = "news_remove_tracking_parameters"
        description = "Remove known tracking parameters from public news URLs"
        action      = "rewrite"
        expression  = "(${local.news_host_match} and ${local.news_public_request} and http.request.uri.query ne \"\")"
        enabled     = true
        action_parameters = {
          uri = {
            query = {
              expression = "remove_query_args(http.request.uri.query, \"utm_source\", \"utm_medium\", \"utm_campaign\", \"utm_term\", \"utm_content\", \"utm_id\", \"fbclid\", \"gclid\")"
            }
          }
        }
      },
    ]
  }

  news_phase_defaults = {
    http_request_cache_settings = {
      id          = try(var.news_cache.cache_ruleset_id, null)
      name        = "Public News Cache"
      description = "Origin-controlled cache for public news routes"
      kind        = "zone"
      phase       = "http_request_cache_settings"
      rules_json  = "[]"
    }
    http_request_transform = {
      id          = try(var.news_cache.rewrite_ruleset_id, null)
      name        = "News URL Rewrites"
      description = "Query normalization for public news routes"
      kind        = "zone"
      phase       = "http_request_transform"
      rules_json  = "[]"
    }
  }
  ruleset_key_by_phase = { for key, ruleset in local.base_rulesets : ruleset.phase => key }
  news_ruleset_keys    = { for phase in keys(local.news_phase_rules) : phase => lookup(local.ruleset_key_by_phase, phase, phase) }
  news_base_rulesets   = { for phase, key in local.news_ruleset_keys : phase => lookup(local.base_rulesets, key, local.news_phase_defaults[phase]) }
  managed_rulesets = merge(local.base_rulesets, {
    for phase, rules in local.news_phase_rules : local.news_ruleset_keys[phase] => merge(local.news_base_rulesets[phase], {
      rules_json = jsonencode(concat(
        [for rule in jsondecode(local.news_base_rulesets[phase].rules_json) : rule if !contains([for extra in rules : extra.ref], try(rule.ref, ""))],
        rules,
      ))
    }) if var.news_cache != null
  })
}
