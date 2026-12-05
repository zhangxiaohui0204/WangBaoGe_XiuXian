/**
 * 万宝阁 Web 验证版 · 纯逻辑层
 *
 * 不依赖 DOM，浏览器与 Node 冒烟测试共用同一份实现。
 * 规则常数与 code/scripts/systems/*.gd 对应，改动时两边同步。
 *
 * M1 新增：预算生效、每日自动补货、店铺等级与升级、货品按等级解锁、存档 v2。
 */

export const SAVE_VERSION = 2;

export const RULES = Object.freeze({
  startMoney: 500,
  startReputation: 10,
  startShopLevel: 1,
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
  return { revenue: 0, cost: 0, deals: 0, days: 0, restock: 0 };
}

export function levelInfo(state, shopLevels) {
  const list = Array.isArray(shopLevels) ? shopLevels : [];
  for (const item of list) {
    if (Number(item.level) === Number(state.shopLevel)) return item;
  }
  return list[0] ?? { level: 1, name: "破铺", cost: 0, cultivation: 0, customers_per_day: 3, stock_cap: 3 };
}

export function nextLevelInfo(state, shopLevels) {
  const list = Array.isArray(shopLevels) ? shopLevels : [];
  for (const item of list) {
    if (Number(item.level) === Number(state.shopLevel) + 1) return item;
  }
  return null;
}

export function capFor(state, shopLevels) {
  return Math.max(1, Number(levelInfo(state, shopLevels).stock_cap ?? 3));
}

export function newGame(goodsList, shopLevels, seedValue = Date.now()) {
  const level = RULES.startShopLevel;
  const cap = Math.max(1, Number((Array.isArray(shopLevels) ? shopLevels[0] : null)?.stock_cap ?? 3));

  const inventory = {};
  for (const goods of goodsList) {
    inventory[goods.id] = isUnlocked(goods, level) ? cap : 0;
  }

  return {
    day: 1,
    shopLevel: level,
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

export function isUnlocked(goods, shopLevel) {
  return Number(goods.unlock_level ?? 1) <= Number(shopLevel);
}

export function unlockedGoods(state, goodsList) {
  return goodsList.filter((goods) => isUnlocked(goods, state.shopLevel));
}

export function lockedGoods(state, goodsList) {
  return goodsList.filter((goods) => !isUnlocked(goods, state.shopLevel));
}

// ────────────────────────── 补货 ──────────────────────────

/** 计算补货缺口：哪些货缺多少、补满共需多少灵石 */
function restockNeeds(state, goodsList, shopLevels) {
  const cap = capFor(state, shopLevels);
  const needs = [];
  let fullCost = 0;

  for (const goods of goodsList) {
    if (!isUnlocked(goods, state.shopLevel)) continue;

    const have = Math.min(stockOf(state, goods.id), cap);
    const gap = cap - have;
    const cost = Math.max(0, Number(goods.cost ?? 0));

    if (gap > 0) {
      needs.push({ id: goods.id, gap, cost, buy: 0 });
      fullCost += gap * cost;
    }
  }

  return { cap, needs, fullCost };
}

/** 进货预览：本次点「立即进货」要花多少、能不能补满 */
export function restockQuote(state, goodsList, shopLevels) {
  const { needs, fullCost } = restockNeeds(state, goodsList, shopLevels);
  let gapCount = 0;
  for (const need of needs) gapCount += need.gap;
  return {
    cost: Math.min(state.money, fullCost),
    fullCost,
    gapCount,
    affordable: state.money >= fullCost,
  };
}

/**
 * 补货：按等级上限把货补满，钱不够就按比例少进。
 * 关键点——不再按数组顺序逐个买，否则灵石总被便宜货吃光、新解锁的贵货一件都进不到。
 */
export function restock(state, goodsList, shopLevels) {
  const { cap, needs, fullCost } = restockNeeds(state, goodsList, shopLevels);

  for (const goods of goodsList) {
    if (stockOf(state, goods.id) > cap) state.inventory[goods.id] = cap;
  }

  if (needs.length === 0) return 0;

  if (state.money >= fullCost) {
    for (const need of needs) need.buy = need.gap;
  } else {
    const ratio = fullCost > 0 ? state.money / fullCost : 0;
    for (const need of needs) {
      need.buy = Math.min(need.gap, Math.floor(need.gap * ratio));
    }

    // 余钱按单价从低到高各补一件，避免出现"每种都差一件"
    let leftover = state.money;
    for (const need of needs) leftover -= need.buy * need.cost;
    const order = needs.slice().sort((a, b) => a.cost - b.cost);
    let progressed = true;
    while (progressed && leftover > 0) {
      progressed = false;
      for (const need of order) {
        if (need.buy < need.gap && need.cost <= leftover) {
          need.buy += 1;
          leftover -= need.cost;
          progressed = true;
        }
      }
    }
  }

  let spent = 0;
  for (const need of needs) {
    if (need.buy <= 0) continue;
    const cost = need.buy * need.cost;
    if (cost > state.money) continue;
    state.money -= cost;
    spent += cost;
    state.inventory[need.id] = stockOf(state, need.id) + need.buy;
  }

  state.totals.restock = Number(state.totals.restock ?? 0) + spent;
  return spent;
}

/** 当前缺货的货品 id 集合，用于货架卡片上的提示 */
export function shortageIds(state, goodsList, shopLevels) {
  const cap = capFor(state, shopLevels);
  const result = new Set();
  for (const goods of goodsList) {
    if (!isUnlocked(goods, state.shopLevel)) continue;
    if (stockOf(state, goods.id) <= 0 && cap > 0) result.add(goods.id);
  }
  return result;
}

// ────────────────────────── 客流 ──────────────────────────

export function buildQueue(customers, day, seedValue, shopLevel, shopLevels) {
  const queue = [];
  const pool = (Array.isArray(customers) ? customers : []).filter(
    (item) => Number(item.min_shop_level ?? 1) <= Number(shopLevel),
  );
  if (pool.length === 0) return queue;

  const rng = createRng(`queue|${day}|${seedValue}`);
  const count = Math.max(
    1,
    Math.floor(Number(levelInfo({ shopLevel }, shopLevels).customers_per_day ?? 3) + (rng() < 0.35 ? 1 : 0)),
  );

  for (let i = 0; i < count; i += 1) {
    const template = pool[Math.floor(rng() * pool.length)];
    if (!template) continue;

    const customer = JSON.parse(JSON.stringify(template));
    const budget = Array.isArray(customer.budget) ? customer.budget : [50, 200];
    const low = Number(budget[0] ?? 50);
    const high = Number(budget[1] ?? low);
    customer.budget = low + Math.floor(rng() * (high - low + 1));
    customer.patienceLeft = Math.max(1, Math.floor(Number(customer.patience ?? 3)));
    customer.annoyed = 0;

    // 这单想要几件（购物篮上限）
    const wantRange = Array.isArray(customer.want_count) ? customer.want_count : [1, 1];
    const wantLow = Math.max(1, Number(wantRange[0] ?? 1));
    const wantHigh = Math.max(wantLow, Number(wantRange[1] ?? wantLow));
    customer.wantCount = wantLow + Math.floor(rng() * (wantHigh - wantLow + 1));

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

/** 心理价 = 基础价 × 偏好 × 急迫 × 声望 × 情绪，且不超过顾客预算 */
export function valueTo(customer, goods, reputation) {
  const multMap = customer.mult ?? {};
  const mult = Number(multMap[goods.category] ?? 0.8);
  const urgency = Number(customer.urgency ?? 0.4);
  const repBonus = clamp(Number(reputation) / RULES.reputationDivisor, RULES.reputationBonusMin, RULES.reputationBonusMax);
  const annoyed = Math.max(RULES.annoyedFloor, 1 - RULES.annoyedPenalty * Number(customer.annoyed ?? 0));

  const raw = goods.base_price * mult * (1 + urgency * RULES.urgencyWeight) * (1 + repBonus) * annoyed;
  const budget = Number(customer.budget ?? 0);
  return budget > 0 ? Math.min(raw, budget) : raw;
}

export function evaluate(customer, goods, price, reputation) {
  if (!wants(customer, goods)) {
    return { outcome: "not_needed", counter: 0, mood: "confused", value: 0 };
  }

  const budget = Number(customer.budget ?? 0);
  if (budget > 0 && Number(goods.cost ?? 0) > budget) {
    return { outcome: "cannot_afford", counter: 0, mood: "ashamed", value: 0 };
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

// ────────────────────────── 购物篮 ──────────────────────────

/** 整单心理价 = min(Σ 单件心理价, 顾客预算) */
export function basketValue(customer, items, reputation) {
  let sum = 0;
  for (const item of items) sum += valueTo(customer, item.goods, reputation);
  const budget = Number(customer.budget ?? 0);
  return budget > 0 ? Math.min(sum, budget) : sum;
}

export function basketTotalAtMarket(state, items) {
  let sum = 0;
  for (const item of items) sum += marketPrice(item.goods, state.day, state.seed);
  return sum;
}

export function evaluateBasket(customer, items, totalPrice, reputation) {
  if (!Array.isArray(items) || items.length === 0) {
    return { outcome: "empty", counter: 0, mood: "confused", value: 0 };
  }
  for (const item of items) {
    if (!wants(customer, item.goods)) {
      return { outcome: "not_needed", counter: 0, mood: "confused", value: 0 };
    }
  }

  const budget = Number(customer.budget ?? 0);
  let costSum = 0;
  for (const item of items) costSum += Number(item.goods.cost ?? 0);
  if (budget > 0 && costSum > budget) {
    return { outcome: "cannot_afford", counter: 0, mood: "ashamed", value: 0 };
  }

  const value = basketValue(customer, items, reputation);
  const ratio = Math.max(0, Number(totalPrice)) / Math.max(1, value);

  if (ratio <= RULES.acceptBand) {
    return { outcome: "accept", counter: 0, mood: "happy", value };
  }
  if (ratio <= RULES.counterBand && Number(customer.patienceLeft ?? 1) > 1) {
    return { outcome: "counter", counter: Math.max(1, Math.round(value * RULES.counterDiscount)), mood: "thinking", value };
  }
  return { outcome: "reject", counter: 0, mood: "angry", value };
}

/** 按各件基础价的比例把整单成交额拆到每件，逐件记账 */
export function recordBasketDeal(state, items, totalPrice) {
  let baseSum = 0;
  for (const item of items) baseSum += Math.max(1, Number(item.goods.base_price ?? 1));

  const total = Math.max(0, Math.round(Number(totalPrice) || 0));
  let allocated = 0;
  const results = [];

  items.forEach((item, index) => {
    const isLast = index === items.length - 1;
    const weight = Math.max(1, Number(item.goods.base_price ?? 1));
    const share = isLast ? Math.max(0, total - allocated) : Math.round((total * weight) / baseSum);
    allocated += share;
    results.push(recordDeal(state, item.goods, share));
  });

  return results;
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

export function endDay(state, goodsList, shopLevels) {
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
    level: state.shopLevel,
    restock: 0,
  };

  state.totals.days += 1;
  state.day += 1;
  state.today = emptyToday();
  report.restock = restock(state, goodsList, shopLevels);
  return report;
}

// ────────────────────────── 店铺升级 ──────────────────────────

export function upgradeShop(state, goodsList, shopLevels) {
  const next = nextLevelInfo(state, shopLevels);
  if (!next) {
    return { ok: false, reason: "已经是最高等级" };
  }
  if (state.cultivation < Number(next.cultivation ?? 0)) {
    return { ok: false, reason: `修为不足，需 ${next.cultivation}` };
  }
  if (state.money < Number(next.cost ?? 0)) {
    return { ok: false, reason: `灵石不足，需 ${next.cost}` };
  }

  state.money -= Number(next.cost ?? 0);
  state.shopLevel = Number(next.level);
  const spent = restock(state, goodsList, shopLevels);
  return { ok: true, level: next, spent };
}

// ────────────────────────── 存档 ──────────────────────────

export function serialize(state) {
  return {
    version: SAVE_VERSION,
    savedAt: new Date().toISOString(),
    state: JSON.parse(JSON.stringify(state)),
  };
}

export function deserialize(payload, goodsList, shopLevels) {
  if (!payload || typeof payload !== "object") return null;

  const version = Number(payload.version);
  if (version !== 1 && version !== SAVE_VERSION) return null;

  const raw = payload.state;
  if (!raw || typeof raw !== "object") return null;

  // v1 存档没有店铺等级，按 1 处理
  const shopLevel = version === 1 ? 1 : clampShopLevel(raw.shopLevel, shopLevels);

  const inventory = {};
  for (const goods of goodsList) {
    inventory[goods.id] = Math.max(0, Math.floor(toNumber(raw.inventory?.[goods.id], 0)));
  }

  const today = raw.today ?? {};
  const totals = raw.totals ?? {};

  return {
    day: Math.max(1, Math.floor(toNumber(raw.day, 1))),
    shopLevel,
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
      restock: toNumber(totals.restock, 0),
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

function clampShopLevel(level, shopLevels) {
  const list = Array.isArray(shopLevels) ? shopLevels : [];
  const max = list.length > 0 ? Number(list[list.length - 1].level) : 1;
  const parsed = Math.floor(toNumber(level, 1));
  if (parsed < 1) return 1;
  if (parsed > max) return max;
  return parsed;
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
      copy.realm_index = Math.max(0, Math.floor(toNumber(copy.realm_index, 0)));
      copy.wantCount = Math.max(1, Math.floor(toNumber(copy.wantCount, 1)));
      return copy;
    });
}