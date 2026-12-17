mock_provider "cloudflare" {}

variables {
  account_id  = "00000000000000000000000000000000"
  zone        = { id = "11111111111111111111111111111111", name = "example.invalid", type = "full", paused = false }
  dns_records = {}
  rulesets    = {}
  settings    = {}
}

run "profile_preserves_stable_setting_keys" {
  command = plan
  variables {
    profile            = "free-standard"
    profile_key_prefix = "zone_001_setting"
  }
  assert {
    condition     = length(cloudflare_zone_setting.managed) == 44 && contains(keys(cloudflare_zone_setting.managed), "zone_001_setting_001") && contains(keys(cloudflare_zone_setting.managed), "zone_001_setting_044")
    error_message = "The shared profile must preserve all existing setting addresses."
  }
}

run "free_rate_limit_is_composed_in_one_phase" {
  command = plan
  variables {
    rate_limit = { requests = 30 }
  }
  assert {
    condition     = length(cloudflare_ruleset.managed) == 1 && cloudflare_ruleset.managed["global_rate_limit"].phase == "http_ratelimit" && jsondecode(local.managed_rulesets["global_rate_limit"].rules_json)[0].ratelimit.requests_per_period == 30
    error_message = "The Free per-IP limit must be assembled as one zone entrypoint."
  }
}

run "reject_non_free_rate_limit_period" {
  command = plan
  variables {
    rate_limit = { requests = 30, period = 60 }
  }
  expect_failures = [var.rate_limit]
}

run "compose_managed_waf_and_sdk_cache" {
  command = plan
  variables {
    free_managed_waf = { id = "22222222222222222222222222222222" }
    sdk_cache        = { ruleset_id = "33333333333333333333333333333333", hostname = "serve.example.invalid", ref = "sdk_cache" }
    native_settings  = { ssl = { setting_id = "ssl", value = "strict" } }
  }
  assert {
    condition     = length(cloudflare_ruleset.managed_entrypoint) == 1 && length(cloudflare_ruleset.managed) == 1 && cloudflare_zone_setting.managed["ssl"].value == "strict" && output.import_inputs.managed_entrypoints["free_waf"].id == "22222222222222222222222222222222"
    error_message = "Native settings, Free WAF and SDK cache must compose and expose existing import IDs."
  }
}
