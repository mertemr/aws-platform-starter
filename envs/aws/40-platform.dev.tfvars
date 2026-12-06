environment     = "dev"
vpc_cidr        = "10.10.0.0/16"
nat_mode        = "single"
certificate_arn = "arn:aws:acm:us-east-1:444444444444:certificate/REPLACE-ME"
service_secrets = {
  example-app = ["api-token", "signing-key"]
}
