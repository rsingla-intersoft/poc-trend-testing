#!/usr/bin/env bash

set -euo pipefail

export DSM=CLO

exec /opt/trend-micro-lab/scripts/AgentDeploymentScript_Linux.sh "$@"
