/**
 * 收集项目中出现的全部字符，用于给 Godot Web 构建做 CJK 字体子集化。
 *   node code/tools/font_charset.mjs > build/font_charset.txt
 */
import { readFileSync, readdirSync, statSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, "..", "..");
const SCAN = [
  path.join(ROOT, "code", "data"),
  path.join(ROOT, "code", "scripts"),
  path.join(ROOT, "code", "web"),
];

const EXT = new Set([".json", ".gd", ".mjs", ".html", ".css"]);
const chars = new Set();

function walk(dir) {
  for (const name of readdirSync(dir)) {
    const full = path.join(dir, name);
    const st = statSync(full);
    if (st.isDirectory()) {
      walk(full);
      continue;
    }
    if (!EXT.has(path.extname(name))) continue;
    const text = readFileSync(full, "utf8");
    for (const ch of text) {
      const code = ch.codePointAt(0);
      if (code >= 0x20 && code !== 0x7f) chars.add(code);
    }
  }
}

for (const dir of SCAN) walk(dir);
// 常用 ASCII 与标点兜底，避免子集漏字
for (let code = 0x20; code <= 0x7e; code += 1) chars.add(code);
for (const ch of "，。！？、：；“”‘’（）《》【】…—·～￥％＋－×÷") chars.add(ch.codePointAt(0));

const sorted = [...chars].sort((a, b) => a - b);
process.stdout.write(sorted.map((code) => String.fromCodePoint(code)).join(""));
