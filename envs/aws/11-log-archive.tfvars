member_role_name = "OrganizationAccountAccessRole"

trail = {
  object_lock_mode = "COMPLIANCE"
  retention_days   = 365
  expiration_days  = 730
  force_destroy    = false
  enforce_tls      = true
}
