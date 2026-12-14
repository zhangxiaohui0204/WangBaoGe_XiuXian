#!/usr/bin/env node
/**
 * 为 Godot Web 导出产物生成 brotli 预压缩副本（*.br）。
 *   node code/tools/compress_web.mjs [dir] [--quality=9]   # 默认 build/web、q9
 *
 * Godot 4.4 不再在导出阶段压缩，压缩交给服务器：宿主命中 <name>.br 时
 * 返回 Content-Encoding: br，浏览器透明解压。
 * 只压缩有明显收益的文件（<5% 收益时删除 .br，避免无谓传输）。
 * 质量 9 约 8 秒；质量 11 可再省 0.9MB 但要 2 分钟以上，默认不用。
 */

import { brotliCompressSync, constants } from "node:zlib";
import { existsSync, readdirSync, readFileSync, statSync, unlinkSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, "..", "..");
const dir = process.argv[2] ? path.resolve(process.argv[2]) : path.join(ROOT, "build", "web");
const qualityArg = process.argv.find((item) => item.startsWith("--quality="));
const QUALITY = qualityArg ? Math.min(11, Math.max(1, Number(qualityArg.split("=")[1]) || 9)) : 9;
const TARGETS = new Set([".wasm", ".pck", ".js", ".html", ".json"]);
const MIN_GAIN = 0.05;

if (!existsSync(dir)) {
  console.error(`missing dir: ${dir} (run build_godot_web.ps1 first)`);
  process.exit(1);
}

let saved = 0;
let kept = 0;
for (const name of readdirSync(dir).sort()) {
  const ext = path.extname(name).toLowerCase();
  if (!TARGETS.has(ext)) continue;
  const full = path.join(dir, name);
  if (!statSync(full).isFile()) continue;
  const buf = readFileSync(full);
  const out = brotliCompressSync(buf, {
    params: {
      [constants.BROTLI_PARAM_QUALITY]: QUALITY,
      [constants.BROTLI_PARAM_SIZE_HINT]: buf.length,
      [constants.BROTLI_PARAM_LGWIN]: 24,
    },
  });
  const gain = 1 - out.length / buf.length;
  if (gain < MIN_GAIN) {
    if (existsSync(full + ".br")) unlinkSync(full + ".br");
    console.log(`  ${name.padEnd(30)} skip (gain ${(gain * 100).toFixed(1)}%)`);
    continue;
  }
  writeFileSync(full + ".br", out);
  saved += buf.length - out.length;
  kept += 1;
  console.log(`  ${name.padEnd(30)} ${(buf.length / 1048576).toFixed(1)}MB -> ${(out.length / 1048576).toFixed(1)}MB (${(gain * 100).toFixed(0)}%)`);
}
console.log(`brotli done: ${kept} files, saved ${(saved / 1048576).toFixed(1)}MB`);
