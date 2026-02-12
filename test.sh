#!/bin/bash
set -euo pipefail

BASE_URL="http://localhost:8080"

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

run_test() {
    local description="$1"
    local path="$2"
    local expected_code="$3"

    local response
    response=$(curl --noproxy '*' -s -w "\n%{http_code}" "$BASE_URL$path")
    local body
    body=$(echo "$response" | head -n -1)
    local code
    code=$(echo "$response" | tail -n 1)

    if [ "$code" = "$expected_code" ]; then
        echo -e "${GREEN}PASS${NC} | $description"
    else
        echo -e "${RED}FAIL${NC} | $description"
    fi
    echo "       URL:      $BASE_URL$path"
    echo "       Expected: HTTP $expected_code"
    echo "       Got:      HTTP $code"
    if [ -n "$body" ]; then
        echo "       Body:     $body"
    fi
    echo ""
}

echo "=============================================="
echo " nginx proxy_ssl_verify demo"
echo "=============================================="
echo ""

echo "--- CN (Common Name) ---"
echo ""
run_test \
    "CN matches hostname (CN=backend-valid, host=backend-valid)" \
    "/cn-match/" \
    "200"

run_test \
    "CN does NOT match hostname (CN=wrong-hostname, host=backend-invalid)" \
    "/cn-mismatch/" \
    "502"

echo "--- SAN (Subject Alternative Name) ---"
echo ""
run_test \
    "SAN matches hostname (SAN=DNS:backend-valid, host=backend-valid)" \
    "/san-match/" \
    "200"

run_test \
    "SAN does NOT match hostname (SAN=DNS:wrong-hostname, host=backend-invalid)" \
    "/san-mismatch/" \
    "502"

echo "--- Verification disabled (for comparison) ---"
echo ""
run_test \
    "proxy_ssl_verify OFF (same invalid cert, but no check)" \
    "/no-verify/" \
    "200"

echo "=============================================="
echo " Proxy error log (last 20 lines):"
echo "=============================================="
docker logs nginx-proxy 2>&1 | grep -i "ssl\|upstream\|error" | tail -20 || true
