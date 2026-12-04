#!/usr/bin/env bash

set -euo pipefail

HOST=$(hostname)

PERF_LOG="/var/tmp/${HOST}-perf-test.txt"
SAR_FILE="/var/tmp/sar.sar"

TEST_DIR="/tmp/trend_perf_test"

mkdir -p "${TEST_DIR}"

rm -f "${PERF_LOG}"
rm -f "${SAR_FILE}"

echo "Starting Trend Micro OAS Performance Test"

##############################################################################
# Baseline
##############################################################################

CPU_USE_BEF=$(sar 1 3 | awk '/Average/ {print 100-$NF}' | tail -1)
RAM_USE_BEF=$(free -m | awk '/Mem:/ {print $3}')

echo "CPU_USE_BEF=${CPU_USE_BEF}" >> "${PERF_LOG}"
echo "RAM_USE_BEF=${RAM_USE_BEF}" >> "${PERF_LOG}"

##############################################################################
# Start SAR Collection
##############################################################################

sar -r -u 5 24 -o "${SAR_FILE}" >/dev/null 2>&1 &
SAR_PID=$!

##############################################################################
# Generate Load
##############################################################################

for i in $(seq 1 50)
do
    dd if=/dev/urandom \
       of="${TEST_DIR}/file_${i}.dat" \
       bs=1M \
       count=20 \
       status=none

    cp "${TEST_DIR}/file_${i}.dat" \
       "${TEST_DIR}/copy_${i}.dat"
done

sleep 15

##############################################################################
# Peak Usage
##############################################################################

CPU_USE_MAX=$(sar 1 3 | awk '/Average/ {print 100-$NF}' | tail -1)

RAM_USE_MAX=$(free -m | awk '/Mem:/ {print $3}')

echo "CPU_USE_MAX=${CPU_USE_MAX}" >> "${PERF_LOG}"
echo "RAM_USE_MAX=${RAM_USE_MAX}" >> "${PERF_LOG}"

##############################################################################
# Stop Collection
##############################################################################

kill "${SAR_PID}" || true

sleep 5

##############################################################################
# Current Usage
##############################################################################

CPU_USE=$(sar 1 3 | awk '/Average/ {print 100-$NF}' | tail -1)

RAM_USE=$(free -m | awk '/Mem:/ {print $3}')

echo "CPU_USE=${CPU_USE}" >> "${PERF_LOG}"
echo "RAM_USE=${RAM_USE}" >> "${PERF_LOG}"

##############################################################################
# Wait for Agent Recovery
##############################################################################

sleep 30

CPU_USE_AFT=$(sar 1 3 | awk '/Average/ {print 100-$NF}' | tail -1)

RAM_USE_AFT=$(free -m | awk '/Mem:/ {print $3}')

echo "CPU_USE_AFT=${CPU_USE_AFT}" >> "${PERF_LOG}"
echo "RAM_USE_AFT=${RAM_USE_AFT}" >> "${PERF_LOG}"

##############################################################################
# Cleanup
##############################################################################

rm -rf "${TEST_DIR}"

echo "Trend Performance Test Completed"

exit 0
