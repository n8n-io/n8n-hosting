#!/usr/bin/env bash
# Makes the release namespace enforce the restricted Pod Security Standard,
# the nearest kind gets to OpenShift's restricted-v2 SCC. The Postgres and
# Redis fixtures are already running, and the label does not evict them.
set -euo pipefail

kubectl label namespace default \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/enforce-version=latest \
  --overwrite
