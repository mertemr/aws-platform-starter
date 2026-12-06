account_name        = "shared-services"
deploy_environments = ["release"]
# The release role only pushes images; it gets no AdministratorAccess.
ecr_push_repositories = ["example-app"]
monthly_budget_usd    = 100
