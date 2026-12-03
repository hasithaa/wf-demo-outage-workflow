#!/usr/bin/env bash
# Clears the demo screens (the grid's cases and feeders). Runs in ICP and Temporal are kept.
set -euo pipefail
curl -s -X POST localhost:8090/api/reset >/dev/null && echo "grid reset"
