#!/usr/bin/env bash

set -euo pipefail

export DSM=VI1

exec /opt/trend-micro-lab/scripts/AgentDeploymentScript_Linux.sh "$@"
