mock_provider "cloudflare" {}

override_resource {
  target = cloudflare_zone.managed
  values = { id = "11111111111111111111111111111111" }
}

override_resource {
  target = cloudflare_ruleset.managed["shared_cache"]
  values = { id = "22222222222222222222222222222222" }
}

variables {
  account_id  = "00000000000000000000000000000000"
  zone        = { id = "11111111111111111111111111111111", name = "example.invalid", type = "full", paused = false }
  dns_records = {}
  settings    = {}
  rulesets = {
    shared_cache = {
      id         = "22222222222222222222222222222222"
      name       = "Shared cache settings"
      kind       = "zone"
      phase      = "http_request_cache_settings"
      rules_json = jsonencode([{ ref = "other_host", action = "set_cache_settings", expression = "http.host eq \"other.example.invalid\"", action_parameters = { cache = false } }])
    }
  }
}

run "news_cache_is_opt_in" {
  command = plan
  assert {
    condition     = length(local.managed_rulesets) == 1
    error_message = "A zone alone must not enable news caching."
  }
}

run "keep_other_hosts_and_use_origin_cache_control" {
  command = plan
  variables {
    news_cache = {
      hostname = "news.example.invalid"
      locales  = ["en", "ja", "zh-cn"]
    }
  }
  assert {
    condition     = local.managed_rulesets["shared_cache"].id == "22222222222222222222222222222222" && jsondecode(local.managed_rulesets["shared_cache"].rules_json)[0].ref == "other_host"
    error_message = "Adding news rules must retain the existing cache entrypoint and its other rules."
  }
  assert {
    condition     = jsondecode(local.managed_rulesets["shared_cache"].rules_json)[1].action_parameters.edge_ttl.mode == "bypass_by_default" && !jsondecode(local.managed_rulesets["shared_cache"].rules_json)[2].action_parameters.cache
    error_message = "Public news requests must honor origin cache headers and other news requests must bypass cache."
  }
  assert {
    condition     = length(jsondecode(local.managed_rulesets["http_request_transform"].rules_json)) == 1
    error_message = "News caching needs a single rewrite rule for known tracking parameters."
  }
}

run "sdk_cache_is_combined_with_news_cache" {
  command = plan
  variables {
    rulesets   = {}
    sdk_cache  = { ruleset_id = "22222222222222222222222222222222", hostname = "serve.example.invalid", ref = "sdk_cache" }
    news_cache = { hostname = "news.example.invalid", locales = ["en"] }
  }
  assert {
    condition     = length(jsondecode(local.managed_rulesets["http_request_cache_settings"].rules_json)) == 3 && jsondecode(local.managed_rulesets["http_request_cache_settings"].rules_json)[0].ref == "sdk_cache"
    error_message = "The SDK and news cache rules must share one existing phase entrypoint."
  }
}
