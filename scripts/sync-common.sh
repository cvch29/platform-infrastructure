#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
FAIL=0
for d in stacks/*/; do
  if [[ "${1:-}" == "--check" ]]; then
    cmp -s stacks/common.tf.tmpl "${d}common.tf" || { echo "::error file=${d}common.tf::difiere de stacks/common.tf.tmpl (ejecutar scripts/sync-common.sh)"; FAIL=1; }
  else
    cp stacks/common.tf.tmpl "${d}common.tf"
  fi
done
exit "$FAIL"
