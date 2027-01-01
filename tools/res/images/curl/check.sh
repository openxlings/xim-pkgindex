#!/bin/sh
# check.sh <before> <after>: what the command has to do on every system: a file over HTTPS with the peer verified, by
# HTTP/2, and a refusal where the certificates are not the peer's.
set -eu
here="$(mktemp -d)"; url=https://curl.se/ca/cacert.pem.sha256
$1curl$2 -q -fsSL --cacert /etc/ssl/certs/ca-certificates.crt -w '%{http_version}\n' -o "$here/f" "$url" | grep -qx 2
grep -qE '^[0-9a-f]{64}  cacert.pem$' "$here/f"
: > "$here/none"; code=0; $1curl$2 -q -fsS --cacert "$here/none" -o /dev/null "$url" 2> /dev/null || code=$?
[ "$code" = 77 ] || [ "$code" = 60 ] || { echo "curl: without certificates the end is $code"; exit 1; }
echo "curl: HTTPS, HTTP/2, and a peer nobody vouches for is refused"
