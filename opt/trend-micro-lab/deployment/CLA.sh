#!/usr/bin/env bash

set -euo pipefail

export DSM=CLA

exec /opt/trend-micro-lab/scripts/AgentDeploymentScript_Linux.sh "$@"
