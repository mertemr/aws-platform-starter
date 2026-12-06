# Floci serves ECR on <account>.dkr.ecr.<region>.localhost:4566.
image_registry_domain = "dkr.ecr.us-east-1.localhost:4566"
listener_port         = 80
# The Docker host's own architecture; ARM64 would need QEMU on an x86 runner.
architecture = "X86_64"
