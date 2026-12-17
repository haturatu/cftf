locals {
  advertiser_host = "advertise.${var.zone_name}"
}

resource "cloudflare_dns_record" "advertiser" {
  for_each = var.advertiser_publish_dns ? var.origin_addresses : {}

  zone_id = var.zone_id
  name    = local.advertiser_host
  type    = "A"
  ttl     = 1
  content = each.value
  proxied = true
}

resource "cloudflare_turnstile_widget" "advertiser" {
  count = var.advertiser_create_turnstile ? 1 : 0

  account_id      = var.account_id
  name            = "0xhw Ads advertiser sign-in"
  domains         = [local.advertiser_host]
  mode            = "managed"
  clearance_level = "no_clearance"
}

resource "cloudflare_dns_record" "advertiser_sender" {
  for_each = var.advertiser_sender_dns == null ? {} : {
    spf   = { name = var.zone_name, value = var.advertiser_sender_dns.spf }
    dkim  = { name = "${var.advertiser_sender_dns.dkim_selector}._domainkey.${var.zone_name}", value = var.advertiser_sender_dns.dkim }
    dmarc = { name = "_dmarc.${var.zone_name}", value = var.advertiser_sender_dns.dmarc }
  }

  zone_id = var.zone_id
  name    = each.value.name
  type    = "TXT"
  ttl     = 1
  content = each.value.value
  proxied = false
}

output "advertiser_turnstile_site_key" {
  value = try(cloudflare_turnstile_widget.advertiser[0].sitekey, null)
}

output "advertiser_turnstile_secret_key" {
  value     = try(cloudflare_turnstile_widget.advertiser[0].secret, null)
  sensitive = true
}
