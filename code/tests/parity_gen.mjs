/**
 * 生成双端一致性夹具（由 Web 模拟产出，Godot 侧断言）。
 *
 *   node code/tests/parity_gen.mjs
 *
 * 产物写入 code/tests/fixtures/parity_*.json。
 * 只允许本脚本生成夹具，禁止手改；Web 逻辑（game.mjs）是数值 oracle。
 */

import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const SIM = path.join(HERE, "sim_full.mjs");
const OUT_DIR = path.join(HERE, "fixtures");
const SEED_RE = /FACTION_SUMMARY (\{.*\})/;

const CASES = [
  { days: 100, seed: 777, faction: "" },
  { days: 100, seed: 4242, faction: "" },
  { days: 160, seed: 777, faction: "" },
  { days: 100, seed: 777, faction: "faction_immortal" },
];

function run(entry) {
  const stdout = execFileSync(process.execPath, [SIM], {
    env: { ...process.env, DAYS: String(entry.days), SEED: String(entry.seed), FACTION: entry.faction },
    encoding: "utf8",
    maxBuffer: 32 * 1024 * 1024,
  });
  const summary = JSON.parse(stdout.match(SEED_RE)[1]);
  const storyTimeline = JSON.parse(stdout.match(/STORY_TIMELINE (\[.*\])/)[1]);
  const marketMarks = JSON.parse(stdout.match(/MARKET_MARKS (\{[^}]*\})/)[1]);
  const curveMarks = JSON.parse(stdout.match(/CURVE_MARKS (\{[^}]*\})/)[1]);
  return {
    meta: {
      seed: entry.seed,
      days: entry.days,
      faction: entry.faction || "none",
      generatedBy: "parity_gen.mjs",
    },
    summary,
    storyTimeline,
    marketMarks,
    curveMarks,
  };
}

function nameOf(entry) {
  const suffix = entry.faction ? `_${entry.faction}` : "";
  return `parity_${entry.days}_seed${entry.seed}${suffix}.json`;
}

mkdirSync(OUT_DIR, { recursive: true });
for (const entry of CASES) {
  const file = path.join(OUT_DIR, nameOf(entry));
  const payload = run(entry);
  writeFileSync(file, JSON.stringify(payload, null, 2) + "\n", "utf8");
  console.log(`wrote ${path.relative(process.cwd(), file)}  money=${payload.summary.money} story=${payload.summary.storyStep}`);
}
