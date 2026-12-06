environment                 = "dev"
vpc_cidr                    = "10.10.0.0/16"
nat_mode                    = "single"
alb_deletion_protection     = false
secret_recovery_window_days = 0
service_secrets = {
  example-app = ["api-token", "signing-key"]
}
