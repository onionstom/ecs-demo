# Optional friendly URL + TLS. Uses an EXISTING public hosted zone (looked up, not created).

locals {
  enable_dns = var.domain_name != ""
  fqdn       = "${var.subdomain}.${var.domain_name}"
}

data "aws_route53_zone" "this" {
  count = local.enable_dns ? 1 : 0

  name         = var.domain_name
  private_zone = false
}

resource "aws_acm_certificate" "this" {
  count = local.enable_dns ? 1 : 0

  domain_name       = local.fqdn
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in flatten([for c in aws_acm_certificate.this : c.domain_validation_options]) :
    dvo.domain_name => {
      name   = dvo.resource_record_name
      type   = dvo.resource_record_type
      record = dvo.resource_record_value
    }
  }

  zone_id         = data.aws_route53_zone.this[0].zone_id
  name            = each.value.name
  type            = each.value.type
  records         = [each.value.record]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "this" {
  count = local.enable_dns ? 1 : 0

  certificate_arn         = aws_acm_certificate.this[0].arn
  validation_record_fqdns = [for r in aws_route53_record.cert_validation : r.fqdn]
}

resource "aws_route53_record" "app" {
  count = local.enable_dns ? 1 : 0

  zone_id = data.aws_route53_zone.this[0].zone_id
  name    = local.fqdn
  type    = "A"

  alias {
    name                   = aws_lb.this.dns_name
    zone_id                = aws_lb.this.zone_id
    evaluate_target_health = true
  }
}
