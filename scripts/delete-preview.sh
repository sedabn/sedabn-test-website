#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <pr-number>"
  exit 1
fi

PR_NUMBER="$1"

if [[ ! "$PR_NUMBER" =~ ^[1-9][0-9]{0,9}$ ]]; then
  echo "Invalid PR number"
  exit 1
fi

echo "Searching for preview environments for PR #$PR_NUMBER..."

SELECTOR="environment=preview,managed-by=automation,pr-number=$PR_NUMBER"

NAMESPACES=$(kubectl get namespaces \
  -l "$SELECTOR" \
  -o jsonpath='{.items[*].metadata.name}')

if [[ -z "$NAMESPACES" ]]; then
  echo "No preview environment found. Nothing to delete."
  exit 0
fi

for NAMESPACE in $NAMESPACES; do
  if [[ "$NAMESPACE" != pr-"$PR_NUMBER"-* ]]; then
    echo "Unexpected namespace: $NAMESPACE"
    exit 1
  fi

  echo "Deleting namespace: $NAMESPACE"

  kubectl delete namespace "$NAMESPACE" \
    --ignore-not-found=true \
    --wait=true \
    --timeout=180s
done

echo "Preview cleanup completed successfully."