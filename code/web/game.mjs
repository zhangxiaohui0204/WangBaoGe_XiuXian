/**
 * 万宝阁 Web 验证版 · 纯逻辑层
 *
 * 不依赖 DOM，浏览器与 Node 冒烟测试共用同一份实现。
 *
 * M3 新增：手动进货、等级权重客群与预算缩放、功法/傀儡/仙草/材料四类、
 *           行商（兜售 / 以物易物 / 赝品 / 赃物）、按品类销售统计、存档 v3。
 */

export const SAVE_VERSION = 3;

export const RULES = Object.freeze({
  startMoney: 500,
  startReputation: 10,
  startShopLevel: 1,
  meditateGain: 12,
  insightRate: 0.4,
  acceptBand: 1.02,
  counterBand: 1.45,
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
  // 行商
  haggleRatio: 0.8,
  haggleSuccess: 0.5,
  peddlerBarterFloor: 0.9,
  fakeExposeChance: 0.35,
  stolenInvestigateChance: 0.35,
  stolenHeatDays: 3,
});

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

export const CATEGORY_LABEL = Object.freeze({
  pill: "丹药",
  talisman: "符箓",
  weapon: "武器",
  artifact: "法器",
  manual: "功法",
  puppet: "傀儡",
  herb: "仙草",
  material: "材料",
  beast: "灵兽",
});

export const REALM_COLOR = Object.freeze({
  qi: "#EFE7DA",
  foundation: "#4FB3A8",
  golden: "#E8B33D",
  nascent: "#7B5CD6",
});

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

// ────────────────────────── 等级与状态 ──────────────────────────

export function emptyToday() {
  return { revenue: 0, cost: 0, deals: 0, walked: 0, byCategory: {} };
}

export function emptyTotals() {
  return { revenue: 0, cost: 0, deals: 0, days: 0, restock: 0 };
}

export function levelInfo(state, shopLevels) {
  const list = Array.isArray(shopLevels) ? shopLevels : [];
  for (const item of list) {
    if (Number(item.level) === Number(state.shopLevel)) return item;
  }
  return list[0] ?? { level: 1, name: "破铺", cost: 0, cultivation: 0, customers_per_day: 3, stock_cap: 3, budget_scale: 1, peddler_chance: 0.12 };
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
  const first = Array.isArray(shopLevels) ? shopLevels[0] : null;
  const cap = Math.max(1, Number(first?.stock_cap ?? 3));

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
    autoRestock: true,
    suspect: {},
    stolenHeat: 0,
    lastSales: {},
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
 * 在预算内把「缺口」落成计划：按比例分配，余钱从便宜的往上各补一件。
 * 全补满与按昨日需求共用这一份分配逻辑，避免两套算法行为不一致。
 */
function allocatePlan(needs, money) {
  const plan = {};
  let fullCost = 0;
  for (const need of needs) fullCost += need.gap * need.cost;

  if (needs.length === 0) return { plan, spent: 0, fullCost: 0 };

  if (money >= fullCost) {
    for (const need of needs) plan[need.id] = need.gap;
    return { plan, spent: fullCost, fullCost };
  }

  const ratio = fullCost > 0 ? money / fullCost : 0;
  let leftover = money;

  for (const need of needs) {
    const buy = Math.min(need.gap, Math.floor(need.gap * ratio));
    if (buy > 0) {
      plan[need.id] = buy;
      leftover -= buy * need.cost;
    }
  }

  const order = needs.slice().sort((a, b) => a.cost - b.cost);
  let progressed = true;
  while (progressed && leftover > 0) {
    progressed = false;
    for (const need of order) {
      const count = plan[need.id] ?? 0;
      if (count < need.gap && need.cost <= leftover) {
        plan[need.id] = count + 1;
        leftover -= need.cost;
        progressed = true;
      }
    }
  }

  return { plan, spent: money - leftover, fullCost };
}

/** 全补满：补到当前等级的库存上限。 */
export function planRestock(state, goodsList, shopLevels) {
  const { needs } = restockNeeds(state, goodsList, shopLevels);
  return allocatePlan(needs, state.money);
}

/**
 * 按昨日销量补货：每个品类目标 = 昨日该品类成交件数 + 2，再摊到该品类已解锁货品。
 * 每种货至少 1 件，避免新品永远没有机会试销；预算不足时沿用同一套比例分配。
 */
export function planAutoRestock(state, goodsList, shopLevels) {
  const cap = capFor(state, shopLevels);
  const lastSales = state.lastSales ?? {};
  const groups = new Map();

  for (const goods of goodsList) {
    if (!isUnlocked(goods, state.shopLevel)) continue;
    const category = goods.category ?? "other";
    if (!groups.has(category)) groups.set(category, []);
    groups.get(category).push(goods);
  }

  const needs = [];
  for (const [category, items] of groups) {
    const sold = Math.max(0, Math.floor(Number(lastSales[category] ?? 0)));
    const targetTotal = Math.min(items.length * cap, Math.max(items.length, sold + 2));
    const base = Math.floor(targetTotal / items.length);
    const extra = targetTotal % items.length;
    // 余数给便宜货，和预算不足时的分配顺序保持一致
    const ordered = items.slice().sort((a, b) => {
      const diff = Number(a.cost ?? 0) - Number(b.cost ?? 0);
      return diff !== 0 ? diff : String(a.id).localeCompare(String(b.id));
    });

    ordered.forEach((goods, index) => {
      const target = Math.min(cap, base + (index < extra ? 1 : 0));
      const have = Math.min(stockOf(state, goods.id), cap);
      const gap = target - have;
      if (gap > 0) {
        needs.push({ id: goods.id, gap, cost: Math.max(0, Number(goods.cost ?? 0)) });
      }
    });
  }

  return allocatePlan(needs, state.money);
}

export function restock(state, goodsList, shopLevels) {
  const cap = capFor(state, shopLevels);
  for (const goods of goodsList) {
    if (stockOf(state, goods.id) > cap) state.inventory[goods.id] = cap;
  }

  const { plan } = planAutoRestock(state, goodsList, shopLevels);
  let spent = 0;

  for (const [goodsId, count] of Object.entries(plan)) {
    const goods = goodsList.find((item) => item.id === goodsId);
    if (!goods) continue;
    const cost = count * Math.max(0, Number(goods.cost ?? 0));
    if (cost > state.money) continue;
    state.money -= cost;
    spent += cost;
    state.inventory[goodsId] = stockOf(state, goodsId) + count;
  }

  state.totals.restock = Number(state.totals.restock ?? 0) + spent;
  return spent;
}

/** 玩家自己决定进多少：plan = { goodsId: 数量 } */
export function restockManual(state, plan, goodsList, shopLevels) {
  const cap = capFor(state, shopLevels);
  const byId = new Map(goodsList.map((goods) => [goods.id, goods]));
  let spent = 0;

  for (const [goodsId, rawCount] of Object.entries(plan ?? {})) {
    const goods = byId.get(goodsId);
    if (!goods || !isUnlocked(goods, state.shopLevel)) continue;

    const unitCost = Math.max(0, Number(goods.cost ?? 0));
    const room = Math.max(0, cap - stockOf(state, goodsId));
    const affordable = unitCost > 0 ? Math.floor(state.money / unitCost) : room;
    const count = Math.min(room, Math.floor(Number(rawCount) || 0), affordable);
    if (count <= 0) continue;

    const cost = count * unitCost;
    state.money -= cost;
    spent += cost;
    state.inventory[goodsId] = stockOf(state, goodsId) + count;
  }

  state.totals.restock = Number(state.totals.restock ?? 0) + spent;
  return spent;
}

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

function weightAt(customer, level) {
  const table = Array.isArray(customer.weight_by_level) ? customer.weight_by_level : null;
  if (!table) return Number(customer.min_shop_level ?? 1) <= Number(level) ? 1 : 0;
  return Math.max(0, Number(table[Number(level) - 1] ?? 0));
}

/** 本店客群构成（按大境界占比），用于顶栏提示 */
export function crowdMix(customers, shopLevel) {
  const mix = { qi: 0, foundation: 0, golden: 0, nascent: 0 };
  let total = 0;
  for (const customer of customers) {
    const weight = weightAt(customer, shopLevel);
    if (weight <= 0) continue;
    const tier = customer.realm_tier ?? "qi";
    mix[tier] = (mix[tier] ?? 0) + weight;
    total += weight;
  }
  if (total <= 0) return mix;
  for (const key of Object.keys(mix)) mix[key] = Math.round((mix[key] / total) * 100);
  return mix;
}

export function buildQueue(customers, day, seedValue, shopLevel, shopLevels) {
  const queue = [];
  const pool = (Array.isArray(customers) ? customers : []).filter((item) => weightAt(item, shopLevel) > 0);
  if (pool.length === 0) return queue;

  const rng = createRng(`queue|${day}|${seedValue}`);
  const info = levelInfo({ shopLevel }, shopLevels);
  const count = Math.max(1, Math.floor(Number(info.customers_per_day ?? 3) + (rng() < 0.35 ? 1 : 0)));
  const budgetScale = Number(info.budget_scale ?? 1);

  const totalWeight = pool.reduce((sum, item) => sum + weightAt(item, shopLevel), 0);

  for (let i = 0; i < count; i += 1) {
    let roll = rng() * totalWeight;
    let template = pool[pool.length - 1];
    for (const candidate of pool) {
      roll -= weightAt(candidate, shopLevel);
      if (roll <= 0) {
        template = candidate;
        break;
      }
    }

    const customer = JSON.parse(JSON.stringify(template));
    const budget = Array.isArray(customer.budget) ? customer.budget : [50, 200];
    const low = Number(budget[0] ?? 50);
    const high = Number(budget[1] ?? low);
    customer.budget = Math.round((low + rng() * (high - low)) * budgetScale);
    customer.patienceLeft = Math.max(1, Math.floor(Number(customer.patience ?? 3)));
    customer.annoyed = 0;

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

  if (!state.today.byCategory) state.today.byCategory = {};
  state.today.byCategory[goods.category] = (state.today.byCategory[goods.category] ?? 0) + 1;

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

export function recordWalkaway(state) {
  state.today.walked += 1;
  state.reputation = clamp(state.reputation - 1, -100, 100);
}

/** 卖赝品被当场识破：返回是否识破（会扣声望、消耗一次嫌疑） */
export function exposureCheck(state, goods) {
  if (!state.suspect) state.suspect = {};
  const count = Number(state.suspect[goods.id] ?? 0);
  if (count <= 0) return { exposed: false, left: 0 };

  // 每次检查都要换种子，否则同一天内结果恒定（第一次没被抓到，之后永远抓不到）
  state.suspectChecks = Number(state.suspectChecks ?? 0) + 1;
  const rng = createRng(`suspect|${state.suspectChecks}|${state.seed}|${goods.id}`);
  const exposed = rng() < RULES.fakeExposeChance;
  if (exposed) {
    state.suspect[goods.id] = count - 1;
    state.reputation = clamp(state.reputation - 8, -100, 100);
    return { exposed: true, left: count - 1 };
  }
  return { exposed: false, left: count };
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
    stolenPenalty: 0,
  };

  // 赃物被查
  if (Number(state.stolenHeat ?? 0) > 0) {
    const rng = createRng(`stolen|${state.day}|${state.seed}`);
    if (rng() < RULES.stolenInvestigateChance) {
      const penalty = 200 + Math.round(rng() * 300);
      state.money = Math.max(0, state.money - penalty);
      state.reputation = clamp(state.reputation - 8, -100, 100);
      state.stolenHeat = 0;
      report.stolenPenalty = penalty;
    } else {
      state.stolenHeat = Number(state.stolenHeat) - 1;
    }
  }

  state.lastSales = { ...(state.today.byCategory ?? {}) };
  state.totals.days += 1;
  state.day += 1;
  state.today = emptyToday();

  if (state.autoRestock !== false) {
    report.restock = restock(state, goodsList, shopLevels);
  }

  return report;
}

// ────────────────────────── 店铺升级 ──────────────────────────

export function upgradeShop(state, goodsList, shopLevels) {
  const next = nextLevelInfo(state, shopLevels);
  if (!next) return { ok: false, reason: "已经是最高等级" };
  if (state.cultivation < Number(next.cultivation ?? 0)) {
    return { ok: false, reason: `修为不足，需 ${next.cultivation}` };
  }
  if (state.money < Number(next.cost ?? 0)) {
    return { ok: false, reason: `灵石不足，需 ${next.cost}` };
  }

  state.money -= Number(next.cost ?? 0);
  state.shopLevel = Number(next.level);
  const spent = state.autoRestock !== false ? restock(state, goodsList, shopLevels) : 0;
  return { ok: true, level: next, spent };
}

// ────────────────────────── 行商 ──────────────────────────

export function rollPeddler(state, peddlers, goodsList, shopLevels) {
  if (!Array.isArray(peddlers) || peddlers.length === 0) return null;

  const info = levelInfo(state, shopLevels);
  const chance = Number(info.peddler_chance ?? 0);
  const rng = createRng(`peddler|${state.day}|${state.seed}`);
  if (rng() >= chance) return null;

  const pool = peddlers.filter((item) => Number(item.min_shop_level ?? 1) <= Number(state.shopLevel));
  if (pool.length === 0) return null;

  const totalWeight = pool.reduce((sum, item) => sum + Math.max(1, Number(item.weight ?? 1)), 0);
  let roll = rng() * totalWeight;
  let template = pool[pool.length - 1];
  for (const candidate of pool) {
    roll -= Math.max(1, Number(candidate.weight ?? 1));
    if (roll <= 0) {
      template = candidate;
      break;
    }
  }

  const byId = new Map(goodsList.map((goods) => [goods.id, goods]));
  const available = (template.goods_pool ?? [])
    .map((id) => byId.get(id))
    .filter((goods) => goods && isUnlocked(goods, state.shopLevel));
  if (available.length === 0) return null;

  const count = Math.min(available.length, 1 + Math.floor(rng() * 2));
  const used = new Set();
  const items = [];

  for (let i = 0; i < count; i += 1) {
    const goods = available[Math.floor(rng() * available.length)];
    if (used.has(goods.id)) continue;
    used.add(goods.id);

    const range = Array.isArray(template.retail_price_ratio) ? template.retail_price_ratio : [0.6, 0.9];
    const low = Number(range[0] ?? 0.6);
    const high = Number(range[1] ?? low);
    const price = Math.max(1, Math.round(goods.base_price * (low + rng() * (high - low))));

    const rollAuthenticity = rng();
    const fakeChance = Number(template.fake_chance ?? 0);
    const stolenChance = Number(template.stolen_chance ?? 0);
    let authenticity = "genuine";
    if (rollAuthenticity < fakeChance) authenticity = "fake";
    else if (rollAuthenticity < fakeChance + stolenChance) authenticity = "stolen";

    items.push({ goodsId: goods.id, price, authenticity });
  }

  if (items.length === 0) return null;

  return {
    id: template.id,
    name: template.name,
    greet: template.greet_line,
    hint: template.hint_line,
    barter: template.barter !== false,
    items,
    uid: `${state.day}-peddler`,
  };
}

function addStock(state, goodsId, count = 1) {
  state.inventory[goodsId] = stockOf(state, goodsId) + count;
}

export function peddlerBuy(state, peddler, index, goodsList) {
  const item = peddler?.items?.[index];
  if (!item) return { ok: false, reason: "这件货已经不在了。" };
  if (state.money < item.price) return { ok: false, reason: `灵石不够，需 ${item.price}` };

  state.money -= item.price;
  addStock(state, item.goodsId, 1);

  if (item.authenticity === "fake") {
    state.suspect[item.goodsId] = Number(state.suspect[item.goodsId] ?? 0) + 1;
  }
  if (item.authenticity === "stolen") {
    state.stolenHeat = Math.max(Number(state.stolenHeat ?? 0), RULES.stolenHeatDays);
  }

  peddler.items.splice(index, 1);
  return { ok: true, price: item.price, authenticity: item.authenticity };
}

/** 砍价：出 80%，五成概率被接受 */
export function peddlerHaggle(state, peddler, index) {
  const item = peddler?.items?.[index];
  if (!item) return { ok: false, reason: "这件货已经不在了。" };
  if (item.haggleTried) return { ok: false, refused: true, offer: 0, reason: "他已经不肯再松口了。" };

  // 每件货只给一次砍价机会，否则可以无限重试直到蒙中
  item.haggleTried = true;

  const offer = Math.max(1, Math.round(item.price * RULES.haggleRatio));
  const rng = createRng(`haggle|${peddler.uid}|${index}|${state.seed}`);
  if (rng() >= RULES.haggleSuccess) {
    return { ok: false, refused: true, offer };
  }
  if (state.money < offer) {
    return { ok: false, reason: `灵石不够，需 ${offer}` };
  }

  state.money -= offer;
  addStock(state, item.goodsId, 1);
  if (item.authenticity === "fake") {
    state.suspect[item.goodsId] = Number(state.suspect[item.goodsId] ?? 0) + 1;
  }
  if (item.authenticity === "stolen") {
    state.stolenHeat = Math.max(Number(state.stolenHeat ?? 0), RULES.stolenHeatDays);
  }

  peddler.items.splice(index, 1);
  return { ok: true, price: offer, authenticity: item.authenticity };
}

/** 以物易物：用自己仓库里的一件去换 */
export function evaluateBarter(state, goodsList, playerGoodsId, peddlerItem) {
  const goods = goodsList.find((item) => item.id === playerGoodsId);
  if (!goods) return { ok: false, reason: "没有这件货。" };
  if (stockOf(state, playerGoodsId) <= 0) return { ok: false, reason: "库存里没有这件货。" };
  if (!peddlerItem) return { ok: false, reason: "对方已经收摊。" };

  const mine = marketPrice(goods, state.day, state.seed);
  const theirs = Number(peddlerItem.price);
  if (mine >= theirs * RULES.peddlerBarterFloor) {
    return { ok: true, needMoney: 0, mine, theirs };
  }

  const gap = Math.round(theirs - mine);
  if (state.money >= gap) return { ok: true, needMoney: gap, mine, theirs };
  return { ok: false, reason: `还得补 ${gap} 灵石，你不够。`, mine, theirs };
}

export function applyBarter(state, peddler, index, playerGoodsId, goodsList) {
  const item = peddler?.items?.[index];
  const check = evaluateBarter(state, goodsList, playerGoodsId, item);
  if (!check.ok) return check;

  if (check.needMoney > 0) state.money -= check.needMoney;
  state.inventory[playerGoodsId] = Math.max(0, stockOf(state, playerGoodsId) - 1);
  addStock(state, item.goodsId, 1);

  if (item.authenticity === "fake") {
    state.suspect[item.goodsId] = Number(state.suspect[item.goodsId] ?? 0) + 1;
  }
  if (item.authenticity === "stolen") {
    state.stolenHeat = Math.max(Number(state.stolenHeat ?? 0), RULES.stolenHeatDays);
  }

  peddler.items.splice(index, 1);
  return { ok: true, needMoney: check.needMoney };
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
  if (version !== 1 && version !== 2 && version !== SAVE_VERSION) return null;

  const raw = payload.state;
  if (!raw || typeof raw !== "object") return null;

  const shopLevel = version === 1 ? 1 : clampShopLevel(raw.shopLevel, shopLevels);

  const inventory = {};
  for (const goods of goodsList) {
    inventory[goods.id] = Math.max(0, Math.floor(toNumber(raw.inventory?.[goods.id], 0)));
  }

  const today = raw.today ?? {};
  const totals = raw.totals ?? {};
  const byCategory = {};
  const rawByCategory = today.byCategory ?? {};
  for (const key of Object.keys(rawByCategory)) {
    byCategory[key] = Math.max(0, Math.floor(toNumber(rawByCategory[key], 0)));
  }

  const suspect = {};
  const rawSuspect = raw.suspect ?? {};
  for (const key of Object.keys(rawSuspect)) {
    const count = Math.max(0, Math.floor(toNumber(rawSuspect[key], 0)));
    if (count > 0) suspect[key] = count;
  }

  const lastSales = {};
  const rawLastSales = raw.lastSales ?? {};
  for (const key of Object.keys(rawLastSales)) {
    lastSales[key] = Math.max(0, Math.floor(toNumber(rawLastSales[key], 0)));
  }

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
      byCategory,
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
    autoRestock: raw.autoRestock !== false,
    suspect,
    stolenHeat: Math.max(0, Math.floor(toNumber(raw.stolenHeat, 0))),
    lastSales,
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