#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
swiftc -swift-version 5 -warnings-as-errors -parse-as-library -typecheck Sources/*.swift
swiftc -swift-version 5 -warnings-as-errors -parse-as-library Sources/{Accessibility,InputGate,Overlay,Reading}.swift Tests/Checks.swift -o "$temp/checks"
"$temp/checks"
