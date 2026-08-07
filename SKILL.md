---
name: ocr
description: macOS 本地 OCR(Apple Vision 框架,零依赖,图片不出本机)。当用户想识别图片/截图/照片里的文字、读取弹窗或错误提示内容、提取图片中的文本、识别验证码、查询文字在图中的位置、说"OCR 一下"、"帮我读这个截图/图片/弹窗" 时使用。引擎为全局命令 ocr(由 npm 包 mac-local-ocr 安装)。
---

# OCR Skill

macOS 本地 OCR,基于 Apple Vision,零依赖。图片在本机处理,不发送到任何外部服务。

## 引擎位置

```bash
# 优先用 PATH 中的 ocr 命令(npm install -g mac-local-ocr 安装)
OCR="$(command -v ocr || echo "$HOME/.local/bin/ocr")"
# 若上面都找不到,提示用户: npm install -g mac-local-ocr
```

## 用法

```bash
# 1. 识别单个图片文件(最常见)
$OCR "图片路径.png"

# 2. 识别并获取每行文字的位置(坐标 + 置信度)
$OCR --json "图片路径.png"

# 3. 用户截图在剪贴板时,无参数直接读剪贴板
$OCR

# 4. 批量/目录
$OCR 目录/            # 识别目录内全部图片
$OCR *.png            # 通配符

# 5. 其他语言 / 快速模式
$OCR --lang ja "图片.png"        # 日语;多语言逗号分隔,如 --lang zh-Hans,en,ja
$OCR --fast "验证码.png"          # 快速模式,适合小图/验证码
```

## JSON 输出字段(带坐标时用)

```json
{
  "file": "clipboard 或文件路径",
  "width": 1280, "height": 720,
  "lines": [
    {
      "text": "识别出的文本",
      "confidence": 0.98,
      "bbox": {"x": 0.1, "y": 0.5, "w": 0.6, "h": 0.08}
    }
  ]
}
```

**坐标换算(重要,容易搞错)**:`bbox` 是**归一化坐标(0~1),原点在图片左下角,y 轴向上**。
- 像素坐标: `px = x * width`, `py = y * height`(从下往上数)
- 若需要"从图片顶部往下"的坐标(如用于在图上标注): `top_y = (1 - y - h) * height`
- 用 bbox 判断视觉顺序时,注意 y 越大越靠上

## 常见坑

1. **剪贴板无图片** → 报错"剪贴板中没有图片"。若用户说"截图在剪贴板"但识别失败,让用户重新截图或提供文件路径
2. **路径带空格** → 必须加引号:`$OCR "Screenshot 2026-08-07.png"`
3. **文件不存在 / 非图片** → 明确报错,exit 1,不要猜测
4. **验证码/小图识别不清** → 加 `--fast` 或 `--lang` 指定单语言,提升准确率
5. **用户贴在对话里的图片**:Claude Code 会给出图片附件路径,直接用该路径调用 `$OCR`
