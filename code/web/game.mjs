/**
 * 万宝阁 Web 验证版 · 纯逻辑层
 *
 * 不依赖任何 DOM / 浏览器 API，浏览器与 Node 冒烟测试共用同一份实现，
 * 避免"两套规则各写一遍"导致漂移。
 *
 * 规则常数与 code/scripts/systems/*.gd 一一对应，改动时两边同步
 * （对照表见 docs/WEB_BUILD_PLAN.md §5.2）。
 */

export const RULES = Object.freeze({
  startMoney: 500,
  startReputation: 10,
  meditateGain: 12,
  insightRate: 0.4,
  acceptBand: 1.02,
  counterBand: 1.45,
  // 还价 = 心理价 × 0.80：报高就要挨两成折价，最优点是「报在真实价值附近」
  counterDiscount: 0.8,
  reputationDivisor: 400,
  reputationBonusMin: -0.1,
  reputationBonusMax: 0.25,
  urgencyWeight: 0.25,
  annoyedPenalty: 0.06,
  annoyedFloor: 0.6,
  crowdMin: 3,
  crowdExtra: 3,
  tideAmplitude: 0.12,
  tideJitter: 0.04,
  priceJitterMin: 0.92,
  priceJitterRange: 0.16,
});

/** need = 进入该境界所需的累计修为 */
export const REALMS = Object.freeze([
  { name: "练气一层", need: 0 },
  { name: "练气二层", need: 100 },
  { name: "练气三层", need: 240 },
  { name: "练气四层", need: 480 },
  { name: "练气五层", need: 860 },
  { name: "练气六层", need: 1400 },
  { name: "练气七层", need: 2100 },
  { name: "练气八层", need: 3000 },
  { name: "练气九层", need: 4200 },
  { name: "筑基", need: 6000 },
  { name: "筑基中期", need: 12000 },
]);

// ────────────────────────── 随机 ──────────────────────────

export function hashString(text) {
  let hash = 2166136261 >>> 0;
  for (let i = 0; i < text.length; i += 1) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 16777619) >>> 0;
  }
  return hash >>> 0;
}

function mulberry32(seed) {
  let state = seed >>> 0;
  return function next() {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1) >>> 0;
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function createRng(seedText) {
  return mulberry32(hashString(String(seedText)));
}

// ────────────────────────── 行情 ──────────────────────────

export function tideFactor(day, seedValue) {
  const rng = createRng(`tide|${day}|${seedValue}`);
  const phase = ((day % 7) / 7) * Math.PI * 2;
  return 1 + Math.sin(phase) * RULES.tideAmplitude + (rng() - 0.5) * RULES.tideJitter;
}

export function marketPrice(goods, day, seedValue) {
  const rng = createRng(`price|${goods.id}|${day}|${seedValue}`);
  const daily = RULES.priceJitterMin + rng() * RULES.priceJitterRange;
  const raw = goods.base_price * tideFactor(day, seedValue) * daily;
  return Math.max(1, Math.round(raw));
}

// ────────────────────────── 状态 ──────────────────────────

export function emptyToday() {
  return { revenue: 0, cost: 0, deals: 0, walked: 0 };
}

export function emptyTotals() {
  return { revenue: 0, cost: 0, deals: 0, days: 0 };
}

export function newGame(goodsList, seedValue = Date.now()) {
  const inventory = {};
  for (const goods of goodsList) {
    inventory[goods.id] = Math.max(0, Math.floor(Number(goods.start_stock ?? 0)));
  }
  return {
    day: 1,
    money: RULES.startMoney,
    reputation: RULES.startReputation,
    cultivation: 0,
    realmIndex: 0,
    inventory,
    today: emptyToday(),
    totals: emptyTotals(),
    seed: seedValue,
    queue: [],
  };
}

export function stockOf(state, goodsId) {
  return Math.max(0, Math.floor(Number(state.inventory[goodsId] ?? 0)));
}

// ────────────────────────── 客流 ──────────────────────────

export function buildQueue(customers, day, seedValue) {
  const queue = [];
  if (!Array.isArray(customers) || customers.length === 0) return queue;

  const rng = createRng(`queue|${day}|${seedValue}`);
  const count = RULES.crowdMin + Math.floor(rng() * RULES.crowdExtra);

  for (let i = 0; i < count; i += 1) {
    const template = customers[Math.floor(rng() * customers.length)];
    if (!template) continue;

    const customer = JSON.parse(JSON.stringify(template));
    const budget = Array.isArray(customer.budget) ? customer.budget : [50, 200];
    const low = Number(budget[0] ?? 50);
    const high = Number(budget[1] ?? low);
    customer.budget = low + Math.floor(rng() * (high - low + 1));
    customer.patienceLeft = Math.max(1, Math.floor(Number(customer.patience ?? 3)));
    customer.annoyed = 0;
    customer.uid = `${day}-${i}`;
    queue.push(customer);
  }
  return queue;
}

// ────────────────────────── 议价 ──────────────────────────

export function wants(customer, goods) {
  const list = customer.want_categories ?? [];
  return Array.isArray(list) && list.includes(goods.category);
}

export function valueTo(customer, goods, reputation) {
  const multMap = customer.mult ?? {};
  const mult = Number(multMap[goods.category] ?? 0.8);
  const urgency = Number(customer.urgency ?? 0.4);
  const repBonus = clamp(Number(reputation) / RULES.reputationDivisor, RULES.reputationBonusMin, RULES.reputationBonusMax);
  const annoyed = Math.max(RULES.annoyedFloor, 1 - RULES.annoyedPenalty * Number(customer.annoyed ?? 0));
  return goods.base_price * mult * (1 + urgency * RULES.urgencyWeight) * (1 + repBonus) * annoyed;
}

export function evaluate(customer, goods, price, reputation) {
  if (!wants(customer, goods)) {
    return { outcome: "not_needed", counter: 0, mood: "confused", value: 0 };
  }

  const value = valueTo(customer, goods, reputation);
  const ratio = Math.max(0, Number(price)) / Math.max(1, value);

  if (ratio <= RULES.acceptBand) {
    return { outcome: "accept", counter: 0, mood: "happy", value };
  }
  if (ratio <= RULES.counterBand && Number(customer.patienceLeft ?? 1) > 1) {
    return { outcome: "counter", counter: Math.max(1, Math.round(value * RULES.counterDiscount)), mood: "thinking", value };
  }
  return { outcome: "reject", counter: 0, mood: "angry", value };
}

// ────────────────────────── 结算 ──────────────────────────

export function realmName(state) {
  return REALMS[clampIndex(state.realmIndex)].name;
}

export function nextRealmNeed(state) {
  return REALMS[Math.min(clampIndex(state.realmIndex) + 1, REALMS.length - 1)].need;
}

export function addCultivation(state, delta) {
  state.cultivation += Number(delta) || 0;
  let advanced = false;
  while (state.realmIndex < REALMS.length - 1 && state.cultivation >= nextRealmNeed(state)) {
    state.realmIndex += 1;
    advanced = true;
  }
  return advanced;
}

export function recordDeal(state, goods, price) {
  const cost = Number(goods.cost ?? 0);
  const paid = Math.max(0, Math.round(Number(price) || 0));
  const profit = paid - cost;

  state.today.revenue += paid;
  state.today.cost += cost;
  state.today.deals += 1;
  state.totals.revenue += paid;
  state.totals.cost += cost;
  state.totals.deals += 1;

  state.inventory[goods.id] = Math.max(0, stockOf(state, goods.id) - 1);
  state.money += paid;

  const insight = Math.max(1, Math.round(profit * RULES.insightRate));
  addCultivation(state, insight);
  return { profit, insight };
}

export function recordWalkaway(state) {
  state.today.walked += 1;
  state.reputation = clamp(state.reputation - 1, -100, 100);
}

export function endDay(state) {
  const profit = state.today.revenue - state.today.cost;
  addCultivation(state, RULES.meditateGain);
  const report = {
    day: state.day,
    revenue: state.today.revenue,
    cost: state.today.cost,
    profit,
    deals: state.today.deals,
    walked: state.today.walked,
    meditate: RULES.meditateGain,
  };
  state.totals.days += 1;
  state.day += 1;
  state.today = emptyToday();
  return report;
}

// ────────────────────────── 存档 ──────────────────────────

export function serialize(state) {
  return {
    version: 1,
    savedAt: new Date().toISOString(),
    state: JSON.parse(JSON.stringify(state)),
  };
}

export function deserialize(payload, goodsList) {
  if (!payload || typeof payload !== "object") return null;
  if (Number(payload.version) !== 1) return null;

  const raw = payload.state;
  if (!raw || typeof raw !== "object") return null;

  const inventory = {};
  for (const goods of goodsList) {
    inventory[goods.id] = Math.max(0, Math.floor(toNumber(raw.inventory?.[goods.id], Number(goods.start_stock ?? 0))));
  }

  const today = raw.today ?? {};
  const totals = raw.totals ?? {};

  return {
    day: Math.max(1, Math.floor(toNumber(raw.day, 1))),
    money: Math.max(0, Math.floor(toNumber(raw.money, RULES.startMoney))),
    reputation: clamp(Math.floor(toNumber(raw.reputation, RULES.startReputation)), -100, 100),
    cultivation: Math.max(0, Math.floor(toNumber(raw.cultivation, 0))),
    realmIndex: clampIndex(Math.floor(toNumber(raw.realmIndex, 0))),
    inventory,
    today: {
      revenue: toNumber(today.revenue, 0),
      cost: toNumber(today.cost, 0),
      deals: toNumber(today.deals, 0),
      walked: toNumber(today.walked, 0),
    },
    totals: {
      revenue: toNumber(totals.revenue, 0),
      cost: toNumber(totals.cost, 0),
      deals: toNumber(totals.deals, 0),
      days: toNumber(totals.days, 0),
    },
    seed: toNumber(raw.seed, Date.now()),
    queue: sanitizeQueue(raw.queue),
  };
}

// ────────────────────────── 小工具 ──────────────────────────

export function clamp(value, low, high) {
  if (!Number.isFinite(value)) return low;
  if (value < low) return low;
  if (value > high) return high;
  return value;
}

function clampIndex(index) {
  if (!Number.isFinite(index)) return 0;
  if (index < 0) return 0;
  if (index > REALMS.length - 1) return REALMS.length - 1;
  return Math.floor(index);
}

function toNumber(value, fallback) {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
}

/** 读档时清洗当日客流：丢掉非对象项，数值字段归位，避免脏存档把 UI 弄崩 */
function sanitizeQueue(rawQueue) {
  if (!Array.isArray(rawQueue)) return [];
  return rawQueue
    .filter((item) => item !== null && typeof item === "object")
    .map((item) => {
      const copy = JSON.parse(JSON.stringify(item));
      copy.budget = Math.max(0, Math.floor(toNumber(copy.budget, 0)));
      copy.patienceLeft = Math.max(0, Math.floor(toNumber(copy.patienceLeft, 0)));
      copy.annoyed = Math.max(0, Math.floor(toNumber(copy.annoyed, 0)));
      return copy;
    });
}