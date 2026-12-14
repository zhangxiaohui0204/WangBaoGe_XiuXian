#!/usr/bin/env node
/**
 * 万宝阁 · 开发态静态服务器（托管 Godot Web 导出）
 *
 * 用法（先跑 code/tools/build_godot_web.ps1 生成 build/web）：
 *   node code/tools/serve.mjs                # 127.0.0.1:8080
 *   node code/tools/serve.mjs --port=8090
 *
 * 路由：
 *   /**  -> build/web/**（Godot Web 导出目录）
 */

import http from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const CODE_ROOT = path.resolve(HERE, "..");
const ROOT = path.resolve(CODE_ROOT, "..", "build", "web");

const MIME = new Map([
  [".html", "text/html; charset=utf-8"],
  [".css", "text/css; charset=utf-8"],
  [".mjs", "text/javascript; charset=utf-8"],
  [".js", "text/javascript; charset=utf-8"],
  [".json", "application/json; charset=utf-8"],
  [".wasm", "application/wasm"],
  [".pck", "application/octet-stream"],
  [".svg", "image/svg+xml"],
  [".png", "image/png"],
  [".jpg", "image/jpeg"],
  [".ico", "image/x-icon"],
  [".txt", "text/plain; charset=utf-8"],
]);

const DEFAULT_PORT = 8080;

function resolvePort() {
  const arg = process.argv.find((item) => item.startsWith("--port="));
  if (arg) {
    const value = Number(arg.split("=")[1]);
    if (Number.isInteger(value) && value > 0 && value < 65536) return value;
  }
  const fromEnv = Number(process.env.PORT);
  if (Number.isInteger(fromEnv) && fromEnv > 0 && fromEnv < 65536) return fromEnv;
  return DEFAULT_PORT;
}

/** 把 URL 相对路径解析到 root 内，越界返回 null（防路径穿越） */
function safeResolve(root, relativePath) {
  const cleaned = path.normalize(relativePath).replace(/^([/\\])+/, "");
  const full = path.resolve(root, cleaned);
  const rel = path.relative(root, full);
  if (rel === "" || rel.startsWith("..") || path.isAbsolute(rel)) return null;
  return full;
}

const CROSS_ORIGIN_ISOLATION = {
  "Cross-Origin-Opener-Policy": "same-origin",
  "Cross-Origin-Embedder-Policy": "require-corp",
  "Cross-Origin-Resource-Policy": "cross-origin",
};

function send(res, status, body, contentType = "text/plain; charset=utf-8") {
  res.writeHead(status, { "Content-Type": contentType, "Cache-Control": "no-store", ...CROSS_ORIGIN_ISOLATION });
  res.end(body);
}

/** 优先返回 <file>.br：命中时保留原始 MIME 并加 Content-Encoding */
async function readAsset(file, acceptBrotli) {
  if (acceptBrotli) {
    try {
      const compressed = await readFile(file + ".br");
      return { buffer: compressed, encoding: "br" };
    } catch {
      // 没有预压缩副本，回落到原文件
    }
  }
  return { buffer: await readFile(file), encoding: null };
}

const server = http.createServer(async (req, res) => {
  if (req.method !== "GET" && req.method !== "HEAD") {
    send(res, 405, "405 Method Not Allowed");
    return;
  }

  let pathname = "/";
  try {
    pathname = decodeURIComponent(new URL(req.url ?? "/", "http://localhost").pathname);
  } catch {
    send(res, 400, "400 Bad Request");
    return;
  }

  if (pathname === "/") pathname = "/index.html";
  if (pathname === "/favicon.ico") {
    res.writeHead(204, { "Cache-Control": "no-store", ...CROSS_ORIGIN_ISOLATION });
    res.end();
    return;
  }

  const file = safeResolve(ROOT, pathname.slice(1));
  if (!file) {
    send(res, 403, "403 Forbidden");
    return;
  }

  try {
    const acceptBrotli = String(req.headers["accept-encoding"] ?? "").includes("br");
    const { buffer, encoding } = await readAsset(file, acceptBrotli);
    const type = MIME.get(path.extname(file).toLowerCase()) ?? "application/octet-stream";
    const headers = { "Content-Type": type, "Cache-Control": "no-store", Vary: "Accept-Encoding", ...CROSS_ORIGIN_ISOLATION };
    if (encoding) headers["Content-Encoding"] = encoding;
    res.writeHead(200, headers);
    if (req.method === "HEAD") {
      res.end();
      return;
    }
    res.end(buffer);
  } catch {
    send(res, 404, "404 Not Found");
  }
});

const port = resolvePort();

server.on("error", (err) => {
  if (err.code === "EADDRINUSE") {
    console.error(`端口 ${port} 已被占用，换一个： node code/tools/serve.mjs --port=8090`);
  } else {
    console.error(`服务器启动失败： ${err.message}`);
  }
  process.exit(1);
});

server.listen(port, "127.0.0.1", () => {
  console.log("万宝阁 · Godot Web 构建已启动");
  console.log(`  打开： http://127.0.0.1:${port}`);
  console.log(`  导出目录： ${ROOT}`);
  console.log("  提示：改完代码先跑 code/tools/build_godot_web.ps1");
  console.log("  Ctrl+C 停止");
});
