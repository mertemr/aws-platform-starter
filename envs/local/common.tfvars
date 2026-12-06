# Floci target. scripts/tf.sh also exports aws_endpoint, account IDs and the role to assume.
region      = "us-east-1"
name_prefix = "aps"

tags = {
  Project     = "aws-platform-starter"
  Owner       = "platform-team"
  CostCenter  = "platform"
  ManagedBy   = "terraform"
  Repository  = "github.com/example-org/aws-platform-starter"
  Environment = "local"
}
