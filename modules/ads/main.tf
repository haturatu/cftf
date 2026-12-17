locals {
  admin    = "ads.${var.zone_name}"
  delivery = "serve.${var.zone_name}"
  media    = "media.${var.zone_name}"
  origins = merge(
    { for name, address in var.origin_addresses : "admin-${name}" => { host = local.admin, address = address } },
    { for name, address in var.origin_addresses : "delivery-${name}" => { host = local.delivery, address = address } },
  )
}

resource "cloudflare_zero_trust_access_identity_provider" "otp" {
  account_id = var.account_id
  name       = "Email one-time PIN"
  type       = "onetimepin"
  config     = {}
}

resource "cloudflare_zero_trust_access_application" "admin" {
  account_id           = var.account_id
  name                 = "Private ad administration"
  domain               = local.admin
  type                 = "self_hosted"
  app_launcher_visible = false
  allowed_idps         = [cloudflare_zero_trust_access_identity_provider.otp.id]
  session_duration     = "12h"
  policies = [{
    name       = "Owner"
    decision   = "allow"
    precedence = 1
    include    = [{ email = { email = var.admin_email } }]
  }]
  lifecycle { prevent_destroy = true }
}

resource "cloudflare_dns_record" "origin" {
  for_each = local.origins

  zone_id = var.zone_id
  name    = each.value.host
  type    = "A"
  ttl     = 1
  content = each.value.address
  proxied = true

  depends_on = [cloudflare_zero_trust_access_application.admin]
}

resource "cloudflare_r2_bucket" "media" {
  account_id   = var.account_id
  name         = var.bucket_name
  location     = "apac"
  jurisdiction = "default"
  lifecycle { prevent_destroy = true }
}

resource "cloudflare_r2_managed_domain" "media" {
  account_id   = var.account_id
  bucket_name  = cloudflare_r2_bucket.media.name
  jurisdiction = cloudflare_r2_bucket.media.jurisdiction
  enabled      = false
}

resource "cloudflare_r2_custom_domain" "media" {
  account_id   = var.account_id
  bucket_name  = cloudflare_r2_bucket.media.name
  domain       = local.media
  zone_id      = var.zone_id
  jurisdiction = cloudflare_r2_bucket.media.jurisdiction
  enabled      = true
  min_tls      = "1.2"
}

output "access_audience" {
  value     = cloudflare_zero_trust_access_application.admin.aud
  sensitive = true
}

resource "cloudflare_ruleset" "delivery_region" {
  zone_id     = var.zone_id
  name        = "Ad delivery region"
  description = "Set the subdivision header only for the advertising delivery API."
  kind        = "zone"
  phase       = "http_request_late_transform"

  rules = [{
    ref         = "ad_delivery_region"
    description = "Enrich only ad delivery requests with an ISO subdivision"
    expression  = format("(http.host eq %s and http.request.uri.path eq \"/v1/ads\")", jsonencode(local.delivery))
    action      = "rewrite"
    enabled     = true
    action_parameters = {
      headers = {
        "x-adpls-region" = {
          operation  = "set"
          expression = "concat(ip.src.country, \"-\", ip.src.region_code)"
        }
      }
    }
  }]
}
