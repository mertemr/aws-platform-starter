account_email_domain = "example.com"
allowed_regions      = ["us-east-1", "eu-west-1"]
# The role landing-zone Terraform uses in member accounts, and a break-glass role.
scp_exempt_principal_arns = [
  "arn:aws:iam::*:role/OrganizationAccountAccessRole",
  "arn:aws:iam::*:role/BreakGlass",
]
