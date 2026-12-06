environment     = "prod"
vpc_cidr        = "10.20.0.0/16"
az_count        = 3
nat_mode        = "per_az"
certificate_arn = "arn:aws:acm:us-east-1:555555555555:certificate/REPLACE-ME"
service_secrets = {
  example-app = ["api-token", "signing-key"]
}
