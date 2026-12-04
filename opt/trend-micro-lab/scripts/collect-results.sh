#!/bin/bash

RESULT_DIR=$1

mkdir -p "${RESULT_DIR}"

cp trend-test.log "${RESULT_DIR}/" 2>/dev/null || true

cp /var/tmp/*perf-test* "${RESULT_DIR}/" 2>/dev/null || true

cp /var/tmp/sar* "${RESULT_DIR}/" 2>/dev/null || true
