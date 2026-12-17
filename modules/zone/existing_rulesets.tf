data "cloudflare_rulesets" "existing" {
  count   = length(local.managed_rulesets) + length(local.effective_managed_entrypoints) > 0 ? 1 : 0
  zone_id = var.zone.id
}
