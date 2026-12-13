/**
 * 成就：跨系统长期目标。数据源 data/achievements.json，只读游戏状态。
 *
 * 解锁后写入 state.achievements.unlocked，不改经济；进度由当前存档实时计算。
 */

import { objectiveValue } from "./story.mjs";

export function defaultAchievements() {
  return { unlocked: [], milestones: [] };
}

function asArray(value) {
  return Array.isArray(value) ? value : [];
}

function num(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

function uniqueUnlocked(values) {
  const result = [];
  const seen = new Set();
  for (const item of asArray(values)) {
    const id = String(typeof item === "string" ? item : item?.id ?? "").trim();
    if (!id || seen.has(id)) continue;
    seen.add(id);
    result.push({ id, day: Math.max(0, Math.floor(num(item?.day ?? 0))) });
  }
  return result;
}

function uniqueMilestones(values) {
  const result = [];
  for (const value of asArray(values)) {
    const count = Math.max(0, Math.floor(num(value)));
    if (count > 0 && !result.includes(count)) result.push(count);
  }
  return result.sort((a, b) => a - b);
}

export function ensureAchievements(state) {
  if (!state.achievements || typeof state.achievements !== "object") state.achievements = defaultAchievements();
  state.achievements.unlocked = uniqueUnlocked(state.achievements.unlocked);
  state.achievements.milestones = uniqueMilestones(state.achievements.milestones);
  return state.achievements;
}

export function sanitizeAchievements(raw) {
  const box = defaultAchievements();
  if (!raw || typeof raw !== "object") return box;
  box.unlocked = uniqueUnlocked(raw.unlocked);
  box.milestones = uniqueMilestones(raw.milestones);
  return box;
}

export function achievementList(data) {
  return Array.isArray(data) ? data.filter((item) => item && typeof item === "object") : [];
}

function employeeMax(state, key) {
  let best = 0;
  for (const employee of asArray(state.employees)) best = Math.max(best, num(employee?.[key]));
  return best;
}

function roleCount(state, role) {
  return asArray(state.employees).filter((employee) => employee?.role === role).length;
}

function uniqueRoleCount(state) {
  return new Set(asArray(state.employees).map((employee) => String(employee?.role ?? ""))).size;
}

function uniqueTraitCount(state) {
  const ids = new Set();
  for (const employee of asArray(state.employees)) {
    for (const trait of asArray(employee?.traits)) {
      const id = String(typeof trait === "string" ? trait : trait?.id ?? "");
      if (id) ids.add(id);
    }
  }
  return ids.size;
}

function stockTotal(state) {
  return Object.values(state.inventory ?? {}).reduce(
    (sum, value) => sum + Math.max(0, Math.floor(num(value))),
    0,
  );
}

export function achievementValue(state, achievement) {
  const type = String(achievement?.type ?? "");
  switch (type) {
    case "crafted":
      return Math.max(0, Math.floor(num(state.totals?.crafted)));
    case "consignment":
      return Math.max(0, Math.floor(num(state.totals?.consignment)));
    case "auction_spend":
      return Math.max(0, Math.floor(num(state.totals?.auctionSpend)));
    case "employee_max_level":
      return Math.floor(employeeMax(state, "level"));
    case "employee_max_craft":
      return Math.floor(employeeMax(state, "craft"));
    case "employee_max_sales":
      return Math.floor(employeeMax(state, "sales"));
    case "guards":
      return roleCount(state, "guard");
    case "alchemists":
      return roleCount(state, "alchemist");
    case "forges":
      return roleCount(state, "forge");
    case "story_completed":
      return asArray(state.story?.completed).length;
    case "story_flags":
      return asArray(state.story?.flags).length;
    case "ending_seen":
      return asArray(state.legacy?.endings).length;
    case "regions_visited":
      return asArray(state.region?.unlocked).length;
    case "event_handled":
      return asArray(state.events?.history).length;
    case "broke":
      return num(state.money) <= 100 ? 1 : 0;
    case "all_roles":
      return uniqueRoleCount(state);
    case "unique_traits":
      return uniqueTraitCount(state);
    case "stock_total":
      return stockTotal(state);
    default:
      return Math.max(0, Math.floor(objectiveValue(state, achievement, [])));
  }
}

export function achievementProgress(state, achievement, data) {
  const box = ensureAchievements(state);
  const id = String(achievement?.id ?? "");
  const target = Math.max(1, Math.floor(num(achievement?.value)));
  const current = Math.max(0, Math.floor(achievementValue(state, achievement)));
  const record = box.unlocked.find((item) => item.id === id) ?? null;
  return {
    id,
    name: String(achievement?.name ?? ""),
    desc: String(achievement?.desc ?? ""),
    category: String(achievement?.category ?? "其他"),
    hidden: achievement?.hidden === true,
    current,
    target,
    percent: Math.min(100, Math.round((current * 100) / target)),
    done: Boolean(record) || current >= target,
    unlocked: Boolean(record),
    day: record ? Number(record.day ?? 0) : 0,
  };
}

export function achievementStatus(state, data) {
  const list = achievementList(data).map((item) => achievementProgress(state, item));
  return {
    list,
    unlockedCount: list.filter((item) => item.unlocked).length,
    total: list.length,
    categories: [...new Set(list.map((item) => item.category))],
  };
}

export function syncAchievements(state, data) {
  const box = ensureAchievements(state);
  const newly = [];
  for (const achievement of achievementList(data)) {
    const id = String(achievement.id ?? "");
    if (!id || box.unlocked.some((item) => item.id === id)) continue;
    const target = Math.max(1, Math.floor(num(achievement.value)));
    if (achievementValue(state, achievement) < target) continue;
    box.unlocked.push({ id, day: Math.max(1, Math.floor(num(state.day))) });
    newly.push({
      id,
      name: String(achievement.name ?? ""),
      category: String(achievement.category ?? ""),
    });
  }
  return newly;
}

export function achievementMilestones(data) {
  return asArray(data)
    .filter((item) => item && Number.isFinite(Number(item.count)))
    .map((item) => ({
      count: Math.max(1, Math.floor(num(item.count))),
      money: Math.max(0, Math.floor(num(item.money))),
    }))
    .sort((a, b) => a.count - b.count);
}

export function achievementMilestoneStatus(state, data) {
  const box = ensureAchievements(state);
  return achievementMilestones(data).map((item) => ({
    ...item,
    reached: box.unlocked.length >= item.count,
    claimed: box.milestones.includes(item.count),
  }));
}

/** 达到阶段解锁数时一次性发奖；旧档会补领已经跨过的阶段。 */
export function grantAchievementMilestones(state, data) {
  const box = ensureAchievements(state);
  const granted = [];
  for (const item of achievementMilestones(data)) {
    if (box.unlocked.length < item.count || box.milestones.includes(item.count)) continue;
    box.milestones.push(item.count);
    state.money = Math.max(0, Number(state.money ?? 0) + item.money);
    granted.push({ ...item });
  }
  return granted;
}