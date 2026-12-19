#!/usr/bin/env node
/**
 * 立绘素材规格校验（M16-1 S1 基线工具）
 *   node code/tools/check_art.mjs [--dir=code/assets/art/portraits]
 *
 * 校验项：命名 / 尺寸 / 色彩格式 / 体积 / 四角 alpha / 边缘透明 / 构图安全区。
 * 判定级别：
 *   FAIL 硬规格不达标（缺文件、尺寸、格式、体积、四角 alpha）→ 退出码 1
 *   WARN 观感风险（边缘残留、构图超出 docs/M16_PLAN.md §3.2 建议区间）→ 退出码 0
 * 规格来源：docs/M16_PLAN.md §3.1 / §3.2；合计上限来自首屏 15 MB 与 exe 60 MB 阈值。
 */

import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { inflateSync } from "node:zlib";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, "..", "..");
const dirArg = process.argv.find((item) => item.startsWith("--dir="));
const DIR = dirArg ? path.resolve(dirArg.split("=")[1]) : path.join(ROOT, "code", "assets", "art", "portraits");

// 9 套角色的 happy 立绘（GameArt.CAST 的键），文件名必须严格同名覆盖。
const CASTS = [
    "owner", "scattered", "alchemist", "sword", "artificer", "yao",
    "owner_immortal", "owner_demon", "owner_ghost",
];

// §3.1 硬规格
const SPEC = {
    width: 480,
    height: 600,
    bitDepth: 8,
    colorType: 6, // RGBA
    maxBytes: 400 * 1024, // 单张 ≤400 KB
    totalMaxBytes: Math.round(3.6 * 1048576), // 合计 ≤3.6 MB
};

// 包围盒只统计可见像素：AI 素材边缘常有 alpha 极小的噪点，按 alpha>0 会把包围盒撑满。
const VISIBLE_ALPHA = 16;

// §3.2 构图建议区间（只作 WARN：换肤不改构图，重着色也不改变 alpha 包围盒）
// 区间取自 S1 实测基线（上下留白 1.8%，宽度 55.4%~78.8%）并留 ±容差，
// 目的是拦住「构图被改坏」，而不是要求所有角色同一宽度。
// 2026-12-19 更新：改为 AI 重绘 Q 版后袍摆会铺开（owner 实测 96.3%），
// 宽度上限放宽到 98%，下限保持 45% 以拦住「人物被画得太小」。
const SAFE = {
    topMin: 0.01, topMax: 0.03, // 头顶留白占画布高
    bottomMin: 0.01, bottomMax: 0.03, // 脚底留白占画布高
    widthMin: 0.45, widthMax: 0.98, // 人物宽度占画布宽
};

/** 解析 PNG 块并解码 8-bit RGBA 非隔行像素；格式不符时返回 pixels=null。 */
function decodePng(buf) {
    if (buf.length < 8 || buf.readUInt32BE(0) !== 0x89504e47) {
        throw new Error("不是 PNG 文件");
    }
    let header = null;
    const idat = [];
    let offset = 8;
    while (offset + 8 <= buf.length) {
        const length = buf.readUInt32BE(offset);
        const type = buf.toString("latin1", offset + 4, offset + 8);
        const data = buf.subarray(offset + 8, offset + 8 + length);
        if (type === "IHDR") {
            header = {
                width: data.readUInt32BE(0),
                height: data.readUInt32BE(4),
                bitDepth: data[8],
                colorType: data[9],
                interlace: data[12],
            };
        } else if (type === "IDAT") {
            idat.push(data);
        } else if (type === "IEND") {
            break;
        }
        offset += 12 + length;
    }
    if (!header) throw new Error("缺少 IHDR");

    const decodable = header.bitDepth === 8 && header.colorType === 6 && header.interlace === 0;
    if (!decodable) return { header, pixels: null, stride: 0 };

    const bpp = 4;
    const stride = header.width * bpp;
    const raw = inflateSync(Buffer.concat(idat));
    const pixels = Buffer.alloc(stride * header.height);
    for (let y = 0; y < header.height; y += 1) {
        const lineStart = y * (stride + 1);
        const filter = raw[lineStart];
        const row = y * stride;
        for (let x = 0; x < stride; x += 1) {
            const value = raw[lineStart + 1 + x];
            const a = x >= bpp ? pixels[row + x - bpp] : 0;
            const b = y > 0 ? pixels[row - stride + x] : 0;
            const c = x >= bpp && y > 0 ? pixels[row - stride + x - bpp] : 0;
            let out = value;
            if (filter === 1) out = value + a;
            else if (filter === 2) out = value + b;
            else if (filter === 3) out = value + ((a + b) >> 1);
            else if (filter === 4) {
                const p = a + b - c;
                const pa = Math.abs(p - a);
                const pb = Math.abs(p - b);
                const pc = Math.abs(p - c);
                const pred = pa <= pb && pa <= pc ? a : pb <= pc ? b : c;
                out = value + pred;
            }
            pixels[row + x] = out & 0xff;
        }
    }
    return { header, pixels, stride };
}

/** 四角 alpha、边缘残留、非透明包围盒。 */
function analyze(header, pixels, stride) {
    const { width, height } = header;
    const alphaAt = (x, y) => pixels[y * stride + x * 4 + 3];

    const corners = [
        alphaAt(0, 0), alphaAt(width - 1, 0),
        alphaAt(0, height - 1), alphaAt(width - 1, height - 1),
    ];

    let edgeOpaque = 0;
    let edgeTotal = 0;
    for (let x = 0; x < width; x += 1) {
        for (const y of [0, height - 1]) {
            edgeTotal += 1;
            if (alphaAt(x, y) > 0) edgeOpaque += 1;
        }
    }
    for (let y = 1; y < height - 1; y += 1) {
        for (const x of [0, width - 1]) {
            edgeTotal += 1;
            if (alphaAt(x, y) > 0) edgeOpaque += 1;
        }
    }

    let minX = width, maxX = -1, minY = height, maxY = -1;
    for (let y = 0; y < height; y += 1) {
        for (let x = 0; x < width; x += 1) {
            if (alphaAt(x, y) >= VISIBLE_ALPHA) {
                if (x < minX) minX = x;
                if (x > maxX) maxX = x;
                if (y < minY) minY = y;
                if (y > maxY) maxY = y;
            }
        }
    }
    const box = maxX < 0
        ? null
        : {
            widthRatio: (maxX - minX + 1) / width,
            topRatio: minY / height,
            bottomRatio: (height - 1 - maxY) / height,
        };

    return { corners, edgeOpaque, edgeTotal, box };
}

function pct(value) {
    return `${(value * 100).toFixed(1)}%`;
}

if (!existsSync(DIR)) {
    console.error(`missing dir: ${DIR}`);
    process.exit(1);
}

const expected = new Set(CASTS.map((cast) => `${cast}_happy.png`));
const present = readdirSync(DIR).filter((name) => name.toLowerCase().endsWith(".png")).sort();
const rows = [];
const failures = [];
const warnings = [];

for (const cast of CASTS) {
    const name = `${cast}_happy.png`;
    const full = path.join(DIR, name);
    if (!existsSync(full)) {
        failures.push(`${name} 缺失`);
        rows.push({ name, missing: true });
        continue;
    }
    const buf = readFileSync(full);
    const bytes = statSync(full).size;
    const problems = [];
    const notes = [];

    let decoded;
    try {
        decoded = decodePng(buf);
    } catch (error) {
        failures.push(`${name} 无法解析：${error.message}`);
        rows.push({ name, missing: true });
        continue;
    }

    const { header, pixels, stride } = decoded;
    const dim = `${header.width}x${header.height}`;
    const fmt = `RGBA${header.bitDepth}`;
    if (header.width !== SPEC.width || header.height !== SPEC.height) {
        problems.push(`尺寸 ${dim} ≠ ${SPEC.width}x${SPEC.height}`);
    }
    if (header.bitDepth !== SPEC.bitDepth || header.colorType !== SPEC.colorType) {
        problems.push(`格式 ${fmt}(colorType=${header.colorType}) ≠ RGBA8`);
    }
    if (header.interlace !== 0) problems.push("隔行 PNG 不支持");
    if (bytes > SPEC.maxBytes) problems.push(`体积 ${(bytes / 1024).toFixed(0)}KB > 400KB`);

    let cornerText = "n/a";
    let edgeText = "n/a";
    let boxText = "n/a";
    if (pixels) {
        const info = analyze(header, pixels, stride);
        cornerText = info.corners.join("/");
        if (info.corners.some((alpha) => alpha !== 0)) problems.push(`四角 alpha 非 0（${cornerText}）`);
        edgeText = `${info.edgeOpaque}/${info.edgeTotal}`;
        if (info.edgeOpaque > 0) notes.push(`边缘残留 ${info.edgeOpaque}px`);
        if (info.box) {
            boxText = `W${pct(info.box.widthRatio)} T${pct(info.box.topRatio)} B${pct(info.box.bottomRatio)}`;
            const { widthRatio, topRatio, bottomRatio } = info.box;
            if (widthRatio < SAFE.widthMin || widthRatio > SAFE.widthMax) {
                notes.push(`人物宽度 ${pct(widthRatio)} 超出 ${pct(SAFE.widthMin)}~${pct(SAFE.widthMax)}`);
            }
            if (topRatio < SAFE.topMin || topRatio > SAFE.topMax) {
                notes.push(`头顶留白 ${pct(topRatio)} 超出 ${pct(SAFE.topMin)}~${pct(SAFE.topMax)}`);
            }
            if (bottomRatio < SAFE.bottomMin || bottomRatio > SAFE.bottomMax) {
                notes.push(`脚底留白 ${pct(bottomRatio)} 超出 ${pct(SAFE.bottomMin)}~${pct(SAFE.bottomMax)}`);
            }
        } else {
            problems.push("全透明，无可见内容");
        }
    }

    for (const problem of problems) failures.push(`${name}：${problem}`);
    for (const note of notes) warnings.push(`${name}：${note}`);
    rows.push({ name, dim, fmt, bytes, cornerText, edgeText, boxText, problems, notes });
}

for (const name of present) {
    if (!expected.has(name)) warnings.push(`${name}：不在 9 套 happy 清单内（新增表情或多余文件）`);
}

console.log(`dir: ${DIR}`);
console.log("");
console.log(
    "file".padEnd(26)
    + "dim".padEnd(10)
    + "fmt".padEnd(9)
    + "size".padEnd(10)
    + "cornerα".padEnd(11)
    + "edgeα".padEnd(12)
    + "bbox",
);
console.log("-".repeat(104));
let totalBytes = 0;
for (const row of rows) {
    if (row.missing) {
        console.log(`${row.name.padEnd(26)}MISSING`);
        continue;
    }
    totalBytes += row.bytes;
    const verdict = row.problems.length > 0 ? "FAIL" : row.notes.length > 0 ? "WARN" : "ok";
    console.log(
        row.name.padEnd(26)
        + row.dim.padEnd(10)
        + row.fmt.padEnd(9)
        + `${(row.bytes / 1024).toFixed(0)}KB`.padEnd(10)
        + row.cornerText.padEnd(11)
        + row.edgeText.padEnd(12)
        + `${row.boxText}  ${verdict}`,
    );
}

console.log("");
console.log(`files: ${rows.filter((row) => !row.missing).length}/${CASTS.length}`);
console.log(`total: ${(totalBytes / 1048576).toFixed(2)}MB (上限 ${(SPEC.totalMaxBytes / 1048576).toFixed(1)}MB)`);
if (totalBytes > SPEC.totalMaxBytes) {
    failures.push(`合计体积 ${(totalBytes / 1048576).toFixed(2)}MB 超过 ${(SPEC.totalMaxBytes / 1048576).toFixed(1)}MB`);
}

if (warnings.length > 0) {
    console.log("");
    console.log(`WARN (${warnings.length})`);
    for (const item of warnings) console.log(`  - ${item}`);
}
if (failures.length > 0) {
    console.log("");
    console.log(`FAIL (${failures.length})`);
    for (const item of failures) console.log(`  - ${item}`);
    process.exit(1);
}
console.log("");
console.log("ART SPEC OK");
