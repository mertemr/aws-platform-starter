account_name        = "workload-prod"
deploy_environments = ["prod"]
monthly_budget_usd  = 1500
service_budgets     = { example-app = 400 }
# No pull-request plan role here: PR code never gets prod credentials (enforced in IAM).
create_plan_role = false
