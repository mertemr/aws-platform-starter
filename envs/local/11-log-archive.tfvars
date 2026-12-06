# Floci creates this role in every account it vends, as Organizations does.
member_role_name = "OrganizationAccountAccessRole"

# Throwaway settings: Floci is discarded after each run. Production uses COMPLIANCE and a year
# (see envs/aws/11-log-archive.tfvars).
trail = {
  object_lock_mode = "GOVERNANCE"
  retention_days   = 1
  expiration_days  = 1
  force_destroy    = true
  # Floci serves plain HTTP on 4566; TLS-only would refuse Terraform itself.
  enforce_tls = false
}
