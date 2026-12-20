#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for d in stacks/*/; do
  terraform -chdir="$d" init -backend=false -input=false -upgrade
  terraform -chdir="$d" providers lock -platform=linux_amd64 -platform=linux_arm64 -platform=darwin_arm64 -platform=windows_amd64
done
