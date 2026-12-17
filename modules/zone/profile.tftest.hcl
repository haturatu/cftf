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
