account_email_domain       = "example.com"
close_accounts_on_deletion = true
allowed_regions            = ["us-east-1", "eu-west-1"]
# Locally Terraform reaches member accounts through the role Organizations creates.
# On AWS this is the dedicated landing-zone deployer role (see envs/aws).
scp_exempt_principal_arns = ["arn:aws:iam::*:role/OrganizationAccountAccessRole"]
