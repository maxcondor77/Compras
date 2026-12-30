#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
binary="$(mktemp -t compras-testes)"
trap 'rm -f "$binary"' EXIT
xcrun swiftc ComprasDeCasa/Models.swift Tests/main.swift -o "$binary"
"$binary"
