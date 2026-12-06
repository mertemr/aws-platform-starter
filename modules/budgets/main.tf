locals {
  # Cost Explorer's tag filter syntax is "user:<key>$<value>".
  budgets = merge(
    { account = { limit = var.monthly_limit_usd, filter = null } },
    { for k, b in var.tag_budgets : "tag-${k}" => { limit = b.limit_usd, filter = format("user:%s$%s", b.tag_key, b.tag_value) } },
  )
}

resource "aws_budgets_budget" "this" {
  for_each = local.budgets

  account_id   = var.account_id
  name         = "${var.name_prefix}-${each.key}-monthly"
  budget_type  = "COST"
  limit_amount = format("%.2f", each.value.limit)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"
  tags         = var.tags

  dynamic "cost_filter" {
    for_each = each.value.filter == null ? [] : [each.value.filter]
    content {
      name   = "TagKeyValue"
      values = [cost_filter.value]
    }
  }

  dynamic "notification" {
    for_each = var.alerts
    content {
      comparison_operator        = "GREATER_THAN"
      threshold                  = notification.value.threshold
      threshold_type             = "PERCENTAGE"
      notification_type          = notification.value.type
      subscriber_email_addresses = var.notification_emails
      subscriber_sns_topic_arns  = var.sns_topic_arns
    }
  }

  lifecycle {
    precondition {
      condition     = length(var.alerts) == 0 || length(var.notification_emails) + length(var.sns_topic_arns) > 0
      error_message = "Alerts need at least one email or SNS subscriber."
    }
  }
}
