#!/usr/bin/env bash
# Restarts the integration while the agent waits for the crew's report: the run carries on from the workflow server.
set -euo pipefail
cd "$(dirname "$0")/.."
docker compose restart integration
echo "integration restarted; the waiting agent resumes when the crew reports"
