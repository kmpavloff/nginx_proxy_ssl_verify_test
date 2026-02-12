#!/bin/bash
set -euo pipefail

CERTS_DIR="certs"
rm -rf "$CERTS_DIR"
mkdir -p "$CERTS_DIR"/{ca,cn-match,cn-mismatch,san-match,san-mismatch}

echo "=== Generating CA ==="
openssl genrsa -out "$CERTS_DIR/ca/ca.key" 2048 2>/dev/null
openssl req -x509 -new -nodes -key "$CERTS_DIR/ca/ca.key" \
  -sha256 -days 365 -out "$CERTS_DIR/ca/ca.crt" \
  -subj "/CN=Demo CA"

# ---------- CN certificates (without SAN) ----------

echo "=== 1. CN match: CN=backend-valid (matches docker hostname) ==="
openssl genrsa -out "$CERTS_DIR/cn-match/server.key" 2048 2>/dev/null
openssl req -new -key "$CERTS_DIR/cn-match/server.key" \
  -out "$CERTS_DIR/cn-match/server.csr" \
  -subj "/CN=backend-valid"
openssl x509 -req -in "$CERTS_DIR/cn-match/server.csr" \
  -CA "$CERTS_DIR/ca/ca.crt" -CAkey "$CERTS_DIR/ca/ca.key" \
  -CAcreateserial -out "$CERTS_DIR/cn-match/server.crt" -days 365 2>/dev/null

echo "=== 2. CN mismatch: CN=wrong-hostname (does NOT match docker hostname backend-invalid) ==="
openssl genrsa -out "$CERTS_DIR/cn-mismatch/server.key" 2048 2>/dev/null
openssl req -new -key "$CERTS_DIR/cn-mismatch/server.key" \
  -out "$CERTS_DIR/cn-mismatch/server.csr" \
  -subj "/CN=wrong-hostname"
openssl x509 -req -in "$CERTS_DIR/cn-mismatch/server.csr" \
  -CA "$CERTS_DIR/ca/ca.crt" -CAkey "$CERTS_DIR/ca/ca.key" \
  -CAcreateserial -out "$CERTS_DIR/cn-mismatch/server.crt" -days 365 2>/dev/null

# ---------- SAN certificates ----------

echo "=== 3. SAN match: SAN=DNS:backend-valid (matches docker hostname) ==="
openssl genrsa -out "$CERTS_DIR/san-match/server.key" 2048 2>/dev/null
openssl req -new -key "$CERTS_DIR/san-match/server.key" \
  -out "$CERTS_DIR/san-match/server.csr" \
  -subj "/CN=irrelevant-cn"
cat > "$CERTS_DIR/san-match/ext.cnf" <<EOF
subjectAltName=DNS:backend-valid
EOF
openssl x509 -req -in "$CERTS_DIR/san-match/server.csr" \
  -CA "$CERTS_DIR/ca/ca.crt" -CAkey "$CERTS_DIR/ca/ca.key" \
  -CAcreateserial -out "$CERTS_DIR/san-match/server.crt" -days 365 \
  -extfile "$CERTS_DIR/san-match/ext.cnf" 2>/dev/null

echo "=== 4. SAN mismatch: SAN=DNS:wrong-hostname (does NOT match docker hostname backend-invalid) ==="
openssl genrsa -out "$CERTS_DIR/san-mismatch/server.key" 2048 2>/dev/null
openssl req -new -key "$CERTS_DIR/san-mismatch/server.key" \
  -out "$CERTS_DIR/san-mismatch/server.csr" \
  -subj "/CN=irrelevant-cn"
cat > "$CERTS_DIR/san-mismatch/ext.cnf" <<EOF
subjectAltName=DNS:wrong-hostname
EOF
openssl x509 -req -in "$CERTS_DIR/san-mismatch/server.csr" \
  -CA "$CERTS_DIR/ca/ca.crt" -CAkey "$CERTS_DIR/ca/ca.key" \
  -CAcreateserial -out "$CERTS_DIR/san-mismatch/server.crt" -days 365 \
  -extfile "$CERTS_DIR/san-mismatch/ext.cnf" 2>/dev/null

echo ""
echo "=== Certificate summary ==="
echo ""
echo "--- cn-match (CN=backend-valid, no SAN) ---"
openssl x509 -in "$CERTS_DIR/cn-match/server.crt" -noout -subject -ext subjectAltName 2>/dev/null || true
echo ""
echo "--- cn-mismatch (CN=wrong-hostname, no SAN) ---"
openssl x509 -in "$CERTS_DIR/cn-mismatch/server.crt" -noout -subject -ext subjectAltName 2>/dev/null || true
echo ""
echo "--- san-match (CN=irrelevant-cn, SAN=DNS:backend-valid) ---"
openssl x509 -in "$CERTS_DIR/san-match/server.crt" -noout -subject -ext subjectAltName 2>/dev/null || true
echo ""
echo "--- san-mismatch (CN=irrelevant-cn, SAN=DNS:wrong-hostname) ---"
openssl x509 -in "$CERTS_DIR/san-mismatch/server.crt" -noout -subject -ext subjectAltName 2>/dev/null || true
echo ""
echo "All certificates generated in $CERTS_DIR/"
