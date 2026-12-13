/**
 * 万通商会 · 坊市份额。
 *
 * 每日收店时按当日营业额记账，份额 = 近 7 日玩家营业额 / (玩家 + 万通)。
 * 万通营业额由 data/rivals.json 的日基准、日增长与地区系数决定，
 * 完全确定、无随机；玩家只能靠做大流水提高份额。
 *
 * 只记录与展示，不扣钱、不锁玩法。
 */

export function emptyMarket() {
  return { history: [], player7: 0, rival7: 0, share: 0, best: 0 };
}

function num(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

export function ensureMarket(state) {
  if (!state.market || typeof state.market !== "object") state.market = emptyMarket();
  const market = state.market;
  market.history = Array.isArray(market.history) ? market.history : [];
  if (market.history.length > 60) market.history = market.history.slice(-60);
  market.player7 = Math.max(0, Math.floor(num(market.player7)));
  market.rival7 = Math.max(0, Math.floor(num(market.rival7)));
  market.share = Math.max(0, Math.min(100, Math.floor(num(market.share))));
  market.best = Math.max(0, Math.min(100, Math.floor(num(market.best))));
  return market;
}

export function sanitizeMarket(raw) {
  const market = emptyMarket();
  if (!raw || typeof raw !== "object") return market;

  for (const entry of Array.isArray(raw.history) ? raw.history : []) {
    if (!entry || typeof entry !== "object") continue;
    const day = Math.max(1, Math.floor(num(entry.day)));
    const revenue = Math.max(0, Math.floor(num(entry.revenue)));
    const rival = Math.max(0, Math.floor(num(entry.rival)));
    if (market.history.some((item) => item.day === day)) continue;
    market.history.push({ day, revenue, rival });
  }
  market.history.sort((a, b) => a.day - b.day);
  if (market.history.length > 60) market.history = market.history.slice(-60);
  recomputeMarket(market);
  market.best = Math.max(market.best, Math.min(100, Math.floor(num(raw.best))));
  return market;
}

export function rivalConfig(marketData) {
  const list = Array.isArray(marketData) ? marketData : [];
  const rival = list.find((item) => item && item.id === "wantong") ?? list[0];
  return rival && typeof rival === "object" ? rival : null;
}

export function rivalDailyRevenue(rival, day, regionId) {
  if (!rival) return 0;
  const d = Math.max(1, Math.floor(num(day)));
  const base = Math.max(0, num(rival.daily_base));
  const growth = num(rival.daily_growth);
  const modifiers = rival.region_modifier ?? {};
  const modifier = Math.max(0, num(modifiers[regionId] ?? 1)) || 1;
  return Math.max(0, Math.round((base + growth * (d - 1)) * modifier));
}

function recomputeMarket(market) {
  const window = market.history.slice(-7);
  market.player7 = window.reduce((sum, item) => sum + Math.max(0, num(item.revenue)), 0);
  market.rival7 = window.reduce((sum, item) => sum + Math.max(0, num(item.rival)), 0);
  const total = market.player7 + market.rival7;
  market.share = total > 0 ? Math.min(100, Math.round((market.player7 * 100) / total)) : 0;
  market.best = Math.max(market.best, market.share);
}

/** 收店时记账；同一天重复调用不会重复记录。 */
export function recordMarketDay(state, marketData) {
  const market = ensureMarket(state);
  const rival = rivalConfig(marketData);
  if (!rival) return market;

  const day = Math.max(1, Math.floor(num(state.day)));
  if (market.history.some((entry) => Number(entry.day) === day)) return market;

  const regionId = String(state.region?.current ?? "region_luoxia");
  const revenue = Math.max(0, Math.floor(num(state.today?.revenue)));
  market.history.push({ day, revenue, rival: rivalDailyRevenue(rival, day, regionId) });
  if (market.history.length > 60) market.history = market.history.slice(-60);
  recomputeMarket(market);
  return market;
}

function milestoneList(rival) {
  const list = Array.isArray(rival?.milestones) ? rival.milestones : [40, 60, 80];
  return list
    .map((value) => Math.max(0, Math.min(100, Math.floor(num(value)))))
    .filter((value, index, all) => all.indexOf(value) === index)
    .sort((a, b) => a - b);
}

export function marketSummary(state, marketData) {
  const market = ensureMarket(state);
  const rival = rivalConfig(marketData);
  const window = market.history.slice(-7);
  return {
    name: String(rival?.name ?? "万通商会"),
    days: window.length,
    player7: market.player7,
    rival7: market.rival7,
    share: market.share,
    best: market.best,
    milestones: milestoneList(rival),
    history: window.map((entry) => ({ ...entry })),
  };
}
