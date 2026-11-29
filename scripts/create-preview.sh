#!/usr/bin/env bash

set -euo pipefail

# Validate arguments
if [[ $# -ne 3 ]]; then
  echo "Usage: $0 <pr-number> <branch-name> <image-tag>"
  exit 1
fi

PR_NUMBER="$1"
BRANCH_NAME="$2"
IMAGE_TAG="$3"

if [[ ! "$PR_NUMBER" =~ ^[1-9][0-9]{0,9}$ ]]; then
  echo "Invalid PR number"
  exit 1
fi

if [[ ! "$IMAGE_TAG" =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,127}$ ]]; then
  echo "Invalid image tag"
  exit 1
fi

# Generate a Kubernetes-compatible branch name
BRANCH_SLUG=$(printf '%s' "${BRANCH_NAME#feature/}" \
  | tr '[:upper:]' '[:lower:]' \
  | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' \
  | cut -c1-40 \
  | sed -E 's/-+$//')

BRANCH_SLUG="${BRANCH_SLUG:-preview}"

NAMESPACE="pr-${PR_NUMBER}-${BRANCH_SLUG}"
HOSTNAME="${NAMESPACE}.env.sedabn.com"
IMAGE="ghcr.io/sedabn/sedabn-test-website"

# Locate the repository
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Create a temporary configuration directory
TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

cp -R "$ROOT_DIR/k8s/base" "$TEMP_DIR/base"
mkdir -p "$TEMP_DIR/preview"

echo "Creating preview environment..."
echo "Namespace: $NAMESPACE"
echo "Hostname: $HOSTNAME"
echo "Image: $IMAGE:$IMAGE_TAG"

# Generate namespace manifest
cat > "$TEMP_DIR/preview/namespace.yaml" <<EOF
apiVersion: v1
kind: Namespace
metadata:
  name: $NAMESPACE
  labels:
    environment: preview
    managed-by: automation
    pr-number: "$PR_NUMBER"
EOF

# Generate environment-specific Kustomization
cat > "$TEMP_DIR/preview/kustomization.yaml" <<EOF
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization

namespace: $NAMESPACE

resources:
  - ../base
  - namespace.yaml

replicas:
  - name: sedabn-website
    count: 1

images:
  - name: $IMAGE
    newTag: $IMAGE_TAG

patches:
  - target:
      kind: Ingress
      name: sedabn-website
    patch: |-
      - op: replace
        path: /spec/rules/0/host
        value: $HOSTNAME
EOF

# Deploy the environment
kubectl apply -k "$TEMP_DIR/preview"

# Wait for application readiness
kubectl rollout status deployment/sedabn-website \
  -n "$NAMESPACE" \
  --timeout=180s

echo ""
echo "Preview environment successfully deployed!"
echo "Namespace: $NAMESPACE"
echo "URL: http://$HOSTNAME"