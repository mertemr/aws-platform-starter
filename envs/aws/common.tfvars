# Real AWS. Null on purpose: no emulator endpoints, no skip flags.
aws_endpoint = null
region       = "us-east-1"
name_prefix  = "aps"

tags = {
  Project     = "aws-platform-starter"
  Owner       = "platform-team"
  CostCenter  = "platform"
  ManagedBy   = "terraform"
  Repository  = "github.com/example-org/aws-platform-starter"
  Environment = "shared"
}
