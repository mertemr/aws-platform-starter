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

docker build --build-arg VERSION="$TAG" -t "$IMAGE" "$ROOT/app"
docker push --quiet "$IMAGE"
docker logout "$REGISTRY" >/dev/null
echo "pushed $IMAGE"
