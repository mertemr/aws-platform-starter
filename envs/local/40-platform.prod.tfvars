environment                 = "prod"
vpc_cidr                    = "10.20.0.0/16"
az_count                    = 3
nat_mode                    = "per_az"
alb_deletion_protection     = false
secret_recovery_window_days = 0
service_secrets = {
  example-app = ["api-token", "signing-key"]
}
