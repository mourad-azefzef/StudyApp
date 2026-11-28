#!/usr/bin/env bash
# Usage : ./gen-cert.sh 192.168.1.50
set -euo pipefail
HOST="${1:?IP ou nom du serveur}"
DIR="$(dirname "$0")/../nginx/certs"; mkdir -p "$DIR"
openssl req -x509 -nodes -days 825 -newkey rsa:2048 -keyout "$DIR/server.key" -out "$DIR/server.crt" \
  -subj "/CN=$HOST" -addext "subjectAltName=IP:$HOST,DNS:$HOST"
