#!/usr/bin/env bash
# Build the example app for the Docker host's architecture and push it to the Floci ECR
# repository in the shared-services account. CI builds and pushes the multi-arch image to
# real ECR in its own workflow; this script is the local equivalent.
#
#   scripts/push-image.sh <tag>
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TAG="${1:?usage: scripts/push-image.sh <tag>}"
source "$ROOT/tests/integration/lib.sh"

SHARED="$(account shared-services)"
REGISTRY="$SHARED.dkr.ecr.us-east-1.localhost:4566"
IMAGE="$REGISTRY/example-app:$TAG"

as_role "$SHARED" OrganizationAccountAccessRole aws ecr get-login-password \
  | docker login --username AWS --password-stdin "$REGISTRY" >/dev/null

# The Floci registry speaks plain HTTP. The classic image store treats any host that resolves
# to loopback as insecure, so a plain `docker push` works there. The containerd image store
# (seen with Docker 29.10.2) only does that for a literal localhost or 127.0.0.1, not for
# <account>.dkr.ecr.<region>.localhost, so there BuildKit pushes and is told the registry is
# plain HTTP.
if [[ "$(docker info --format '{{json .DriverStatus}}')" == *io.containerd.snapshotter* ]]; then
  docker build --build-arg VERSION="$TAG" \
    --output "type=image,name=$IMAGE,push=true,registry.insecure=true" "$ROOT/app"
else
  docker build --build-arg VERSION="$TAG" -t "$IMAGE" "$ROOT/app"
  docker push --quiet "$IMAGE"
fi
docker logout "$REGISTRY" >/dev/null
echo "pushed $IMAGE"
