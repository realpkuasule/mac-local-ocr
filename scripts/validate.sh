#!/bin/bash
# npm prepublishOnly 校验:构建 → 架构检查 → 功能验证
# 全部通过才算发布就绪
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▶ 1/4 构建 universal binary"
bash scripts/build.sh

echo "▶ 2/4 验证架构"
file bin/ocr | grep -q "universal" || { echo "❌ 不是 universal binary"; exit 1; }
lipo -info bin/ocr

echo "▶ 3/4 验证包完整性"
[ -f SKILL.md ] || { echo "❌ SKILL.md 缺失"; exit 1; }
[ -f src/ocr.swift ] || { echo "❌ src/ocr.swift 缺失"; exit 1; }

echo "▶ 4/4 功能验证"
test_img="$(ls test/*.png 2>/dev/null | head -1)"
if [ -z "$test_img" ]; then echo "❌ test/ 目录无测试图片"; exit 1; fi

out="$(./bin/ocr "$test_img")"
[ -n "$out" ] || { echo "❌ OCR 无输出"; exit 1; }
echo "--- 文本输出预览 ---"
echo "$out" | head -5

json_out="$(./bin/ocr --json "$test_img")"
echo "$json_out" | grep -q '"lines"' || { echo "❌ --json 输出异常"; exit 1; }

echo "✅ 校验全部通过,可以发布"
