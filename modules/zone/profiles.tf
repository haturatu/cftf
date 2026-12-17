locals {
  free_standard_settings = [
    {
      setting_id = "0rtt"
      value_json = jsonencode("off")
    },
    {
      setting_id = "always_online"
      value_json = jsonencode("off")
    },
    {
      setting_id = "always_use_https"
      value_json = jsonencode("off")
    },
    {
      setting_id = "automatic_https_rewrites"
      value_json = jsonencode("on")
    },
    {
      setting_id = "brotli"
      value_json = jsonencode("on")
    },
    {
      setting_id = "browser_cache_ttl"
      value_json = jsonencode(14400)
    },
    {
      setting_id = "browser_check"
      value_json = jsonencode("on")
    },
    {
      setting_id = "cache_level"
      value_json = jsonencode("aggressive")
    },
    {
      setting_id = "challenge_ttl"
      value_json = jsonencode(1800)
    },
    {
      setting_id = "ciphers"
      value_json = jsonencode([])
    },
    {
      setting_id = "cname_flattening"
      value_json = jsonencode("flatten_at_root")
    },
    {
      setting_id = "development_mode"
      value_json = jsonencode("off")
    },
    {
      setting_id = "early_hints"
      value_json = jsonencode("off")
    },
    {
      setting_id = "ech"
      value_json = jsonencode("on")
    },
    {
      setting_id = "edge_cache_ttl"
      value_json = jsonencode(7200)
    },
    {
      setting_id = "email_obfuscation"
      value_json = jsonencode("on")
    },
    {
      setting_id = "filter_logs_to_cloudflare"
      value_json = jsonencode("off")
    },
    {
      setting_id = "hotlink_protection"
      value_json = jsonencode("off")
    },
    {
      setting_id = "http3"
      value_json = jsonencode("on")
    },
    {
      setting_id = "ip_geolocation"
      value_json = jsonencode("on")
    },
    {
      setting_id = "ipv6"
      value_json = jsonencode("on")
    },
    {
      setting_id = "log_to_cloudflare"
      value_json = jsonencode("on")
    },
    {
      setting_id = "max_upload"
      value_json = jsonencode(100)
    },
    {
      setting_id = "min_tls_version"
      value_json = jsonencode("1.0")
    },
    {
      setting_id = "minify"
      value_json = jsonencode({ "css" : "off", "html" : "off", "js" : "off" })
    },
    {
      setting_id = "mobile_redirect"
      value_json = jsonencode({ "status" : "off", "mobile_subdomain" : null, "strip_uri" : false })
    },
    {
      setting_id = "opportunistic_encryption"
      value_json = jsonencode("on")
    },
    {
      setting_id = "opportunistic_onion"
      value_json = jsonencode("on")
    },
    {
      setting_id = "orange_to_orange"
      value_json = jsonencode("off")
    },
    {
      setting_id = "pq_keyex"
      value_json = jsonencode("on")
    },
    {
      setting_id = "privacy_pass"
      value_json = jsonencode("on")
    },
    {
      setting_id = "pseudo_ipv4"
      value_json = jsonencode("off")
    },
    {
      setting_id = "replace_insecure_js"
      value_json = jsonencode("on")
    },
    {
      setting_id = "rocket_loader"
      value_json = jsonencode("off")
    },
    {
      setting_id = "security_header"
      value_json = jsonencode({ "strict_transport_security" : { "enabled" : false, "max_age" : 0, "include_subdomains" : false, "preload" : false, "nosniff" : false } })
    },
    {
      setting_id = "security_level"
      value_json = jsonencode("medium")
    },
    {
      setting_id = "server_side_exclude"
      value_json = jsonencode("on")
    },
    {
      setting_id = "ssl"
      value_json = jsonencode("full")
    },
    {
      setting_id = "tls_1_2_only"
      value_json = jsonencode("off")
    },
    {
      setting_id = "tls_1_3"
      value_json = jsonencode("on")
    },
    {
      setting_id = "tls_client_auth"
      value_json = jsonencode("off")
    },
    {
      setting_id = "visitor_ip"
      value_json = jsonencode("on")
    },
    {
      setting_id = "waf"
      value_json = jsonencode("off")
    },
    {
      setting_id = "websockets"
      value_json = jsonencode("on")
    },
  ]
  profile_settings = var.profile == null ? {} : {
    for index, setting in local.free_standard_settings :
    format("%s_%03d", var.profile_key_prefix, index + 1) => setting
  }
  native_settings = { for key, setting in var.native_settings : key => {
    setting_id = setting.setting_id
    value_json = jsonencode(setting.value)
  } }
  base_settings = merge(local.profile_settings, var.settings, local.native_settings)
}

variable "profile" {
  description = "Optional shared zone settings profile."
  type        = string
  default     = null
  validation {
    condition     = var.profile == null || var.profile == "free-standard"
    error_message = "Unsupported zone profile."
  }
}

variable "profile_key_prefix" {
  description = "Stable existing resource key prefix for shared profile settings."
  type        = string
  default     = "profile_setting"
}

variable "native_settings" {
  description = "Additional Zone settings expressed as native Terraform values."
  type        = any
  default     = {}
  validation {
    condition = try(alltrue([for key, setting in var.native_settings :
      length(trimspace(key)) > 0 && length(trimspace(setting.setting_id)) > 0 && setting.value != null &&
      !contains(keys(var.settings), key)
    ]), false)
    error_message = "Each native setting needs a unique key, setting_id and non-null value."
  }
}
