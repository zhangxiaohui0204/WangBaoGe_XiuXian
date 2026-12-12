#!/usr/bin/env node
/**
 * 万宝阁 Web 验证版 · 零依赖静态服务器
 *
 * 用法：
 *   node code/tools/serve.mjs                # 127.0.0.1:8080
 *   node code/tools/serve.mjs --port=8090    # 指定端口
 *   PORT=8090 node code/tools/serve.mjs      # 环境变量
 *
 * 路由：
 *   /            -> code/web/index.html
 *   /data/*      -> code/data/*   （与 Godot 工程共用同一份 JSON，不复制）
 *   /assets/*    -> code/assets/* （与 Godot 工程共用同一份 PNG 素材）
 *   其余         -> code/web/*
 */

import http from "node:http";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const CODE_ROOT = path.resolve(HERE, "..");
const WEB_ROOT = path.join(CODE_ROOT, "web");
const DATA_ROOT = path.join(CODE_ROOT, "data");
const ASSET_ROOT = path.join(CODE_ROOT, "assets");

const MIME = new Map([
  [".html", "text/html; charset=utf-8"],
  [".css", "text/css; charset=utf-8"],
  [".mjs", "text/javascript; charset=utf-8"],
  [".js", "text/javascript; charset=utf-8"],
  [".json", "application/json; charset=utf-8"],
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

function send(res, status, body, contentType = "text/plain; charset=utf-8") {
  res.writeHead(status, { "Content-Type": contentType, "Cache-Control": "no-store" });
  res.end(body);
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
    res.writeHead(204, { "Cache-Control": "no-store" });
    res.end();
    return;
  }

  const isData = pathname.startsWith("/data/");
  const isAsset = pathname.startsWith("/assets/");
  const root = isData ? DATA_ROOT : isAsset ? ASSET_ROOT : WEB_ROOT;
  const relative = isData
    ? pathname.slice("/data/".length)
    : isAsset
      ? pathname.slice("/assets/".length)
      : pathname.slice(1);

  if (!relative) {
    send(res, 400, "400 Bad Request");
    return;
  }

  const file = safeResolve(root, relative);
  if (!file) {
    send(res, 403, "403 Forbidden");
    return;
  }

  try {
    const buffer = await readFile(file);
    const type = MIME.get(path.extname(file).toLowerCase()) ?? "application/octet-stream";
    res.writeHead(200, { "Content-Type": type, "Cache-Control": "no-store" });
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
  console.log("万宝阁 Web 验证版已启动");
  console.log(`  打开： http://127.0.0.1:${port}`);
  console.log(`  页面根目录： ${WEB_ROOT}`);
  console.log(`  数据目录：   ${DATA_ROOT}`);
  console.log(`  素材目录：   ${ASSET_ROOT}`);
  console.log("  Ctrl+C 停止");
});