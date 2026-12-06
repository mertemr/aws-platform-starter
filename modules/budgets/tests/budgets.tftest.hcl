mock_provider "aws" {
  override_during = plan
}

variables {
  account_id          = "111111111111"
  name_prefix         = "dev"
  monthly_limit_usd   = 200
  notification_emails = ["finops@example.com"]
  tag_budgets = {
    example-app = { tag_key = "Service", tag_value = "example-app", limit_usd = 50 }
  }
}

run "account_and_tag_budgets" {
  command = plan

  assert {
    condition     = aws_budgets_budget.this["account"].limit_amount == "200.00" && length(aws_budgets_budget.this["account"].cost_filter) == 0
    error_message = "Account budget has the limit and no filter."
  }

  assert {
    condition     = one(one(aws_budgets_budget.this["tag-example-app"].cost_filter).values) == "user:Service$example-app"
    error_message = "Tag budget filters on the cost allocation tag."
  }
}

run "forecast_and_actual_alerts" {
  command = plan

  assert {
    condition     = length(aws_budgets_budget.this["account"].notification) == 3
    error_message = "Three default alerts."
  }
}

run "rejects_alerts_without_subscribers" {
  command = plan

  variables {
    notification_emails = []
  }

  expect_failures = [aws_budgets_budget.this["account"], aws_budgets_budget.this["tag-example-app"]]
}
