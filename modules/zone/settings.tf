resource "cloudflare_zone_setting" "managed" {
  for_each   = local.managed_settings
  zone_id    = cloudflare_zone.managed.id
  setting_id = each.value.setting_id
  value      = try(jsondecode(each.value.value_json), null)

  lifecycle {
    precondition {
      condition     = length(distinct([for setting in values(local.managed_settings) : setting.setting_id])) == length(local.managed_settings)
      error_message = "A zone setting may only be managed once across profile and overrides."
    }
  }
}
