/**
 * 每日任务：每天 3 条，按 day + seed 确定性生成，完成后手动领取。
 * 只读今日统计，领取时发灵石；日结重置。
 */

import { createRng } from "./game.mjs";

export function emptyDaily() {
  return { day: 0, tasks: [] };
}

function num(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

export function sanitizeDaily(raw) {
  const daily = emptyDaily();
  if (!raw || typeof raw !== "object") return daily;
  daily.day = Math.max(0, Math.floor(num(raw.day)));
  const seen = new Set();
  for (const item of Array.isArray(raw.tasks) ? raw.tasks : []) {
    const id = String(item?.id ?? "").trim();
    if (!id || seen.has(id)) continue;
    seen.add(id);
    daily.tasks.push({ id, claimed: item?.claimed === true });
  }
  return daily;
}

export function dailyTaskList(data) {
  return (Array.isArray(data) ? data : []).filter((item) => item && typeof item === "object");
}

export function generateDaily(state, data) {
  const level = Math.max(1, Math.floor(num(state.shopLevel)));
  const pool = dailyTaskList(data)
    .filter((item) => Number(item.min_shop_level ?? 1) <= level)
    .map((item) => String(item.id ?? ""))
    .filter(Boolean);
  const rng = createRng(`daily|${Math.max(1, Math.floor(num(state.day)))}|${num(state.seed)}`);
  const tasks = [];
  while (tasks.length < 3 && pool.length > 0) {
    const index = Math.floor(rng() * pool.length);
    tasks.push({ id: pool[index], claimed: false });
    pool.splice(index, 1);
  }
  return { day: Math.max(1, Math.floor(num(state.day))), tasks };
}

export function ensureDaily(state, data) {
  const daily = state.daily && typeof state.daily === "object" ? state.daily : emptyDaily();
  state.daily = daily;
  if (daily.day !== Math.max(1, Math.floor(num(state.day))) || !Array.isArray(daily.tasks) || daily.tasks.length === 0) {
    state.daily = generateDaily(state, data);
  }
  return state.daily;
}

function todayValue(state, type) {
  const today = state.today ?? {};
  switch (String(type ?? "")) {
    case "deals_today":
      return Math.max(0, Math.floor(num(today.deals)));
    case "revenue_today":
      return Math.max(0, Math.floor(num(today.revenue)));
    case "profit_today":
      return Math.max(0, Math.floor(num(today.revenue) - num(today.cost)));
    case "crafted_today":
      return Math.max(0, Math.floor(num(today.crafted)));
    case "events_today":
      return Math.max(0, Math.floor(num(today.eventsHandled)));
    case "auto_served_today":
      return Math.max(0, Math.floor(num(today.autoServed)));
    default:
      return 0;
  }
}

export function dailyTaskProgress(state, task, data) {
  const def = dailyTaskList(data).find((item) => String(item.id ?? "") === String(task?.id ?? "")) ?? null;
  const target = Math.max(1, Math.floor(num(def?.value)));
  const current = def ? todayValue(state, def.type) : 0;
  return {
    id: String(task?.id ?? ""),
    name: String(def?.name ?? task?.id ?? ""),
    desc: String(def?.desc ?? ""),
    type: String(def?.type ?? ""),
    current,
    target,
    reward: Math.max(0, Math.floor(num(def?.reward))),
    percent: Math.min(100, Math.round((current * 100) / target)),
    done: Boolean(task?.claimed) || current >= target,
    claimed: task?.claimed === true,
  };
}

export function dailyStatus(state, data) {
  const daily = ensureDaily(state, data);
  return {
    day: daily.day,
    tasks: daily.tasks.map((task) => dailyTaskProgress(state, task, data)),
    claimedCount: daily.tasks.filter((task) => task.claimed).length,
  };
}

export function claimDailyTask(state, taskId, data) {
  const daily = ensureDaily(state, data);
  const task = daily.tasks.find((item) => String(item.id) === String(taskId));
  if (!task) return { ok: false, reason: "今日没有这条任务" };
  if (task.claimed) return { ok: false, reason: "这条任务已经领取过了" };
  const progress = dailyTaskProgress(state, task, data);
  if (progress.current < progress.target) return { ok: false, reason: "任务尚未完成" };
  state.money = Math.max(0, Number(state.money ?? 0) + progress.reward);
  task.claimed = true;
  return { ok: true, task: progress, reward: progress.reward };
}