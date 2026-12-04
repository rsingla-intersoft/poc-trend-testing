#!/bin/bash

set -euo pipefail

##############################################################################
# Trend Micro Agent Deployment Script
# Jenkins PoC Version
##############################################################################

LOG_DIR="/opt/trend-micro-lab/logs"
mkdir -p "${LOG_DIR}"

LOG_FILE="${LOG_DIR}/agent-install.log"

exec > >(tee -a "${LOG_FILE}")
exec 2>&1

RESULTS_FILE="${TM_RESULTS_FILE:-/opt/trend-micro-lab/run/results.tsv}"

mkdir -p "$(dirname "${RESULTS_FILE}")"

record_result() {
    local TEST="$1"
    local RESULT="$2"

    grep -q "^${TEST}[[:space:]]" "${RESULTS_FILE}" 2>/dev/null && \
        sed -i "/^${TEST}[[:space:]]/d" "${RESULTS_FILE}"

    echo -e "${TEST}\t${RESULT}" >> "${RESULTS_FILE}"
}

cleanup() {
    rm -f /tmp/PlatformDetection

    # Keep downloaded packages for troubleshooting
    echo "[DEBUG] Keeping downloaded package in /tmp"
}

trap cleanup EXIT

##############################################################################
# Validate Environment
##############################################################################

if [[ $EUID -ne 0 ]]; then
    echo "[ERROR] Run as root"
    record_result installation FAIL
    exit 1
fi

for cmd in curl systemctl; do
    command -v "$cmd" >/dev/null || {
        echo "[ERROR] Missing dependency: $cmd"
        record_result installation FAIL
        exit 1
    }
done

##############################################################################
# Required Jenkins Variables
##############################################################################

: "${DSM:?DSM variable not set}"

if [[ "${DSM}" != "CLA" ]]; then
    : "${TM_TENANT_ID:?TM_TENANT_ID not set}"
    : "${TM_TOKEN:?TM_TOKEN not set}"
fi

##############################################################################
# Console Selection
##############################################################################

case "${DSM}" in

    CLO)
        ACTIVATIONURL="dsm://agents.workload.de-1.cloudone.trendmicro.com:443/"
        MANAGERURL="https://workload.de-1.cloudone.trendmicro.com:443"

        TM_POLICY_ID="${TM_POLICY_ID:-958}"
        TM_GROUP_ID="${TM_GROUP_ID:-1163}"
    ;;

    CLA)
        ACTIVATIONURL="dsm://DSM-POC-SAP-DSMELB-1V88INY3MOQ9D-465374851.eu-central-1.elb.amazonaws.com:443/"
        MANAGERURL="https://DSM-POC-SAP-DSMELB-1V88INY3MOQ9D-465374851.eu-central-1.elb.amazonaws.com"

        TM_POLICY_ID="${TM_POLICY_ID:-252}"
        TM_GROUP_ID="${TM_GROUP_ID:-161}"
    ;;

    VI1)
        ACTIVATIONURL="dsm://agents.workload.ca-1.cloudone.trendmicro.com:443/"
        MANAGERURL="https://workload.ca-1.cloudone.trendmicro.com:443"

        TM_POLICY_ID="${TM_POLICY_ID:-69}"
        TM_GROUP_ID="${TM_GROUP_ID:-1}"
    ;;

    *)
        echo "[ERROR] Unsupported DSM: ${DSM}"
        record_result installation FAIL
        exit 1
    ;;
esac

##############################################################################
# Detect Platform
##############################################################################

echo "[INFO] Downloading platform detection script"

curl \
    --silent \
    --show-error \
    --fail \
    --tlsv1.2 \
    -L \
    "${MANAGERURL}/software/deploymentscript/platform/linuxdetectscriptv1/" \
    -o /tmp/PlatformDetection

test -s /tmp/PlatformDetection

source /tmp/PlatformDetection

platform_detect

if [[ -z "${linuxPlatform:-}" || -z "${isRPM:-}" ]]; then
    echo "[ERROR] Unsupported Linux platform"
    record_result installation FAIL
    exit 1
fi

echo "[INFO] Platform: ${linuxPlatform}"

echo "[DEBUG] DSM=${DSM}"

if [[ "${DSM}" != "CLA" ]]; then
    echo "[DEBUG] TM_TENANT_ID=${TM_TENANT_ID}"
    echo "[DEBUG] TM_POLICY_ID=${TM_POLICY_ID}"
fi

##############################################################################
# Download Agent
##############################################################################

if [[ "${isRPM}" == "1" ]]; then
    PACKAGE="agent.rpm"
else
    PACKAGE="agent.deb"
fi

echo "[INFO] Downloading agent package"

curl \
    --silent \
    --show-error \
    --fail \
    --tlsv1.2 \
    -H "Agent-Version-Control: on" \
    -L \
    "${MANAGERURL}/software/agent/${runningPlatform}${majorVersion}/${archType}/${PACKAGE}?tenantID=8446" \
    -o "/tmp/${PACKAGE}"

test -s "/tmp/${PACKAGE}"

##############################################################################
# Download Validation / Debug
##############################################################################

echo
echo "=================================================="
echo "[DEBUG] DOWNLOAD VALIDATION"
echo "=================================================="

echo "[DEBUG] Downloaded package:"
ls -lh "/tmp/${PACKAGE}"

echo
echo "[DEBUG] File type:"
file "/tmp/${PACKAGE}" || true

echo
if [[ "${isRPM}" == "1" ]]; then
    echo "[DEBUG] RPM signature verification:"
    rpm -Kv "/tmp/${PACKAGE}" || true
fi

echo
echo "[DEBUG] Package header preview:"
head -10 "/tmp/${PACKAGE}" || true

echo
echo "[DEBUG] SHA256:"
sha256sum "/tmp/${PACKAGE}" || true

echo
echo "=================================================="

##############################################################################
# Install Agent
##############################################################################

echo "[INFO] Installing package"

if [[ "${isRPM}" == "1" ]]; then
    rpm -Uvh "/tmp/${PACKAGE}" || {
        echo
        echo "[ERROR] RPM installation failed"

        echo
        echo "[DEBUG] RPM package information:"
        rpm -qip "/tmp/${PACKAGE}" || true

        echo
        echo "[DEBUG] RPM signature information:"
        rpm -Kv "/tmp/${PACKAGE}" || true

        record_result installation FAIL
        exit 1
    }
else
    dpkg -i "/tmp/${PACKAGE}"
fi

sleep 20

##############################################################################
# Validate Installation
##############################################################################

if [[ -x /opt/ds_agent/dsa_control ]]; then
    echo "[INFO] Agent binaries detected"
else
    echo "[ERROR] Agent binaries missing"
    record_result installation FAIL
    exit 1
fi

systemctl restart ds_agent || true

sleep 10

if systemctl is-active ds_agent >/dev/null 2>&1; then
    echo "[INFO] ds_agent service running"
else
    echo "[ERROR] ds_agent service failed"
    record_result installation FAIL
    exit 1
fi

##############################################################################
# Activation
##############################################################################

echo "[INFO] Activating agent"

if [[ "${DSM}" == "CLA" ]]; then

    /opt/ds_agent/dsa_control -r

    /opt/ds_agent/dsa_control \
        -a "${ACTIVATIONURL}" \
        "policyid:${TM_POLICY_ID}" \
        "groupid:${TM_GROUP_ID}"

else

    /opt/ds_agent/dsa_control -r

    /opt/ds_agent/dsa_control \
        -a "${ACTIVATIONURL}" \
        "tenantID:${TM_TENANT_ID}" \
        "token:${TM_TOKEN}" \
        "policyid:${TM_POLICY_ID}" \
        "groupid:${TM_GROUP_ID}"

fi

sleep 30

##############################################################################
# Validate Registration
##############################################################################

if /opt/ds_agent/dsa_query -c GetAgentStatus | grep -qi "online"; then
    echo "[INFO] Agent registered successfully"
else
    echo "[WARNING] Registration status could not be confirmed"
fi

##############################################################################
# Installation Result
##############################################################################

record_result installation PASS

echo "[INFO] Trend Agent installation completed"

exit 0
