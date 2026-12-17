resource "cloudflare_ruleset" "managed" {
  for_each    = local.managed_rulesets
  zone_id     = cloudflare_zone.managed.id
  name        = each.value.name
  description = each.value.description
  kind        = each.value.kind
  phase       = each.value.phase
  rules       = try(jsondecode(each.value.rules_json), null)

  lifecycle {
    precondition {
      condition     = each.value.id != null || !contains(local.existing_zone_ruleset_phases, each.value.phase)
      error_message = "A zone entrypoint ruleset already exists for phase ${each.value.phase}. Set its existing id in the configuration, including a ruleset created by Terraform, instead of creating a duplicate."
    }
  }
}

# Cloudflare creates managed rulesets automatically. To deploy or override one,
# manage the zone phase entrypoint (kind = "zone") with execute rules that
# reference the managed ruleset id. The id here is the entrypoint ruleset id.
resource "cloudflare_ruleset" "managed_entrypoint" {
  for_each    = local.effective_managed_entrypoints
  zone_id     = cloudflare_zone.managed.id
  name        = each.value.name
  description = each.value.description
  kind        = "zone"
  phase       = each.value.phase
  rules       = try(jsondecode(each.value.rules_json), null)

  lifecycle {
    prevent_destroy = true
    precondition {
      condition     = each.value.id != null || !contains(local.existing_zone_ruleset_phases, each.value.phase)
      error_message = "A zone entrypoint ruleset already exists for phase ${each.value.phase}. Set its existing id in the configuration, including a ruleset created by Terraform, instead of creating a duplicate."
    }
  }
}
