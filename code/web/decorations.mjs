/**
 * 装修：一次性购买、永久生效的店铺陈设。
 * 只影响客群预算 / 客流 / 等待 / 声望，不改价格公式。
 */

export function defaultDecorations() {
  return { owned: [], style: "classic" };
}

export const STYLES = [
  { id: "classic", name: "古木", desc: "原木与青砖，最稳妥的铺面。" },
  { id: "crimson", name: "朱漆", desc: "朱漆梁柱，气派但不便宜。" },
  { id: "jade", name: "青玉", desc: "青玉点缀，清淡雅致。" },
];

const STYLE_IDS = STYLES.map((item) => item.id);

function num(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

export function sanitizeDecorations(raw) {
  const deco = defaultDecorations();
  if (!raw || typeof raw !== "object") return deco;
  const seen = new Set();
  for (const id of Array.isArray(raw.owned) ? raw.owned : []) {
    const key = String(typeof id === "string" ? id : id?.id ?? "").trim();
    if (!key || seen.has(key)) continue;
    seen.add(key);
    deco.owned.push(key);
  }
  const style = String(raw.style ?? "classic");
  deco.style = STYLE_IDS.includes(style) ? style : "classic";
  return deco;
}

export function ensureDecorations(state) {
  if (!state.decorations || typeof state.decorations !== "object") {
    state.decorations = defaultDecorations();
  }
  state.decorations.owned = Array.isArray(state.decorations.owned) ? state.decorations.owned : [];
  if (!STYLE_IDS.includes(String(state.decorations.style ?? ""))) state.decorations.style = "classic";
  return state.decorations;
}

export function decorationList(data) {
  return (Array.isArray(data) ? data : []).filter((item) => item && typeof item === "object");
}

export function decorationStatus(state, data) {
  const deco = ensureDecorations(state);
  return decorationList(data).map((item) => ({
    id: String(item.id ?? ""),
    name: String(item.name ?? ""),
    desc: String(item.desc ?? ""),
    category: String(item.category ?? "陈设"),
    cost: Math.max(0, Math.floor(num(item.cost))),
    requiredLevel: Math.max(1, Math.floor(num(item.required_level ?? 1))),
    effects: item.effects ?? {},
    owned: deco.owned.includes(String(item.id ?? "")),
  }));
}

function sumEffect(state, data, key) {
  const deco = ensureDecorations(state);
  let total = 0;
  for (const item of decorationList(data)) {
    if (!deco.owned.includes(String(item.id ?? ""))) continue;
    total += num(item.effects?.[key]);
  }
  return total;
}

export function decorationBudgetBonus(state, data) {
  return Math.min(0.2, sumEffect(state, data, "budget_bonus"));
}

export function decorationCustomerBonus(state, data) {
  return Math.min(2, Math.floor(sumEffect(state, data, "customer_bonus")));
}

export function decorationWaitBonus(state, data) {
  return Math.min(3, Math.floor(sumEffect(state, data, "wait_bonus")));
}

export function decorationReputationBonus(state, data) {
  return Math.min(20, Math.floor(sumEffect(state, data, "reputation")));
}

export function decorationSummary(state, data) {
  const status = decorationStatus(state, data);
  return {
    list: status,
    ownedCount: status.filter((item) => item.owned).length,
    budgetBonus: decorationBudgetBonus(state, data),
    customerBonus: decorationCustomerBonus(state, data),
    waitBonus: decorationWaitBonus(state, data),
    reputationBonus: decorationReputationBonus(state, data),
    style: ensureDecorations(state).style,
  };
}

export function buyDecoration(state, decorationId, data) {
  const deco = ensureDecorations(state);
  const target = decorationList(data).find((item) => String(item.id ?? "") === String(decorationId ?? ""));
  if (!target) return { ok: false, reason: "没有这套装修" };
  if (deco.owned.includes(String(target.id))) return { ok: false, reason: "已经买过了" };
  const level = Number(state.shopLevel ?? 1);
  if (level < Number(target.required_level ?? 1)) {
    return { ok: false, reason: `需铺子 Lv.${Number(target.required_level ?? 1)}` };
  }
  const cost = Math.max(0, Math.floor(num(target.cost)));
  if (Number(state.money ?? 0) < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };

  state.money = Number(state.money) - cost;
  deco.owned.push(String(target.id));
  return { ok: true, decoration: target, cost };
}

export function setDecorationStyle(state, styleId) {
  const deco = ensureDecorations(state);
  const id = String(styleId ?? "");
  if (!STYLE_IDS.includes(id)) return { ok: false, reason: "没有这种风格" };
  deco.style = id;
  return { ok: true, style: id };
}