#!/bin/bash
# 构建 universal binary(arm64 + x86_64),Intel/Apple Silicon Mac 通用
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▶ 编译 universal binary(arm64 + x86_64)..."
swiftc -O -target arm64-apple-macos10.15 src/ocr.swift -o bin/ocr-arm64
swiftc -O -target x86_64-apple-macos10.15 src/ocr.swift -o bin/ocr-x86_64
lipo -create -output bin/ocr bin/ocr-arm64 bin/ocr-x86_64
rm -f bin/ocr-arm64 bin/ocr-x86_64

file bin/ocr
echo "✅ bin/ocr 构建完成"
