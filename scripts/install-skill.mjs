#!/usr/bin/env node
// npm postinstall:把 Claude Code 技能安装到 ~/.claude/skills/ocr/
import { mkdirSync, copyFileSync, existsSync } from "node:fs";
import { homedir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const pkgRoot = join(dirname(fileURLToPath(import.meta.url)), "..");
const claudeDir = join(homedir(), ".claude");
const skillsDir = join(claudeDir, "skills", "ocr");
const dest = join(skillsDir, "SKILL.md");

if (!existsSync(claudeDir)) {
  console.log("⚠️  未检测到 ~/.claude(本机没装 Claude Code),跳过技能安装。");
  console.log("    CLI 已可用:`ocr 图片.png` / `ocr`(剪贴板)");
  process.exit(0);
}
mkdirSync(skillsDir, { recursive: true });
copyFileSync(join(pkgRoot, "SKILL.md"), dest);
console.log("✅ Claude Code 技能已安装 → " + dest);
console.log("   重启 Claude Code 后生效。CLI 用法:`ocr 图片.png` / `ocr`(剪贴板)");
