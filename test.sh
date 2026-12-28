#!/bin/bash
set -eu
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc Retreatly/Practice.swift Tests/main.swift -o "$tmp/check"
"$tmp/check"
