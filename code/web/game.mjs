/**
 * 万宝阁 Web 验证版 · 纯逻辑层
 *
 * 不依赖 DOM，浏览器与 Node 冒烟测试共用同一份实现。
 *
 * M3 新增：手动进货、等级权重客群与预算缩放、功法/傀儡/仙草/材料四类、
 *           行商（兜售 / 以物易物 / 赝品 / 赃物）、按品类销售统计、存档 v3。
 * M4-0/1 新增：境界扩到元婴、时辰与排队等待、雇员（伙计）招聘/工资/代接、存档 v4。
 * M4-2/3 新增：货品扩到 45、炼丹阁/炼器阁、配方生产队列、炼丹师/炼器师、存档 v5。
 * M4-4 新增：宗门归属、月度税赋、修为豁免、宗门供货支持、存档 v6。
 * M4-5 新增：每日骚扰事件、修为/护卫/宗门防御、事件结算与历史、存档 v7。
 * M4-6 新增：月度拍卖、宗门委托、寄卖托管、存档 v8。
 * M4-7 新增：三地区经营、迁店、地区税金/租金/风险/客流修正、存档 v9。
 * M8-A 新增：主线目标、旗标、章节推进、存档 v11。
 * M8-B 新增：第二~三章、拍卖胜场、地区到访、万通商会的坊市份额、存档 v12。
 */

import { defaultStory, sanitizeStory, syncStory } from "./story.mjs";
import { defaultEnding, sanitizeEnding, defaultLegacy, sanitizeLegacy } from "./endings.mjs";
import { defaultAchievements, sanitizeAchievements, syncAchievements, grantAchievementMilestones } from "./achievements.mjs";
import { emptyDaily, sanitizeDaily, generateDaily } from "./daily.mjs";
import { defaultDecorations, sanitizeDecorations } from "./decorations.mjs";
import { emptyMarket, sanitizeMarket, recordMarketDay } from "./market.mjs";

export const SAVE_VERSION = 19;

export const RULES = Object.freeze({
  startMoney: 500,
  startReputation: 10,
  legacyReputationBonus: 5,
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
  // 时辰与雇员
  baseTimeSlots: 4,
  autoServePriceFactor: 0.95,
  autoServeBudgetCap: 1000,
  unpaidQuitDays: 3,
  employeeDailyExp: 1,
  employeeTrainExp: 10,
  employeeTrainBaseCost: 30,
  sectSwitchCost: 500,
  sectSupportDiscount: 0.7,
  eventBaseChance: 0.15,
  eventChancePerLevel: 0.04,
  eventSecondChance: 0.2,
  eventRealmReduction: 0.04,
  eventMaxReduction: 0.6,
  eventDifficultyBase: 8,
  eventGuardDefense: 3,
  eventSectFavorCost: 10,
  eventGuardBonus: 5,
  auctionUnlockLevel: 4,
  auctionInterval: 30,
  auctionLots: 3,
  auctionBidStep: 0.15,
  auctionBuyerPremium: 0.1,
  auctionStartFactor: 0.8,
  auctionRivalMin: 1.0,
  auctionRivalRange: 0.25,
  commissionInterval: 30,
  commissionOffers: 2,
  restockReserveFloor: 500,
  consignmentDays: 7,
  consignmentMax: 3,
  consignmentCommission: 0.15,
  consignmentBaseChance: 0.6,
  consignmentPricePenalty: 1.5,
  consignmentMinChance: 0.1,
  consignmentMaxChance: 0.8,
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
  { name: "筑基后期", need: 20000, cost: 6000 },
  { name: "金丹初期", need: 40000, cost: 12000 },
  { name: "金丹中期", need: 65000, cost: 24000 },
  { name: "金丹后期", need: 100000, cost: 48000 },
  { name: "元婴初期", need: 160000, cost: 72000 },
  { name: "元婴中期", need: 250000, cost: 180000 },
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
  return {
    revenue: 0, cost: 0, deals: 0, walked: 0, left: 0, autoServed: 0,
    crafted: 0, eventsHandled: 0, byCategory: {},
  };
}

export function emptyTotals() {
  return {
    revenue: 0, cost: 0, deals: 0, days: 0, restock: 0, wages: 0,
    left: 0, autoServed: 0, crafted: 0, tax: 0, rent: 0,
    auctionSpend: 0, auctionWins: 0, consignment: 0, commissionReward: 0,
  };
}

export function levelInfo(state, shopLevels) {
  const list = Array.isArray(shopLevels) ? shopLevels : [];
  for (const item of list) {
    if (Number(item.level) === Number(state.shopLevel)) return item;
  }
  return list[0] ?? { level: 1, name: "破铺", cost: 0, cultivation: 0, customers_per_day: 3, stock_cap: 3, employee_slots: 1, budget_scale: 1, peddler_chance: 0.12 };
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

export function newGame(goodsList, shopLevels, seedValue = Date.now(), factionId = "", factionChosen = false, legacy = null, insights = null) {
  const level = RULES.startShopLevel;
  const first = Array.isArray(shopLevels) ? shopLevels[0] : null;
  const cap = Math.max(1, Number(first?.stock_cap ?? 3));
  const faction = {
    id: String(factionId ?? ""),
    chosen: Boolean(factionChosen || factionId),
  };
  const carried = sanitizeLegacy(legacy);
  const legacyBonus = carried.runs > 0 ? RULES.legacyReputationBonus : 0;

  const inventory = {};
  for (const goods of goodsList) {
    inventory[goods.id] = isUnlocked(goods, level) && factionAllows(goods, faction.id) ? cap : 0;
  }

  return {
    day: 1,
    month: 1,
    shopLevel: level,
    money: RULES.startMoney,
    reputation: RULES.startReputation + legacyBonus,
    cultivation: 0,
    cultivationPeak: 0,
    insight: { points: 0, total: 0, allocated: {} },
    // 悟性数据表随状态携带，供 insightBonus 在不额外传参时也能取到（M14-2）。
    insightTable: Array.isArray(insights) ? insights : [],
    realmIndex: 0,
    inventory,
    today: emptyToday(),
    totals: emptyTotals(),
    seed: seedValue,
    queue: [],
    timeLeft: RULES.baseTimeSlots,
    employees: [],
    production: {
      alchemy: { level: 0, queue: [], employeeId: null },
      forge: { level: 0, queue: [], employeeId: null },
    },
    craftSeq: 0,
    faction,
    sect: {
      id: "sect_taixu",
      favor: 0,
      debt: 0,
      debtMonths: 0,
      nextTaxDay: 30,
      monthRevenue: 0,
      switched: false,
      supportOffer: null,
    },
    events: { pending: [], history: [] },
    auction: { nextDay: 30, lots: [] },
    consignments: [],
    commissions: { nextDay: 30, available: [], active: [] },
    region: {
      current: "region_luoxia",
      unlocked: ["region_luoxia"],
      rent: 0,
      taxModifier: 1,
      risk: 1,
      customerModifier: 1,
      budgetModifier: 1,
    },
    autoRestock: true,
    suspect: {},
    stolenHeat: 0,
    lastSales: {},
    story: defaultStory(),
    market: emptyMarket(),
    ending: defaultEnding(),
    legacy: carried,
    achievements: defaultAchievements(),
    daily: emptyDaily(),
    decorations: defaultDecorations(),
  };
}

export function stockOf(state, goodsId) {
  return Math.max(0, Math.floor(Number(state.inventory[goodsId] ?? 0)));
}

export function isUnlocked(goods, shopLevel) {
  return Number(goods.unlock_level ?? 1) <= Number(shopLevel);
}

export function factionAllows(goods, factionId) {
  const list = goods?.factions;
  if (!Array.isArray(list) || list.length === 0) return true;
  return list.includes(String(factionId ?? ""));
}

export function isAvailable(state, goods) {
  return Boolean(state) && isUnlocked(goods, state.shopLevel) && factionAllows(goods, state.faction?.id ?? "");
}

/** 配方势力过滤（M13-4-2）：只用于列表展示；炼制队列按 id 查找，不受此限制。 */
export function recipeAllowed(state, recipe) {
  if (!recipe || typeof recipe !== "object") return false;
  return factionAllows(recipe, state.faction?.id ?? "");
}

export function availableGoods(state, goodsList) {
  return goodsList.filter((goods) => isAvailable(state, goods));
}

export function unlockedGoods(state, goodsList) {
  return goodsList.filter((goods) => factionAllows(goods, state.faction?.id ?? "") && isUnlocked(goods, state.shopLevel));
}

export function lockedGoods(state, goodsList) {
  return goodsList.filter((goods) => factionAllows(goods, state.faction?.id ?? "") && !isUnlocked(goods, state.shopLevel));
}

// ────────────────────────── 地区 ──────────────────────────

function ensureRegion(state) {
  if (!state.region || typeof state.region !== "object") state.region = {};
  state.region.current = String(state.region.current ?? "region_luoxia");
  state.region.unlocked = Array.isArray(state.region.unlocked) ? state.region.unlocked : [state.region.current];
  state.region.rent = Math.max(0, Number(state.region.rent ?? 0));
  state.region.taxModifier = Math.max(0.1, Number(state.region.taxModifier ?? 1));
  state.region.risk = Math.max(0.1, Number(state.region.risk ?? 1));
  state.region.customerModifier = Math.max(0.1, Number(state.region.customerModifier ?? 1));
  state.region.budgetModifier = Math.max(0.1, Number(state.region.budgetModifier ?? 1));
  return state.region;
}

export function regionInfo(state, regions) {
  const region = ensureRegion(state);
  return (Array.isArray(regions) ? regions : []).find((item) => item.id === region.current) ?? {
    id: "region_luoxia",
    name: "落霞坊市",
    unlock_shop_level: 1,
    unlock_realm_index: 0,
    travel_cost: 0,
    rent: 0,
    tax_modifier: 1,
    risk: 1,
    customer_modifier: 1,
    budget_modifier: 1,
  };
}

export function regionLockReason(state, region) {
  if (Number(state.shopLevel) < Number(region.unlock_shop_level ?? 1)) {
    return `需铺子 Lv.${region.unlock_shop_level}`;
  }
  if (Number(state.realmIndex ?? 0) < Number(region.unlock_realm_index ?? 0)) {
    return `需修为 ${REALMS[Math.min(REALMS.length - 1, Number(region.unlock_realm_index ?? 0))]?.name ?? ""}`;
  }
  return "";
}

/** 迁店：扣灵石、当日歇业；库存与雇员随店迁移 */
export function travelToRegion(state, regionId, regions, shopLevels) {
  const region = ensureRegion(state);
  const target = (Array.isArray(regions) ? regions : []).find((item) => item.id === regionId);
  if (!target) return { ok: false, reason: "没有这个地区" };
  if (target.id === region.current) return { ok: false, reason: "已经在本地区" };
  const locked = regionLockReason(state, target);
  if (locked) return { ok: false, reason: locked };
  if (Array.isArray(state.queue) && state.queue.length > 0) return { ok: false, reason: "先接待完门口的客人" };
  if ((state.events?.pending?.length ?? 0) > 0) return { ok: false, reason: "先处理门外的事" };

  const cost = Math.max(0, Number(target.travel_cost ?? 0));
  if (state.money < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };

  state.money -= cost;
  region.current = target.id;
  if (!region.unlocked.includes(target.id)) region.unlocked.push(target.id);
  region.rent = Math.max(0, Number(target.rent ?? 0));
  region.taxModifier = Math.max(0.1, Number(target.tax_modifier ?? 1));
  region.risk = Math.max(0.1, Number(target.risk ?? 1));
  region.customerModifier = Math.max(0.1, Number(target.customer_modifier ?? 1));
  region.budgetModifier = Math.max(0.1, Number(target.budget_modifier ?? 1));
  state.timeLeft = 0;
  state.queue = [];
  return { ok: true, region: target, cost };
}

// ────────────────────────── 时辰与雇员 ──────────────────────────

export function clerkCount(state) {
  return (Array.isArray(state.employees) ? state.employees : []).filter((item) => item.role === "clerk").length;
}

export function guardCount(state) {
  return (Array.isArray(state.employees) ? state.employees : []).filter((item) => item.role === "guard").length;
}

export function employeeSlots(state, shopLevels) {
  return Math.max(1, Number(levelInfo(state, shopLevels).employee_slots ?? 1));
}

export function timeSlotsFor(state, shopLevels) {
  return Math.max(1, RULES.baseTimeSlots + clerkCount(state));
}

export function employeeWageTotal(state) {
  return (Array.isArray(state.employees) ? state.employees : []).reduce(
    (sum, item) => sum + Math.max(0, Number(item.wage ?? 0)),
    0,
  );
}

export function employeeRealmCap(state, shopLevels) {
  return Math.max(0, Math.floor(Number(levelInfo(state, shopLevels).employee_realm_cap ?? 10)));
}

export function employeeRealmName(employee) {
  return realmName({ realmIndex: Number(employee?.realm_index ?? 0) });
}

function resolveTraits(ids, traitsData) {
  const map = new Map(
    (Array.isArray(traitsData) ? traitsData : []).map((trait) => [String(trait.id ?? ""), trait]),
  );
  const result = [];
  for (const id of Array.isArray(ids) ? ids : []) {
    const trait = map.get(String(id ?? ""));
    if (!trait) continue;
    result.push({
      id: String(trait.id ?? ""),
      name: String(trait.name ?? trait.id ?? ""),
      desc: String(trait.desc ?? ""),
      effect: String(trait.effect ?? ""),
      value: Number(trait.value ?? 0),
    });
  }
  return result;
}

function sanitizeTraits(raw) {
  const result = [];
  for (const item of Array.isArray(raw) ? raw : []) {
    if (!item || typeof item !== "object") continue;
    result.push({
      id: String(item.id ?? "").slice(0, 48),
      name: String(item.name ?? item.id ?? "").slice(0, 32),
      desc: String(item.desc ?? "").slice(0, 96),
      effect: String(item.effect ?? "").slice(0, 32),
      value: Number(item.value ?? 0),
    });
  }
  return result;
}

export function employeeTraitValue(employee, effect) {
  const wanted = String(effect ?? "");
  return (Array.isArray(employee?.traits) ? employee.traits : []).reduce(
    (sum, trait) => sum + (String(trait?.effect ?? "") === wanted ? Number(trait?.value ?? 0) : 0),
    0,
  );
}

function clerkSales(employee) {
  return Math.max(0, Number(employee?.sales ?? 0)) + employeeTraitValue(employee, "sales");
}

export function employeeSalesTotal(state) {
  return (Array.isArray(state.employees) ? state.employees : [])
    .filter((item) => item.role === "clerk")
    .reduce((sum, item) => sum + clerkSales(item), 0);
}

export function employeeMaxSales(state) {
  let best = 0;
  for (const item of Array.isArray(state.employees) ? state.employees : []) {
    if (item.role !== "clerk") continue;
    best = Math.max(best, clerkSales(item));
  }
  return best;
}

export function salesBudgetBonus(state) {
  return Math.min(0.15, employeeSalesTotal(state) * 0.01);
}

export function queueWaitBonus(state) {
  return clerkCount(state) + Math.floor(employeeSalesTotal(state) / 5);
}

function employeeLevelRows(levels) {
  return (Array.isArray(levels) ? levels : [])
    .filter((item) => item && Number.isFinite(Number(item.level)))
    .slice()
    .sort((a, b) => Number(a.level) - Number(b.level));
}

export function employeeLevelInfo(employee, levels) {
  const rows = employeeLevelRows(levels);
  const exp = Math.max(0, Math.floor(Number(employee?.exp ?? 0)));
  let current = rows[0] ?? { level: 1, exp: 0, wage_mult: 1, attr_cap: 5 };
  let next = null;
  for (const row of rows) {
    if (exp >= Math.max(0, Number(row.exp ?? 0))) current = row;
    else if (next === null) next = row;
  }
  return {
    level: Math.max(1, Math.floor(Number(current.level ?? 1))),
    exp,
    nextExp: next ? Math.max(0, Math.floor(Number(next.exp ?? 0))) : null,
    attrCap: Math.max(0, Math.floor(Number(current.attr_cap ?? 5))),
    wageMult: Math.max(0, Number(current.wage_mult ?? 1)),
    maxLevel: rows.length > 0 ? Math.max(1, Math.floor(Number(rows[rows.length - 1].level ?? 1))) : 1,
  };
}

export function employeeTrainStat(employee) {
  if (employee?.role === "clerk") return "sales";
  if (employee?.role === "alchemist" || employee?.role === "forge") return "craft";
  return "";
}

export function employeeTrainCost(employee, levels) {
  if (!employee) return 0;
  const info = employeeLevelInfo(employee, levels);
  const stat = employeeTrainStat(employee);
  if (stat) {
    return Math.max(0, Math.round(RULES.employeeTrainBaseCost * (Number(employee[stat] ?? 0) + 1) * info.level));
  }
  return Math.max(0, Math.round(RULES.employeeTrainBaseCost * info.level));
}

export function addEmployeeExp(employee, amount) {
  if (!employee) return 0;
  employee.exp = Math.min(9999, Math.max(0, Math.floor(Number(employee.exp ?? 0)) + Math.max(0, Math.floor(Number(amount ?? 0)))));
  return employee.exp;
}

export function syncEmployeeLevels(state, levels) {
  if (employeeLevelRows(levels).length === 0) return [];
  const promotions = [];
  for (const employee of Array.isArray(state.employees) ? state.employees : []) {
    const before = Math.max(1, Math.floor(Number(employee.level ?? 1)));
    const info = employeeLevelInfo(employee, levels);
    if (!(Number(employee.base_wage) > 0)) employee.base_wage = Math.max(0, Number(employee.wage ?? 0));
    employee.level = info.level;
    employee.wage = Math.max(0, Math.round(Number(employee.base_wage ?? 0) * info.wageMult));
    if (info.level > before) {
      promotions.push({ id: String(employee.id ?? ""), name: String(employee.name ?? "雇员"), level: info.level });
    }
  }
  return promotions;
}

/** 培养：伙计练售卖、炼丹/炼器练炼制、护卫操练；每人每天一次。 */
export function trainEmployee(state, employeeId, levels) {
  const employee = (Array.isArray(state.employees) ? state.employees : []).find(
    (item) => String(item.id ?? "") === String(employeeId ?? ""),
  );
  if (!employee) return { ok: false, reason: "没有这名雇员" };
  if (employee.trainedToday) return { ok: false, reason: "今天已经培养过了" };

  const info = employeeLevelInfo(employee, levels);
  const stat = employeeTrainStat(employee);
  if (stat && Number(employee[stat] ?? 0) >= info.attrCap) {
    return { ok: false, reason: `当前等级最多练到 ${info.attrCap}` };
  }
  const cost = employeeTrainCost(employee, levels);
  if (state.money < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };

  state.money -= cost;
  if (stat) employee[stat] = Math.max(0, Math.floor(Number(employee[stat] ?? 0)) + 1);
  addEmployeeExp(employee, RULES.employeeTrainExp);
  employee.trainedToday = true;
  const promotions = syncEmployeeLevels(state, levels);
  return { ok: true, cost, stat, employee, promotions };
}

export function guardLevelDefense(state) {
  return (Array.isArray(state.employees) ? state.employees : [])
    .filter((item) => item.role === "guard")
    .reduce((sum, item) => sum + Math.max(0, Math.floor(Number(item.level ?? 1)) - 1), 0);
}

/** 招聘一名雇员：占用槽位、扣招聘费，伙计当天多 1 个时辰 */
export function hireEmployee(state, template, shopLevels, traitsData = []) {
  if (!template || !template.id) return { ok: false, reason: "没有这名雇员" };
  const employees = Array.isArray(state.employees) ? state.employees : [];
  if (employees.some((item) => item.id === template.id)) return { ok: false, reason: "已经雇过这名雇员" };
  if (employees.length >= employeeSlots(state, shopLevels)) {
    return { ok: false, reason: `雇员槽已满（${employeeSlots(state, shopLevels)}）` };
  }
  const unlock = Number(template.unlock_shop_level ?? 1);
  if (Number(state.shopLevel) < unlock) return { ok: false, reason: `需铺子 Lv.${unlock} 才能雇` };
  const realmIndex = clamp(Math.floor(Number(template.realm_index ?? 0)), 0, 16);
  const realmCap = employeeRealmCap(state, shopLevels);
  if (realmIndex > realmCap) {
    return { ok: false, reason: `铺子等级不足，最多可招${realmName({ realmIndex: realmCap })}` };
  }

  const cost = Math.max(0, Number(template.hire_cost ?? 0));
  if (state.money < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };

  state.money -= cost;
  const role = ["clerk", "guard", "alchemist", "forge"].includes(template.role) ? template.role : "clerk";
  const employee = {
    id: String(template.id),
    name: String(template.name ?? "伙计"),
    role,
    realm_index: realmIndex,
    craft: clamp(Math.floor(Number(template.craft ?? 0)), 0, 5),
    sales: clamp(Math.floor(Number(template.sales ?? 0)), 0, 5),
    wage: Math.max(0, Math.floor(Number(template.wage ?? 0))),
    auto_serve_limit: Math.max(0, Math.floor(Number(template.auto_serve_limit ?? 1))),
    traits: resolveTraits(template.traits, traitsData),
    exp: 0,
    level: 1,
    base_wage: Math.max(0, Math.floor(Number(template.wage ?? 0))),
    trainedToday: false,
    servedToday: 0,
    unpaidDays: 0,
  };
  state.employees = [...employees, employee];
  if (employee.role === "clerk") {
    state.timeLeft = Math.min(timeSlotsFor(state, shopLevels), Number(state.timeLeft ?? 0) + 1);
  }
  return { ok: true, employee, cost };
}

/** 解雇雇员：补偿 1 天工资；当天不影响已用时辰，次日生效 */
export function fireEmployee(state, employeeId) {
  const employees = Array.isArray(state.employees) ? state.employees : [];
  const employee = employees.find((item) => item.id === employeeId);
  if (!employee) return { ok: false, reason: "没有这名雇员" };

  const severance = Math.max(0, Number(employee.wage ?? 0));
  if (state.money < severance) return { ok: false, reason: `解雇补偿不足，需 ${severance}` };

  state.money -= severance;
  state.employees = employees.filter((item) => item.id !== employeeId);
  detachEmployee(state, employeeId);
  return { ok: true, name: employee.name, severance };
}

/** 伙计只代接低阶、低预算顾客，避免高价值客被自动贱卖 */
export function canAutoServe(customer, budgetCap = RULES.autoServeBudgetCap) {
  const budget = Number(customer?.budget ?? 0);
  const cap = Math.max(0, Number(budgetCap ?? RULES.autoServeBudgetCap));
  return customer?.realm_tier === "qi" && budget > 0 && budget <= cap;
}

/**
 * 伙计代接一位顾客：市价 ×（95% + 售卖加成）卖 1 件，不走议价、不涨声望。
 * 没有可用伙计/货/预算时返回 null，由调用方判定顾客流失。
 */
function autoServeCustomer(state, customer, goodsList) {
  const employees = Array.isArray(state.employees) ? state.employees : [];
  const clerk = employees.find(
    (item) => item.role === "clerk" && Number(item.servedToday ?? 0) < Number(item.auto_serve_limit ?? 1),
  );
  const budgetCap = RULES.autoServeBudgetCap + employeeSalesTotal(state) * 40;
  if (!clerk || !canAutoServe(customer, budgetCap)) return null;

  const budget = Number(customer.budget ?? 0);
  const priceFactor = Math.min(
    1,
    RULES.autoServePriceFactor
      + Math.max(0, Number(clerk.sales ?? 0)) * 0.01
      + employeeTraitValue(clerk, "auto_serve_price"),
  );
  const candidates = [];
  for (const goods of goodsList) {
    if (!isAvailable(state, goods)) continue;
    if (!wants(customer, goods)) continue;
    if (stockOf(state, goods.id) <= 0) continue;
    if (Number(state.suspect?.[goods.id] ?? 0) > 0) continue; // 嫌疑货不走代接，避免绕过赝品风险
    const price = Math.max(1, Math.round(marketPrice(goods, state.day, state.seed) * priceFactor));
    if (price > budget) continue;
    candidates.push({ goods, price });
  }
  if (candidates.length === 0) return null;

  candidates.sort((a, b) => Number(b.goods.base_price ?? 0) - Number(a.goods.base_price ?? 0));
  const pick = candidates[0];
  recordDeal(state, pick.goods, pick.price);
  clerk.servedToday = Number(clerk.servedToday ?? 0) + 1;
  addEmployeeExp(clerk, 1);
  state.today.autoServed = Number(state.today.autoServed ?? 0) + 1;
  state.totals.autoServed = Number(state.totals.autoServed ?? 0) + 1;
  return { clerk, goods: pick.goods, price: pick.price };
}

/** 每过 1 个时辰，队列里等待的顾客耐心 -1；归零时伙计尝试代接，否则离开 */
export function tickQueue(state, queue, goodsList) {
  const remaining = [];
  let served = 0;
  let left = 0;

  for (const customer of Array.isArray(queue) ? queue : []) {
    customer.waitLeft = Math.max(0, Math.floor(Number(customer.waitLeft ?? 0)) - 1);
    if (customer.waitLeft > 0) {
      remaining.push(customer);
      continue;
    }
    if (autoServeCustomer(state, customer, goodsList)) {
      served += 1;
    } else {
      left += 1;
      state.today.left = Number(state.today.left ?? 0) + 1;
      state.totals.left = Number(state.totals.left ?? 0) + 1;
    }
  }

  return { queue: remaining, served, left };
}

/** 收店时处理还没接待的顾客：伙计能代接的代接，剩下的直接离开（不扣声望） */
export function closeQueue(state, queue, goodsList) {
  let served = 0;
  let left = 0;

  for (const customer of Array.isArray(queue) ? queue : []) {
    if (autoServeCustomer(state, customer, goodsList)) {
      served += 1;
    } else {
      left += 1;
      state.today.left = Number(state.today.left ?? 0) + 1;
      state.totals.left = Number(state.totals.left ?? 0) + 1;
    }
  }

  return { served, left };
}

/** 消耗 1 个时辰：排队顾客等待 -1，可能被伙计代接或离开 */
export function advanceTime(state, queue, goodsList) {
  const list = Array.isArray(queue) ? queue : [];
  const left = Number(state.timeLeft ?? 0);
  if (!Number.isFinite(left) || left <= 0) {
    return { ok: false, queue: list, served: 0, left: 0 };
  }
  state.timeLeft = Math.max(0, left - 1);
  const result = tickQueue(state, queue, goodsList);
  return { ok: true, ...result };
}

// ────────────────────────── 炼丹 / 炼器 ──────────────────────────

function ensureProduction(state) {
  if (!state.production || typeof state.production !== "object") state.production = {};
  for (const id of ["alchemy", "forge"]) {
    const prod = state.production[id];
    if (!prod || typeof prod !== "object") {
      state.production[id] = { level: 0, queue: [], employeeId: null };
    } else {
      prod.level = Math.max(0, Math.floor(Number(prod.level ?? 0)));
      prod.queue = Array.isArray(prod.queue) ? prod.queue : [];
      prod.employeeId = prod.employeeId ?? null;
    }
  }
  state.craftSeq = Math.max(0, Math.floor(Number(state.craftSeq ?? 0)));
  return state.production;
}

function detachEmployee(state, employeeId) {
  if (!state.production || typeof state.production !== "object") return;
  for (const id of Object.keys(state.production)) {
    if (state.production[id]?.employeeId === employeeId) state.production[id].employeeId = null;
  }
}

export function buildingDef(buildings, buildingId) {
  return (Array.isArray(buildings) ? buildings : []).find((item) => item.id === buildingId) ?? null;
}

export function buildingLevelInfo(state, buildingId, buildings) {
  const def = buildingDef(buildings, buildingId);
  const level = Number(state.production?.[buildingId]?.level ?? 0);
  return (def?.levels ?? []).find((item) => Number(item.level) === level) ?? null;
}

export function buildingSlots(state, buildingId, buildings) {
  return Math.max(0, Number(buildingLevelInfo(state, buildingId, buildings)?.slots ?? 0));
}

export function nextBuildingLevel(state, buildingId, buildings) {
  const def = buildingDef(buildings, buildingId);
  const current = Number(state.production?.[buildingId]?.level ?? 0);
  return (def?.levels ?? []).find((item) => Number(item.level) === current + 1) ?? null;
}

/** 建造/升级炼丹房或炼器房 */
export function buildCrafting(state, buildingId, buildings) {
  const prod = ensureProduction(state);
  const def = buildingDef(buildings, buildingId);
  if (!def) return { ok: false, reason: "没有这个建筑" };

  const next = nextBuildingLevel(state, buildingId, buildings);
  if (!next) return { ok: false, reason: "已经是最高等级" };
  if (Number(state.shopLevel) < Number(next.shop_level ?? 1)) {
    return { ok: false, reason: `需铺子 Lv.${next.shop_level}` };
  }
  const cost = Math.max(0, Number(next.cost ?? 0));
  if (state.money < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };

  state.money -= cost;
  prod[buildingId].level = Number(next.level);
  return { ok: true, level: next, cost };
}

export function craftEmployee(state, buildingId) {
  const employeeId = state.production?.[buildingId]?.employeeId;
  return (Array.isArray(state.employees) ? state.employees : []).find((item) => item.id === employeeId) ?? null;
}

/** 把炼丹师/炼器师分配到对应建筑 */
export function assignEmployee(state, employeeId, buildingId, buildings) {
  const prod = ensureProduction(state);
  const employee = (Array.isArray(state.employees) ? state.employees : []).find((item) => item.id === employeeId);
  if (!employee) return { ok: false, reason: "没有这名雇员" };
  const def = buildingDef(buildings, buildingId);
  if (!def) return { ok: false, reason: "没有这个建筑" };
  if (Number(prod[buildingId]?.level ?? 0) <= 0) return { ok: false, reason: "先建造建筑" };
  if (employee.role !== def.role) return { ok: false, reason: "岗位不符" };

  detachEmployee(state, employeeId);
  prod[buildingId].employeeId = employeeId;
  return { ok: true, employee, buildingId };
}

export function unassignEmployee(state, buildingId) {
  const prod = ensureProduction(state);
  if (!prod[buildingId]) return { ok: false, reason: "没有这个建筑" };
  prod[buildingId].employeeId = null;
  return { ok: true, buildingId };
}

export function craftSlotsUsed(state, buildingId) {
  return Array.isArray(state.production?.[buildingId]?.queue) ? state.production[buildingId].queue.length : 0;
}

export function craftSuccessChance(recipe, employee, buildingId = "") {
  const craft = Math.max(0, Number(employee?.craft ?? employee?.skill ?? 0));
  const building = String(buildingId || recipe?.building || "");
  let chance = Number(recipe?.success ?? 0) + craft * 0.025;
  chance += employeeTraitValue(employee, "craft_success");
  if (building === "alchemy") chance += employeeTraitValue(employee, "alchemy_success");
  if (building === "forge") chance += employeeTraitValue(employee, "forge_success");
  const capped = Math.min(0.98, chance);
  return clamp(Math.max(capped, Number(recipe?.success ?? 0)), 0, 1);
}

export function craftExtraOutputChance(employee) {
  return clamp(Math.max(0, Number(employee?.craft ?? employee?.skill ?? 0)) * 0.035, 0, 0.2);
}

/** 开工前检查：建筑等级、槽位、材料、工资、产出货品 */
export function canStartRecipe(state, recipe, goodsList, buildings) {
  if (!recipe || !recipe.building) return { ok: false, reason: "配方无效" };
  const prod = state.production?.[recipe.building];
  if (!prod || Number(prod.level ?? 0) < Number(recipe.level ?? 1)) {
    return { ok: false, reason: `需${buildingDef(buildings, recipe.building)?.name ?? "建筑"} Lv.${recipe.level}` };
  }
  if (craftSlotsUsed(state, recipe.building) >= buildingSlots(state, recipe.building, buildings)) {
    return { ok: false, reason: "生产槽已满" };
  }
  if (!goodsList.find((goods) => goods.id === recipe.output)) return { ok: false, reason: "产出货品不存在" };
  for (const [goodsId, count] of Object.entries(recipe.inputs ?? {})) {
    if (stockOf(state, goodsId) < Math.max(0, Number(count ?? 0))) {
      const goods = goodsList.find((item) => item.id === goodsId);
      return { ok: false, reason: `材料不足：${goods?.name ?? goodsId}` };
    }
  }
  const wage = Math.max(0, Number(recipe.wage ?? 0));
  if (state.money < wage) return { ok: false, reason: `灵石不足，需 ${wage}` };
  return { ok: true };
}

export function startRecipe(state, recipe, goodsList, buildings) {
  const check = canStartRecipe(state, recipe, goodsList, buildings);
  if (!check.ok) return check;

  const prod = ensureProduction(state);
  const buildingId = recipe.building;
  for (const [goodsId, count] of Object.entries(recipe.inputs ?? {})) {
    state.inventory[goodsId] = Math.max(0, stockOf(state, goodsId) - Math.max(0, Number(count ?? 0)));
  }
  const wage = Math.max(0, Number(recipe.wage ?? 0));
  state.money -= wage;

  state.craftSeq = Number(state.craftSeq ?? 0) + 1;
  const job = {
    uid: `${buildingId}-${state.craftSeq}`,
    recipeId: recipe.id,
    daysLeft: Math.max(1, Math.floor(Number(recipe.days ?? 1))),
    employeeId: prod[buildingId].employeeId ?? null,
  };
  prod[buildingId].queue.push(job);
  return { ok: true, job, wage, buildingId };
}

/** 日结推进生产：按配方成功率出炉，失败损失材料；产出受库存上限约束 */
export function advanceProduction(state, goodsList, shopLevels, recipes, buildings) {
  const results = [];
  const prod = ensureProduction(state);

  for (const buildingId of ["alchemy", "forge"]) {
    const building = prod[buildingId];
    if (!building || Number(building.level ?? 0) <= 0) continue;
    const def = buildingDef(buildings, buildingId);
    const remaining = [];

    for (const job of building.queue) {
      job.daysLeft = Math.max(0, Number(job.daysLeft ?? 0) - 1);
      if (job.daysLeft > 0) {
        remaining.push(job);
        continue;
      }

      const recipe = (Array.isArray(recipes) ? recipes : []).find((item) => item.id === job.recipeId);
      if (!recipe) {
        results.push({ ok: false, building: def?.name ?? buildingId, name: "未知配方", reason: "配方丢失" });
        continue;
      }

      const employee = (Array.isArray(state.employees) ? state.employees : []).find(
        (item) => item.id === job.employeeId,
      );
      const chance = craftSuccessChance(recipe, employee, buildingId);
      const rng = createRng(`craft|${buildingId}|${job.uid}|${state.day}|${state.seed}`);

      if (rng() < chance) {
        const bonus = rng() < craftExtraOutputChance(employee) ? 1 : 0;
        const want = Math.max(1, Math.floor(Number(recipe.output_count ?? 1))) + bonus;
        const cap = capFor(state, shopLevels);
        const before = Math.min(cap, stockOf(state, recipe.output));
        const after = Math.min(cap, before + want);
        const gained = Math.max(0, after - before);
        state.inventory[recipe.output] = after;
        state.totals.crafted = Number(state.totals.crafted ?? 0) + gained;
        state.today.crafted = Number(state.today.crafted ?? 0) + gained;
        if (employee) addEmployeeExp(employee, 2);
        const outputGoods = goodsList.find((goods) => goods.id === recipe.output);
        results.push({
          ok: true,
          building: def?.name ?? buildingId,
          name: recipe.name ?? outputGoods?.name ?? recipe.id,
          output: outputGoods?.name ?? recipe.output,
          count: gained,
          overflow: Math.max(0, want - gained),
        });
      } else {
        results.push({
          ok: false,
          building: def?.name ?? buildingId,
          name: recipe.name ?? recipe.id,
          reason: "炸炉/炼废，材料没了",
        });
      }
    }

    building.queue = remaining;
  }

  return results;
}

// ────────────────────────── 宗门 / 税赋 ──────────────────────────

function sanitizeSupportOffer(raw) {
  if (!raw || typeof raw !== "object" || !raw.goodsId) return null;
  return {
    goodsId: String(raw.goodsId).slice(0, 64),
    price: Math.max(1, Math.floor(Number(raw.price ?? 1))),
  };
}

function ensureSect(state) {
  if (!state.sect || typeof state.sect !== "object") state.sect = {};
  const sect = state.sect;
  sect.id = String(sect.id ?? "sect_taixu");
  sect.favor = clamp(Math.floor(Number(sect.favor ?? 0)), 0, 100);
  sect.debt = Math.max(0, Math.floor(Number(sect.debt ?? 0)));
  sect.debtMonths = Math.max(0, Math.floor(Number(sect.debtMonths ?? 0)));
  sect.nextTaxDay = Math.max(1, Math.floor(Number(sect.nextTaxDay ?? 30)));
  sect.monthRevenue = Math.max(0, Math.floor(Number(sect.monthRevenue ?? 0)));
  sect.switched = Boolean(sect.switched);
  sect.supportOffer = sanitizeSupportOffer(sect.supportOffer);
  return sect;
}

export function sectInfo(state, sects) {
  const list = Array.isArray(sects) ? sects : [];
  const sect = ensureSect(state);
  return list.find((item) => item.id === sect.id) ?? list[0] ?? {
    id: "sect_taixu",
    name: "太虚宗",
    tax_rate: 0.05,
    base_tax: 100,
    exempt_realm_index: 11,
    support_realm_index: 12,
    support_goods: [],
    protect: 0,
  };
}

export function sectSupportLocked(state) {
  return ensureSect(state).debtMonths >= 2;
}

export function sectTaxPreview(state, sects) {
  const sect = ensureSect(state);
  const info = sectInfo(state, sects);
  const exempt = Number(state.realmIndex ?? 0) >= Number(info.exempt_realm_index ?? 99);
  const base = Math.max(0, Number(info.base_tax ?? 0)) + Number(state.shopLevel ?? 1) * 100;
  const revenue = Number(sect.monthRevenue ?? 0) + Math.max(0, Number(state.today?.revenue ?? 0));
  const tax = exempt ? 0 : Math.max(base, Math.floor(revenue * Number(info.tax_rate ?? 0)));
  return {
    sect: info,
    exempt,
    base,
    revenue,
    tax,
    due: tax + Number(sect.debt ?? 0),
    debt: Number(sect.debt ?? 0),
    daysLeft: Math.max(0, Number(sect.nextTaxDay ?? 30) - Number(state.day ?? 1)),
    supportLocked: sectSupportLocked(state),
    supportOffer: sect.supportOffer,
  };
}

function refreshSectSupport(state, goodsList, sects) {
  const sect = ensureSect(state);
  const info = sectInfo(state, sects);
  if (Number(state.realmIndex ?? 0) < Number(info.support_realm_index ?? 99) || sect.debtMonths >= 2) {
    sect.supportOffer = null;
    return null;
  }
  const pool = (info.support_goods ?? []).filter((goodsId) => goodsList.some((goods) => goods.id === goodsId));
  if (pool.length === 0) {
    sect.supportOffer = null;
    return null;
  }
  const rng = createRng(`sect_support|${state.day}|${state.seed}`);
  const goodsId = pool[Math.floor(rng() * pool.length)];
  const goods = goodsList.find((item) => item.id === goodsId);
  const price = Math.max(1, Math.round(Number(goods?.base_price ?? 1) * RULES.sectSupportDiscount));
  sect.supportOffer = { goodsId, price };
  return sect.supportOffer;
}

/** 日结时结算宗门税：满 30 天一次；修为达标豁免；付不起转欠税 */
function settleSectTax(state, goodsList, sects) {
  const result = { tax: 0, taxPaid: 0, taxDebt: 0, taxExempt: false, supportOffer: false };
  if (!Array.isArray(sects) || sects.length === 0) return result;

  const sect = ensureSect(state);
  const info = sectInfo(state, sects);
  sect.monthRevenue = Math.max(0, Number(sect.monthRevenue ?? 0)) + Math.max(0, Number(state.today?.revenue ?? 0));

  if (Number(state.day ?? 1) < Number(sect.nextTaxDay ?? 30)) return result;

  const exempt = Number(state.realmIndex ?? 0) >= Number(info.exempt_realm_index ?? 99);
  if (exempt) {
    sect.debt = 0;
    sect.debtMonths = 0;
    sect.favor = clamp(sect.favor + 5, 0, 100);
    result.taxExempt = true;
  } else {
    const taxModifier = Math.max(0.1, Number(state.region?.taxModifier ?? 1));
    const base = (Math.max(0, Number(info.base_tax ?? 0)) + Number(state.shopLevel ?? 1) * 100) * taxModifier;
    const tax = Math.max(base, Math.floor(sect.monthRevenue * Number(info.tax_rate ?? 0) * taxModifier));
    const totalDue = tax + Number(sect.debt ?? 0);
    const paid = Math.min(state.money, totalDue);
    state.money -= paid;
    const remaining = Math.max(0, totalDue - paid);

    result.tax = totalDue;
    result.taxPaid = paid;
    result.taxDebt = remaining;
    state.totals.tax = Number(state.totals.tax ?? 0) + paid;

    if (remaining <= 0) {
      sect.debt = 0;
      sect.debtMonths = 0;
      sect.favor = clamp(sect.favor + 5, 0, 100);
    } else {
      sect.debt = remaining;
      sect.debtMonths = Number(sect.debtMonths ?? 0) + 1;
      sect.favor = clamp(sect.favor - 20, 0, 100);
      state.reputation = clamp(state.reputation - 5, -100, 100);
    }
  }

  sect.monthRevenue = 0;
  sect.nextTaxDay = Number(sect.nextTaxDay ?? 30) + 30;
  result.supportOffer = Boolean(refreshSectSupport(state, goodsList, sects));
  return result;
}

/** 改投宗门：Lv.2 起、一次、扣灵石、重置好感与税期 */
export function switchSect(state, sectId, sects) {
  const list = Array.isArray(sects) ? sects : [];
  const sect = ensureSect(state);
  const target = list.find((item) => item.id === sectId);
  if (!target) return { ok: false, reason: "没有这个宗门" };
  if (sect.switched) return { ok: false, reason: "只能改投一次" };
  if (Number(state.shopLevel) < 2) return { ok: false, reason: "需铺子 Lv.2" };
  if (target.id === sect.id) return { ok: false, reason: "已经是本宗" };

  const cost = RULES.sectSwitchCost;
  if (state.money < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };

  state.money -= cost;
  sect.id = target.id;
  sect.favor = 0;
  sect.debt = 0;
  sect.debtMonths = 0;
  sect.nextTaxDay = Number(state.day ?? 1) + 30;
  sect.monthRevenue = 0;
  sect.switched = true;
  sect.supportOffer = null;
  return { ok: true, sect: target, cost };
}

export function buySectSupport(state, goodsList, shopLevels, sects) {
  const sect = ensureSect(state);
  const offer = sanitizeSupportOffer(sect.supportOffer);
  if (!offer) return { ok: false, reason: "暂无宗门供货" };
  if (sect.debtMonths >= 2) return { ok: false, reason: "欠税未清，宗门支持已停" };

  const goods = goodsList.find((item) => item.id === offer.goodsId);
  if (!goods) return { ok: false, reason: "供货已下架" };
  const cap = capFor(state, shopLevels);
  if (stockOf(state, offer.goodsId) >= cap) return { ok: false, reason: "库存已满" };
  if (state.money < offer.price) return { ok: false, reason: `灵石不足，需 ${offer.price}` };

  state.money -= offer.price;
  addStock(state, offer.goodsId, 1);
  sect.favor = clamp(sect.favor + 2, 0, 100);
  sect.supportOffer = null;
  return { ok: true, goods, price: offer.price };
}

export function paySectDebt(state) {
  const sect = ensureSect(state);
  if (sect.debt <= 0) return { ok: false, reason: "没有欠税" };
  const paid = Math.min(state.money, sect.debt);
  state.money -= paid;
  sect.debt -= paid;
  if (sect.debt <= 0) {
    sect.debt = 0;
    sect.debtMonths = 0;
    sect.favor = clamp(sect.favor + 2, 0, 100);
  }
  return { ok: true, paid, debt: sect.debt };
}

// ────────────────────────── 骚扰事件 ──────────────────────────

function ensureEvents(state) {
  if (!state.events || typeof state.events !== "object") state.events = { pending: [], history: [] };
  state.events.pending = Array.isArray(state.events.pending) ? state.events.pending : [];
  state.events.history = Array.isArray(state.events.history) ? state.events.history : [];
  return state.events;
}

export function eventChanceFactor(state) {
  const raw = 1 - Number(state.realmIndex ?? 0) * RULES.eventRealmReduction;
  return clamp(raw, 1 - RULES.eventMaxReduction, 1);
}

export function dailyEventChance(state) {
  const level = Number(state.shopLevel ?? 1);
  const base = RULES.eventBaseChance + level * RULES.eventChancePerLevel;
  const risk = Math.max(0.1, Number(state.region?.risk ?? 1));
  const chance = clamp(base * eventChanceFactor(state) * risk, 0, 0.9);
  // 气运悟性降低事件概率（M14-2）。
  const reduction = insightBonus(state, "event_reduction");
  return clamp(chance * (1 - reduction), 0, 0.9);
}

// ────────────────────────── 悟性（M14-2）──────────────────────────

/** 某类悟性加成的累计效果。insights 为数据表；缺省时视为无加成。 */
export function insightBonus(state, effectType, insights = null) {
  const table = Array.isArray(insights) ? insights : (state?.insightTable ?? []);
  const allocated = state?.insight?.allocated ?? {};
  let total = 0;
  for (const row of table) {
    const effect = row?.effect ?? {};
    if (String(effect.type ?? "") !== effectType) continue;
    const points = Math.max(0, Number(allocated[row.id] ?? 0));
    total += points * Number(effect.per_point ?? 0);
  }
  return total;
}

export function defenseScore(state, sects) {
  const info = sectInfo(state, sects);
  const protect = sectSupportLocked(state) ? 0 : Math.round(Number(info.protect ?? 0) * 100);
  return (
    Number(state.realmIndex ?? 0) * 2 +
    Math.floor(Number(state.reputation ?? 0) / 10) +
    guardCount(state) * RULES.eventGuardDefense +
    guardTraitDefense(state) +
    guardLevelDefense(state) +
    protect
  );
}

function guardTraitDefense(state) {
  return (Array.isArray(state.employees) ? state.employees : [])
    .filter((item) => item.role === "guard")
    .reduce((sum, item) => sum + employeeTraitValue(item, "guard_defense"), 0);
}

export function eventPayCost(state, event) {
  const level = Number(state.shopLevel ?? 1);
  const base = Number(event?.pay_cost_base ?? 100) + Number(event?.pay_cost_per_level ?? 0) * level;
  if (event?.type === "poach" && event.targetEmployeeId) {
    const employee = (Array.isArray(state.employees) ? state.employees : []).find(
      (item) => item.id === event.targetEmployeeId,
    );
    if (employee) return Math.max(base, Math.floor(Number(employee.wage ?? 0) * 5));
  }
  return base;
}

function eventDifficulty(state, event) {
  return RULES.eventDifficultyBase + Number(event?.severity ?? 1) * 3 + Number(state.shopLevel ?? 1) * 2;
}

/** 每天开门掷 0~2 个骚扰事件；高修为降低触发率 */
export function rollDailyEvents(state, eventTemplates, shopLevels, sects) {
  const box = ensureEvents(state);
  if (box.pending.length > 0) return box.pending;

  const level = Number(state.shopLevel ?? 1);
  const chance = dailyEventChance(state);
  const rng = createRng(`events|${state.day}|${state.seed}`);
  if (rng() >= chance) return [];

  const count = rng() < RULES.eventSecondChance ? 2 : 1;
  const factionId = state.faction?.id ?? "";
  const pool = (Array.isArray(eventTemplates) ? eventTemplates : []).filter(
    (item) => Number(item.min_shop_level ?? 1) <= level,
  ).filter(
    (item) => item.target !== "employee" || (Array.isArray(state.employees) && state.employees.length > 0),
  ).filter(
    // 势力专属事件只在对应道途出现；缺字段 = 通用（M13-4-4）。
    (item) => factionAllows(item, factionId),
  );
  if (pool.length === 0) return [];

  const totalWeight = pool.reduce((sum, item) => sum + Math.max(0, Number(item.weight ?? 1)), 0);
  const pending = [];
  for (let i = 0; i < count; i += 1) {
    let roll = rng() * totalWeight;
    let template = pool[pool.length - 1];
    for (const item of pool) {
      roll -= Math.max(0, Number(item.weight ?? 1));
      if (roll <= 0) {
        template = item;
        break;
      }
    }

    const event = {
      uid: `evt-${state.day}-${i}`,
      eventId: template.id,
      type: template.type,
      title: template.title,
      desc: template.desc,
      severity: template.severity,
      pay_cost_base: template.pay_cost_base,
      pay_cost_per_level: template.pay_cost_per_level,
      money_loss_base: template.money_loss_base,
      money_loss_per_level: template.money_loss_per_level,
      rep_loss_base: template.rep_loss_base,
      rep_loss_per_level: template.rep_loss_per_level,
      targetEmployeeId: null,
    };
    if (template.target === "employee" && state.employees.length > 0) {
      const target = state.employees[Math.floor(rng() * state.employees.length)];
      event.targetEmployeeId = target.id;
    }
    pending.push(event);
  }

  box.pending = pending;
  return pending;
}

function applyEventLoss(state, event, sects, shopLevels) {
  const level = Number(state.shopLevel ?? 1);
  const factor = eventChanceFactor(state);
  const detail = {};

  if (event.type === "rumor") {
    const loss = Math.max(1, Math.round(
      (Number(event.rep_loss_base ?? 0) + Number(event.rep_loss_per_level ?? 0) * level) * factor,
    ));
    state.reputation = clamp(state.reputation - loss, -100, 100);
    detail.repLoss = loss;
  } else if (event.type === "pricewar" || event.type === "extort") {
    const loss = Math.max(1, Math.round(
      (Number(event.money_loss_base ?? 0) + Number(event.money_loss_per_level ?? 0) * level) * factor,
    ));
    const paid = Math.min(state.money, loss);
    state.money -= paid;
    detail.moneyLoss = paid;
    if (event.type === "extort") {
      state.reputation = clamp(state.reputation - 2, -100, 100);
      detail.repLoss = 2;
    }
  } else if (event.type === "poach" && event.targetEmployeeId) {
    const employee = (Array.isArray(state.employees) ? state.employees : []).find(
      (item) => item.id === event.targetEmployeeId,
    );
    if (employee) {
      state.employees = state.employees.filter((item) => item.id !== employee.id);
      detachEmployee(state, employee.id);
      detail.employeeLeft = employee.name;
    }
  }

  return detail;
}

/** 处理一个待办事件：pay / stand / guard / sect */
export function resolveEvent(state, eventUid, choice, sects, shopLevels) {
  const box = ensureEvents(state);
  const event = box.pending.find((item) => item.uid === eventUid);
  if (!event) return { ok: false, reason: "这件事已经处理过了" };

  const level = Number(state.shopLevel ?? 1);
  let outcome = "";
  let detail = {};

  if (choice === "pay") {
    const cost = eventPayCost(state, event);
    if (state.money < cost) return { ok: false, reason: `灵石不足，需 ${cost}` };
    state.money -= cost;
    outcome = "paid";
    detail = { moneyPaid: cost };
  } else if (choice === "sect") {
    if (sectSupportLocked(state)) return { ok: false, reason: "欠税未清，宗门不出面" };
    const sect = ensureSect(state);
    if (sect.favor < RULES.eventSectFavorCost) {
      return { ok: false, reason: `好感不足，需 ${RULES.eventSectFavorCost}` };
    }
    sect.favor -= RULES.eventSectFavorCost;
    outcome = "sect";
    detail = { favorCost: RULES.eventSectFavorCost };
  } else if (choice === "stand" || choice === "guard") {
    if (choice === "guard" && guardCount(state) <= 0) {
      return { ok: false, reason: "没有护卫" };
    }
    const score = defenseScore(state, sects) + (choice === "guard" ? RULES.eventGuardBonus : 0);
    const difficulty = eventDifficulty(state, event);
    const rng = createRng(`event_resolve|${event.uid}|${choice}|${state.seed}`);
    const success = score + rng() * 10 >= difficulty;
    if (success) {
      state.reputation = clamp(state.reputation + 2, -100, 100);
      outcome = choice === "guard" ? "guarded" : "stood";
      detail = { score, difficulty };
      const guard = (Array.isArray(state.employees) ? state.employees : []).find((item) => item.role === "guard");
      if (guard) addEmployeeExp(guard, 2);
    } else {
      detail = { ...applyEventLoss(state, event, sects, shopLevels), score, difficulty };
      outcome = "failed";
    }
  } else {
    return { ok: false, reason: "未知处理方式" };
  }

  box.pending = box.pending.filter((item) => item.uid !== eventUid);
  box.history.push({
    day: state.day,
    eventId: event.eventId,
    title: event.title,
    choice,
    outcome,
    detail,
  });
  box.history = box.history.slice(-50);
  state.today.eventsHandled = Number(state.today.eventsHandled ?? 0) + 1;

  return { ok: true, outcome, detail, event };
}

// ────────────────────────── 拍卖 / 委托 / 寄卖 ──────────────────────────

function ensureMarket(state) {
  if (!state.auction || typeof state.auction !== "object") state.auction = { nextDay: 30, lots: [] };
  state.auction.lots = Array.isArray(state.auction.lots) ? state.auction.lots : [];
  state.auction.nextDay = Math.max(1, Math.floor(Number(state.auction.nextDay ?? 30)));
  if (!Array.isArray(state.consignments)) state.consignments = [];
  if (!state.commissions || typeof state.commissions !== "object") {
    state.commissions = { nextDay: 30, available: [], active: [] };
  }
  state.commissions.available = Array.isArray(state.commissions.available) ? state.commissions.available : [];
  state.commissions.active = Array.isArray(state.commissions.active) ? state.commissions.active : [];
  state.commissions.nextDay = Math.max(1, Math.floor(Number(state.commissions.nextDay ?? 30)));
  return state;
}

function pickWeightedUnique(pool, count, rng) {
  const picks = [];
  const used = new Set();
  for (let i = 0; i < count; i += 1) {
    const available = pool.filter((item) => !used.has(item.id));
    if (available.length === 0) break;
    const total = available.reduce((sum, item) => sum + Math.max(1, Number(item.weight ?? 1)), 0);
    let roll = rng() * total;
    let picked = available[available.length - 1];
    for (const item of available) {
      roll -= Math.max(1, Number(item.weight ?? 1));
      if (roll <= 0) {
        picked = item;
        break;
      }
    }
    used.add(picked.id);
    picks.push(picked);
  }
  return picks;
}

/** 月度拍卖：Lv.4 起，每次生成 3 件拍品 */
export function refreshAuctions(state, auctionPool, goodsList, shopLevels) {
  const market = ensureMarket(state);
  if (Number(state.shopLevel) < RULES.auctionUnlockLevel) {
    market.auction.lots = [];
    return [];
  }
  if (Number(state.day) < Number(market.auction.nextDay)) return market.auction.lots;

  const level = Number(state.shopLevel);
  const pool = (Array.isArray(auctionPool) ? auctionPool : []).filter(
    (item) => Number(item.min_shop_level ?? 1) <= level && goodsList.some((goods) => goods.id === item.goodsId && isAvailable(state, goods)),
  );
  const rng = createRng(`auction|${state.day}|${state.seed}`);
  const picks = pickWeightedUnique(pool, RULES.auctionLots, rng);
  const lots = picks.map((pick, index) => {
    const goods = goodsList.find((item) => item.id === pick.goodsId);
    const basePrice = marketPrice(goods, state.day, state.seed);
    const startPrice = Math.max(1, Math.round(basePrice * RULES.auctionStartFactor));
    return {
      uid: `lot-${state.day}-${index}`,
      goodsId: pick.goodsId,
      startPrice,
      currentBid: startPrice,
      rivalCap: Math.round(basePrice * (RULES.auctionRivalMin + rng() * RULES.auctionRivalRange)),
      roundsLeft: 3,
      status: "open",
      winner: null,
      total: 0,
    };
  });

  market.auction.lots = lots;
  market.auction.nextDay = Number(state.day) + RULES.auctionInterval;
  return lots;
}

/** 出价：高出对手上限即落槌；否则对手跟上，3 轮后对手赢 */
export function auctionBid(state, index, goodsList, shopLevels) {
  const market = ensureMarket(state);
  const lot = market.auction.lots[index];
  if (!lot || lot.status !== "open") return { ok: false, reason: "这件拍品已经结束" };

  const bid = Math.max(Number(lot.currentBid) + 1, Math.round(Number(lot.currentBid) * (1 + RULES.auctionBidStep)));
  const total = Math.round(bid * (1 + RULES.auctionBuyerPremium));
  if (state.money < total) return { ok: false, reason: `灵石不足，需 ${total}` };

  if (bid > Number(lot.rivalCap)) {
    const cap = capFor(state, shopLevels);
    if (stockOf(state, lot.goodsId) >= cap) return { ok: false, reason: "库存已满，吃不下这件拍品" };
    state.money -= total;
    state.totals.auctionSpend = Number(state.totals.auctionSpend ?? 0) + total;
    state.totals.auctionWins = Number(state.totals.auctionWins ?? 0) + 1;
    addStock(state, lot.goodsId, 1);
    lot.currentBid = bid;
    lot.total = total;
    lot.status = "won";
    lot.winner = "player";
    return { ok: true, won: true, bid, total };
  }

  lot.currentBid = bid;
  lot.roundsLeft = Math.max(0, Number(lot.roundsLeft) - 1);
  lot.winner = "npc";
  if (lot.roundsLeft <= 0) {
    lot.status = "lost";
    return { ok: true, won: false, bid, total: 0 };
  }
  return { ok: true, won: false, bid, total: 0, roundsLeft: lot.roundsLeft };
}

/** 月度委托：Lv.2 起，每次生成 2 个。goodsList 用于校验所需货品在当前道途可得。 */
export function refreshCommissions(state, commissionTemplates, shopLevels, goodsList = []) {
  const market = ensureMarket(state);
  if (Number(state.day) < Number(market.commissions.nextDay)) return market.commissions.available;

  const level = Number(state.shopLevel);
  const pool = (Array.isArray(commissionTemplates) ? commissionTemplates : []).filter(
    (item) => Number(item.min_shop_level ?? 1) <= level,
  ).filter(
    // 与 GDScript 侧一致：所需货品必须当前道途可得（含势力专属过滤）。
    // goodsList 为空时跳过该检查，保持旧调用兼容。
    (item) => {
      if (!Array.isArray(goodsList) || goodsList.length === 0) return true;
      return Object.keys(item.need ?? {}).every((goodsId) => {
        const goods = goodsList.find((entry) => entry.id === goodsId);
        return Boolean(goods) && isAvailable(state, goods);
      });
    },
  );
  const rng = createRng(`commission|${state.day}|${state.seed}`);
  const picks = pickWeightedUnique(pool, RULES.commissionOffers, rng);
  market.commissions.available = picks.map((template, index) => ({
    uid: `comm-${state.day}-${index}`,
    commissionId: template.id,
    title: template.title,
    need: { ...(template.need ?? {}) },
    daysLeft: Math.max(1, Number(template.days ?? 7)),
    reward: Math.max(0, Number(template.reward ?? 0)),
    favor: Math.max(0, Number(template.favor ?? 0)),
    penaltyFavor: Math.max(0, Number(template.penalty_favor ?? 0)),
    penaltyRep: Math.max(0, Number(template.penalty_rep ?? 0)),
    status: "open",
  }));
  market.commissions.nextDay = Number(state.day) + RULES.commissionInterval;
  return market.commissions.available;
}

export function acceptCommission(state, uid) {
  const market = ensureMarket(state);
  const index = market.commissions.available.findIndex((item) => item.uid === uid);
  if (index < 0) return { ok: false, reason: "没有这个委托" };
  const [offer] = market.commissions.available.splice(index, 1);
  offer.status = "active";
  market.commissions.active.push(offer);
  return { ok: true, commission: offer };
}

export function deliverCommission(state, uid, goodsList, sects) {
  const market = ensureMarket(state);
  const commission = market.commissions.active.find((item) => item.uid === uid);
  if (!commission) return { ok: false, reason: "没有这个进行中的委托" };

  for (const [goodsId, count] of Object.entries(commission.need ?? {})) {
    if (stockOf(state, goodsId) < Number(count)) {
      const goods = goodsList.find((item) => item.id === goodsId);
      return { ok: false, reason: `货物不足：${goods?.name ?? goodsId}` };
    }
  }
  for (const [goodsId, count] of Object.entries(commission.need ?? {})) {
    state.inventory[goodsId] = Math.max(0, stockOf(state, goodsId) - Number(count));
  }
  state.money += Number(commission.reward ?? 0);
  state.totals.commissionReward = Number(state.totals.commissionReward ?? 0) + Number(commission.reward ?? 0);
  const sect = ensureSect(state);
  sect.favor = clamp(sect.favor + Number(commission.favor ?? 0), 0, 100);
  market.commissions.active = market.commissions.active.filter((item) => item.uid !== uid);
  return { ok: true, commission };
}

function processCommissions(state, sects) {
  const market = ensureMarket(state);
  const results = [];
  const remaining = [];
  for (const commission of market.commissions.active) {
    commission.daysLeft = Math.max(0, Number(commission.daysLeft ?? 0) - 1);
    if (commission.daysLeft > 0) {
      remaining.push(commission);
      continue;
    }
    const sect = ensureSect(state);
    sect.favor = clamp(sect.favor - Number(commission.penaltyFavor ?? 0), 0, 100);
    state.reputation = clamp(state.reputation - Number(commission.penaltyRep ?? 0), -100, 100);
    results.push({ ok: false, title: commission.title, penaltyFavor: commission.penaltyFavor, penaltyRep: commission.penaltyRep });
  }
  market.commissions.active = remaining;
  return results;
}

export function consignmentSaleChance(price, marketPriceValue) {
  const ratio = Math.max(1, Number(price)) / Math.max(1, Number(marketPriceValue));
  return clamp(
    RULES.consignmentBaseChance - (ratio - 1) * RULES.consignmentPricePenalty,
    RULES.consignmentMinChance,
    RULES.consignmentMaxChance,
  );
}

export function listConsignment(state, goodsId, priceFactor, goodsList) {
  const market = ensureMarket(state);
  if (market.consignments.length >= RULES.consignmentMax) return { ok: false, reason: "寄卖位已满" };
  const goods = goodsList.find((item) => item.id === goodsId);
  if (!goods) return { ok: false, reason: "没有这件货" };
  if (stockOf(state, goodsId) <= 0) return { ok: false, reason: "库存里没有这件货" };

  const factor = Number(priceFactor ?? 1);
  const price = Math.max(1, Math.round(marketPrice(goods, state.day, state.seed) * factor));
  state.inventory[goodsId] = Math.max(0, stockOf(state, goodsId) - 1);
  const entry = {
    uid: `consign-${state.day}-${market.consignments.length}-${state.seed}`,
    goodsId,
    price,
    daysLeft: RULES.consignmentDays,
  };
  market.consignments.push(entry);
  return { ok: true, consignment: entry };
}

export function withdrawConsignment(state, uid, goodsList, shopLevels) {
  const market = ensureMarket(state);
  const entry = market.consignments.find((item) => item.uid === uid);
  if (!entry) return { ok: false, reason: "没有这条寄卖" };
  const cap = capFor(state, shopLevels);
  if (stockOf(state, entry.goodsId) >= cap) return { ok: false, reason: "库存已满，先腾位置" };
  addStock(state, entry.goodsId, 1);
  market.consignments = market.consignments.filter((item) => item.uid !== uid);
  return { ok: true, consignment: entry };
}

function processConsignments(state, goodsList, shopLevels) {
  const market = ensureMarket(state);
  const results = [];
  const remaining = [];
  for (const entry of market.consignments) {
    entry.daysLeft = Math.max(0, Number(entry.daysLeft ?? 0) - 1);
    const goods = goodsList.find((item) => item.id === entry.goodsId);
    const marketPriceValue = goods ? marketPrice(goods, state.day, state.seed) : entry.price;
    const chance = consignmentSaleChance(entry.price, marketPriceValue);
    const rng = createRng(`consign|${entry.uid}|${state.day}|${state.seed}`);
    if (rng() < chance) {
      const net = Math.max(0, Math.round(entry.price * (1 - RULES.consignmentCommission)));
      state.money += net;
      state.totals.consignment = Number(state.totals.consignment ?? 0) + net;
      results.push({ ok: true, goodsId: entry.goodsId, name: goods?.name ?? entry.goodsId, price: entry.price, net });
      continue;
    }
    if (entry.daysLeft <= 0) {
      state.inventory[entry.goodsId] = stockOf(state, entry.goodsId) + 1;
      results.push({ ok: false, goodsId: entry.goodsId, name: goods?.name ?? entry.goodsId, returned: true });
      continue;
    }
    remaining.push(entry);
  }
  market.consignments = remaining;
  return results;
}

// ────────────────────────── 补货 ──────────────────────────

function restockNeeds(state, goodsList, shopLevels) {
  const cap = capFor(state, shopLevels);
  const needs = [];
  let fullCost = 0;

  for (const goods of goodsList) {
    if (!isAvailable(state, goods)) continue;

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
    if (!isAvailable(state, goods)) continue;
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

/** 补货保留金：自动补货后必须留下的现金（M12-2-3，D8=A）。 */
export function restockReserve(state) {
  const rent = Math.max(0, Number(state.region?.rent ?? 0));
  let wages = 0;
  if (Array.isArray(state.employees)) {
    for (const item of state.employees) wages += Math.max(0, Number(item?.wage ?? 0));
  }
  const floorValue = Number(RULES.restockReserveFloor);
  return { rent, wages, floor: floorValue, total: Math.max(rent + wages, floorValue) };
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
    if (!goods || !isAvailable(state, goods)) continue;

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
    if (!isAvailable(state, goods)) continue;
    if (stockOf(state, goods.id) <= 0 && cap > 0) result.add(goods.id);
  }
  return result;
}

// ────────────────────────── 委托备货（M12-2-2）──────────────────────────

/** 汇总进行中委托的货品需求（多单合并）。 */
export function commissionNeeds(state) {
  const needs = {};
  const active = ensureMarket(state).commissions.active;
  if (!Array.isArray(active)) return needs;
  for (const item of active) {
    for (const [goodsId, count] of Object.entries(item?.need ?? {})) {
      needs[goodsId] = Number(needs[goodsId] ?? 0) + Math.max(0, Number(count));
    }
  }
  return needs;
}

/** 按委托缺口生成补货计划：只补委托缺的货，不动常规补货口径。 */
export function commissionRestockPlan(state, goodsList, shopLevels) {
  const needs = commissionNeeds(state);
  const plan = {};
  const shortIds = [];
  let spent = 0;
  if (Object.keys(needs).length === 0) return { plan, spent: 0, shortIds, fullCost: 0 };

  const cap = capFor(state, shopLevels);
  const byId = new Map(goodsList.map((goods) => [goods.id, goods]));
  const gaps = [];

  for (const [goodsId, want] of Object.entries(needs)) {
    const goods = byId.get(goodsId);
    if (!goods || !isAvailable(state, goods)) {
      shortIds.push(goodsId);
      continue;
    }
    const have = stockOf(state, goodsId);
    const gap = Math.min(Number(want) - have, Math.max(0, cap - have));
    const cost = Math.max(0, Number(goods.cost ?? 0));
    if (gap <= 0) {
      if (have < Number(want)) shortIds.push(goodsId);
      continue;
    }
    gaps.push({ id: goodsId, gap, cost });
  }

  if (gaps.length === 0) return { plan, spent: 0, shortIds, fullCost: 0 };

  const fullCost = gaps.reduce((sum, gap) => sum + gap.gap * gap.cost, 0);
  const money = Math.max(0, Number(state.money));

  if (money >= fullCost) {
    for (const gap of gaps) plan[gap.id] = gap.gap;
    spent = fullCost;
  } else {
    const ratio = money / Math.max(1, fullCost);
    let leftover = money;
    for (const gap of gaps) {
      const buy = Math.min(gap.gap, Math.floor(gap.gap * ratio));
      if (buy > 0) {
        plan[gap.id] = buy;
        leftover -= buy * gap.cost;
        spent += buy * gap.cost;
      }
    }
    const ordered = [...gaps].sort((a, b) => a.cost - b.cost);
    let progressed = true;
    while (progressed && leftover > 0) {
      progressed = false;
      for (const gap of ordered) {
        const bought = Number(plan[gap.id] ?? 0);
        if (bought >= gap.gap) continue;
        if (gap.cost <= 0 || leftover >= gap.cost) {
          plan[gap.id] = bought + 1;
          leftover -= gap.cost;
          spent += gap.cost;
          progressed = true;
        }
      }
    }
  }

  for (const gap of gaps) {
    if (Number(plan[gap.id] ?? 0) < gap.gap) shortIds.push(gap.id);
  }
  return { plan, spent, shortIds, fullCost };
}

/** 接单可行性：现有库存 + 可买入量（受现金与库存上限约束）能否凑齐这一单。 */
export function canFulfillCommission(state, commission, goodsList, shopLevels) {
  const need = commission?.need ?? {};
  if (Object.keys(need).length === 0) return false;
  const cap = capFor(state, shopLevels);
  const byId = new Map(goodsList.map((goods) => [goods.id, goods]));
  let budget = Math.max(0, Number(state.money));

  for (const [goodsId, rawWant] of Object.entries(need)) {
    const want = Math.max(0, Number(rawWant));
    const have = stockOf(state, goodsId);
    if (have >= want) continue;
    const goods = byId.get(goodsId);
    if (!goods || !isAvailable(state, goods)) return false;
    const cost = Math.max(0, Number(goods.cost ?? 0));
    const buyable = Math.min(want - have, Math.max(0, cap - have));
    if (buyable < want - have) return false;
    if (buyable * cost > budget) return false;
    budget -= buyable * cost;
  }
  return true;
}

// ────────────────────────── 客流 ──────────────────────────

/** 按等级权重取值；给了 factionId 时再乘该道途的偏好系数（M13-4-1）。 */
function weightAt(customer, level, factionId = "") {
  const table = Array.isArray(customer.weight_by_level) ? customer.weight_by_level : null;
  let base = 0;
  if (!table) {
    base = Number(customer.min_shop_level ?? 1) <= Number(level) ? 1 : 0;
  } else {
    base = Math.max(0, Number(table[Number(level) - 1] ?? 0));
  }
  if (base <= 0) return 0;
  return base * factionMultiplier(customer, factionId);
}

/** 道途偏好系数：缺字段或未选道途时恒为 1.0。 */
function factionMultiplier(customer, factionId) {
  if (!factionId) return 1;
  const weights = customer?.faction_weights;
  if (!weights || typeof weights !== "object") return 1;
  if (!Object.prototype.hasOwnProperty.call(weights, factionId)) return 1;
  return Math.min(2, Math.max(0.4, Number(weights[factionId])));
}

/** 本店客群构成（按大境界占比），用于顶栏提示；factionId 让提示与实际客群一致（M13-4-1）。 */
export function crowdMix(customers, shopLevel, factionId = "") {
  const mix = { qi: 0, foundation: 0, golden: 0, nascent: 0 };
  let total = 0;
  for (const customer of customers) {
    const weight = weightAt(customer, shopLevel, factionId);
    if (weight <= 0) continue;
    const tier = customer.realm_tier ?? "qi";
    mix[tier] = (mix[tier] ?? 0) + weight;
    total += weight;
  }
  if (total <= 0) return mix;
  for (const key of Object.keys(mix)) mix[key] = Math.round((mix[key] / total) * 100);
  return mix;
}

export function buildQueue(customers, day, seedValue, shopLevel, shopLevels, waitBonus = 0, regionMods = null, budgetBonus = 0, customerBonus = 0, factionId = "") {
  const queue = [];
  // 道途偏好只影响权重分布；两处 weightAt 必须传同一 factionId，否则轮盘赌会偏移（M13-4-1）。
  const pool = (Array.isArray(customers) ? customers : []).filter((item) => weightAt(item, shopLevel, factionId) > 0);
  if (pool.length === 0) return queue;

  const rng = createRng(`queue|${day}|${seedValue}`);
  const info = levelInfo({ shopLevel }, shopLevels);
  const baseCount = Math.max(1, Math.floor(Number(info.customers_per_day ?? 3) + (rng() < 0.35 ? 1 : 0)));
  const extraCustomers = Math.max(0, Math.min(2, Math.floor(Number(customerBonus ?? 0))));
  const count = Math.max(1, Math.floor(baseCount * Math.max(0.1, Number(regionMods?.customerModifier ?? 1))) + extraCustomers);
  const budgetScale = Number(info.budget_scale ?? 1)
    * Math.max(0.1, Number(regionMods?.budgetModifier ?? 1))
    * (1 + Math.max(0, Math.min(0.15, Number(budgetBonus ?? 0))));

  const totalWeight = pool.reduce((sum, item) => sum + weightAt(item, shopLevel, factionId), 0);

  for (let i = 0; i < count; i += 1) {
    let roll = rng() * totalWeight;
    let template = pool[pool.length - 1];
    for (const candidate of pool) {
      roll -= weightAt(candidate, shopLevel, factionId);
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
    // 伙计会在门口招呼/安抚，每位伙计额外 +1 等待上限
    const waitBase = Math.max(4, Math.floor(Number(customer.wait_tolerance ?? customer.patience ?? 3)));
    customer.waitLeft = waitBase + Math.max(0, Math.floor(Number(waitBonus) || 0));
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

export function evaluate(customer, goods, price, reputation, state = null) {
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
  // 议价悟性放宽还价阈值（M14-2）。
  const counterBand = RULES.counterBand + insightBonus(state, "counter_bonus");
  if (ratio <= counterBand && Number(customer.patienceLeft ?? 1) > 1) {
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

export function evaluateBasket(customer, items, totalPrice, reputation, state = null) {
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
  // 议价悟性放宽还价阈值（M14-2）。
  const counterBand = RULES.counterBand + insightBonus(state, "counter_bonus");
  if (ratio <= counterBand && Number(customer.patienceLeft ?? 1) > 1) {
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

export function nextRealmInfo(state) {
  const index = clampIndex(state.realmIndex) + 1;
  return index < REALMS.length ? REALMS[index] : null;
}

/** 修为只累积，不再自动升境；突破需要手动且消耗灵石 */
export function addCultivation(state, delta) {
  state.cultivation += Number(delta) || 0;
  // 历史最高修为：主线修为目标按此判定，参悟不倒退进度（M14-2）。
  state.cultivationPeak = Math.max(Number(state.cultivationPeak ?? 0), Number(state.cultivation ?? 0));
  return false;
}

// ────────────────────────── 悟性（M14-2）──────────────────────────

export const INSIGHT_COST = 50000;

/** 是否可参悟：需元婴中期封顶 + 修为达到单次消耗。 */
export function canInsight(state) {
  const maxIndex = REALMS.length - 1;
  if (Number(state.realmIndex ?? 0) < maxIndex) {
    return { ok: false, reason: `需先至${REALMS[maxIndex].name}`, cost: INSIGHT_COST };
  }
  if (Number(state.cultivation ?? 0) < INSIGHT_COST) {
    return { ok: false, reason: `修为不足，需 ${INSIGHT_COST}`, cost: INSIGHT_COST };
  }
  return { ok: true, reason: "", cost: INSIGHT_COST };
}

/** 参悟一次：扣修为、加一点可用悟性。 */
export function insightOnce(state) {
  const check = canInsight(state);
  if (!check.ok) return check;
  state.cultivation = Math.max(0, Number(state.cultivation ?? 0) - INSIGHT_COST);
  if (!state.insight || typeof state.insight !== "object") {
    state.insight = { points: 0, total: 0, allocated: {} };
  }
  if (!state.insight.allocated || typeof state.insight.allocated !== "object") {
    state.insight.allocated = {};
  }
  state.insight.points = Number(state.insight.points ?? 0) + 1;
  state.insight.total = Number(state.insight.total ?? 0) + 1;
  return { ok: true, insight: { ...state.insight }, cost: INSIGHT_COST };
}

/** 分配一点悟性到指定条目。 */
export function allocateInsight(state, insights, insightId) {
  if (!state.insight || typeof state.insight !== "object") {
    state.insight = { points: 0, total: 0, allocated: {} };
  }
  if (Number(state.insight.points ?? 0) <= 0) {
    return { ok: false, reason: "没有可用的悟性点" };
  }
  const target = (Array.isArray(insights) ? insights : []).find((row) => row?.id === insightId);
  if (!target) return { ok: false, reason: "没有这项悟性" };
  if (!state.insight.allocated || typeof state.insight.allocated !== "object") {
    state.insight.allocated = {};
  }
  const used = Math.max(0, Number(state.insight.allocated[insightId] ?? 0));
  const cap = Math.max(0, Number(target.max ?? 0));
  if (used >= cap) return { ok: false, reason: `「${target.name ?? insightId}」已至上限` };
  state.insight.allocated[insightId] = used + 1;
  state.insight.points = Number(state.insight.points ?? 0) - 1;
  return { ok: true, insight: { ...state.insight } };
}

export function canBreakthrough(state) {
  const next = nextRealmInfo(state);
  if (!next) return { ok: false, reason: "已至最高境界", next: null, cost: 0 };
  if (state.cultivation < Number(next.need ?? 0)) {
    return { ok: false, reason: `修为不足，需 ${next.need}`, next, cost: Number(next.cost ?? 0) };
  }
  const cost = Number(next.cost ?? 0);
  if (state.money < cost) {
    return { ok: false, reason: `灵石不足，需 ${cost}`, next, cost };
  }
  return { ok: true, next, cost };
}

export function breakthrough(state) {
  const check = canBreakthrough(state);
  if (!check.ok) return check;
  state.money -= check.cost;
  state.realmIndex = clampIndex(state.realmIndex) + 1;
  return { ok: true, realm: REALMS[state.realmIndex], cost: check.cost };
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
  // 神识悟性降低识破概率（M14-2）；随机数调用次数不变。
  const reduction = insightBonus(state, "expose_reduction");
  const chance = clamp(RULES.fakeExposeChance * (1 - reduction), 0, 1);
  const exposed = rng() < chance;
  if (exposed) {
    state.suspect[goods.id] = count - 1;
    state.reputation = clamp(state.reputation - 8, -100, 100);
    return { exposed: true, left: count - 1 };
  }
  return { exposed: false, left: count };
}

export function endDay(state, goodsList, shopLevels, recipes = [], buildings = [], sects = [], storyData = [], marketData = [], endingData = [], employeeLevels = [], achievementData = [], achievementMilestoneData = [], dailyData = []) {
  addCultivation(state, RULES.meditateGain);

  // 收店前处理等候队列：伙计代接低阶客，剩下的直接离开（不扣声望）
  closeQueue(state, Array.isArray(state.queue) ? state.queue : [], goodsList);

  // 炼丹房/炼器房日结推进
  const crafted = advanceProduction(state, goodsList, shopLevels, recipes, buildings);
  const consignmentResults = processConsignments(state, goodsList, shopLevels);
  const commissionResults = processCommissions(state, sects);

  const rent = Math.max(0, Number(state.region?.rent ?? 0));
  const paidRent = Math.min(state.money, rent);
  state.money -= paidRent;
  state.totals.rent = Number(state.totals.rent ?? 0) + paidRent;

  const profit = state.today.revenue - state.today.cost;
  const report = {
    day: state.day,
    revenue: state.today.revenue,
    cost: state.today.cost,
    profit,
    deals: state.today.deals,
    walked: state.today.walked,
    leftUnserved: Number(state.today.left ?? 0),
    autoServed: Number(state.today.autoServed ?? 0),
    crafted,
    consignments: consignmentResults,
    commissions: commissionResults,
    rent: paidRent,
    wages: 0,
    wageShortfall: 0,
    quit: [],
    employeePromotions: [],
    achievements: [],
    achievementMilestones: [],
    tax: 0,
    taxPaid: 0,
    taxDebt: 0,
    taxExempt: false,
    supportOffer: false,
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

  // 工资：按顺序支付；付不起的累计欠薪，连续 3 天离职
  state.employees = Array.isArray(state.employees) ? state.employees : [];
  for (const employee of state.employees) addEmployeeExp(employee, RULES.employeeDailyExp);
  report.employeePromotions = syncEmployeeLevels(state, employeeLevels);
  const wageTotal = employeeWageTotal(state);
  let remaining = state.money;
  let paid = 0;
  for (const employee of state.employees) {
    const wage = Math.max(0, Number(employee.wage ?? 0));
    if (remaining >= wage) {
      remaining -= wage;
      paid += wage;
      employee.unpaidDays = 0;
    } else {
      employee.unpaidDays = Number(employee.unpaidDays ?? 0) + 1;
    }
  }
  state.money = remaining;
  state.totals.wages = Number(state.totals.wages ?? 0) + paid;
  report.wages = paid;
  report.wageShortfall = Math.max(0, wageTotal - paid);

  const quitters = state.employees.filter(
    (employee) => Number(employee.unpaidDays ?? 0) >= RULES.unpaidQuitDays,
  );
  if (quitters.length > 0) {
    state.employees = state.employees.filter((employee) => !quitters.includes(employee));
    for (const employee of quitters) detachEmployee(state, employee.id);
    report.quit = quitters.map((employee) => employee.name ?? "雇员");
  }

  const taxResult = settleSectTax(state, goodsList, sects);
  report.tax = taxResult.tax;
  report.taxPaid = taxResult.taxPaid;
  report.taxDebt = taxResult.taxDebt;
  report.taxExempt = taxResult.taxExempt;
  report.supportOffer = taxResult.supportOffer;

  state.lastSales = { ...(state.today.byCategory ?? {}) };
  recordMarketDay(state, marketData);
  state.totals.days += 1;
  state.day += 1;
  state.month = Math.floor((state.day - 1) / 30) + 1;
  state.today = emptyToday();
  state.daily = generateDaily(state, dailyData);
  state.queue = [];
  state.timeLeft = timeSlotsFor(state, shopLevels);
  for (const employee of state.employees) {
    employee.servedToday = 0;
    employee.trainedToday = false;
  }

  if (state.autoRestock !== false) {
    report.restock = restock(state, goodsList, shopLevels);
  }

  report.achievements = syncAchievements(state, achievementData);
  report.achievementMilestones = grantAchievementMilestones(state, achievementMilestoneData);
  report.story = syncStory(state, storyData, endingData).advanced;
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
    .filter((goods) => goods && isAvailable(state, goods));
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
  if (!Number.isInteger(version) || version < 1 || version > SAVE_VERSION) return null;

  const raw = payload.state;
  if (!raw || typeof raw !== "object") return null;

  const shopLevel = version === 1 ? 1 : clampShopLevel(raw.shopLevel, shopLevels);
  const employees = sanitizeEmployees(raw.employees, shopLevel, shopLevels);
  const day = Math.max(1, Math.floor(toNumber(raw.day, 1)));
  const month = Math.floor((day - 1) / 30) + 1;
  const timeSlots = timeSlotsFor({ shopLevel, employees }, shopLevels);
  const timeLeft = clamp(Math.floor(toNumber(raw.timeLeft, timeSlots)), 0, timeSlots);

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
    day,
    month,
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
      left: Math.max(0, Math.floor(toNumber(today.left, 0))),
      autoServed: Math.max(0, Math.floor(toNumber(today.autoServed, 0))),
      crafted: Math.max(0, Math.floor(toNumber(today.crafted, 0))),
      eventsHandled: Math.max(0, Math.floor(toNumber(today.eventsHandled, 0))),
      byCategory,
    },
    totals: {
      revenue: toNumber(totals.revenue, 0),
      cost: toNumber(totals.cost, 0),
      deals: toNumber(totals.deals, 0),
      days: toNumber(totals.days, 0),
      restock: toNumber(totals.restock, 0),
      wages: toNumber(totals.wages, 0),
      left: Math.max(0, Math.floor(toNumber(totals.left, 0))),
      autoServed: Math.max(0, Math.floor(toNumber(totals.autoServed, 0))),
      crafted: Math.max(0, Math.floor(toNumber(totals.crafted, 0))),
      tax: Math.max(0, Math.floor(toNumber(totals.tax, 0))),
      rent: Math.max(0, Math.floor(toNumber(totals.rent, 0))),
      auctionSpend: Math.max(0, Math.floor(toNumber(totals.auctionSpend, 0))),
      auctionWins: Math.max(0, Math.floor(toNumber(totals.auctionWins, 0))),
      consignment: Math.max(0, Math.floor(toNumber(totals.consignment, 0))),
      commissionReward: Math.max(0, Math.floor(toNumber(totals.commissionReward, 0))),
    },
    seed: toNumber(raw.seed, Date.now()),
    queue: sanitizeQueue(raw.queue),
    timeLeft,
    employees,
    production: sanitizeProduction(raw.production),
    craftSeq: Math.max(0, Math.floor(toNumber(raw.craftSeq, 0))),
    faction: {
      id: String(raw.faction?.id ?? ""),
      chosen: raw.faction?.chosen === true || Boolean(raw.faction?.id),
    },
    sect: sanitizeSect(raw.sect),
    events: sanitizeEvents(raw.events),
    auction: sanitizeAuction(raw.auction),
    consignments: sanitizeConsignments(raw.consignments),
    commissions: sanitizeCommissions(raw.commissions),
    region: sanitizeRegion(raw.region),
    autoRestock: raw.autoRestock !== false,
    suspect,
    stolenHeat: Math.max(0, Math.floor(toNumber(raw.stolenHeat, 0))),
    lastSales,
    story: sanitizeStory(raw.story),
    market: sanitizeMarket(raw.market),
    ending: sanitizeEnding(raw.ending),
    legacy: sanitizeLegacy(raw.legacy),
    achievements: sanitizeAchievements(raw.achievements),
    daily: sanitizeDaily(raw.daily),
    decorations: sanitizeDecorations(raw.decorations),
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
      copy.waitLeft = Math.max(0, Math.floor(toNumber(copy.waitLeft, Math.max(2, copy.patienceLeft || 2))));
      return copy;
    });
}

function sanitizeEmployees(rawEmployees, shopLevel, shopLevels) {
  if (!Array.isArray(rawEmployees)) return [];
  const cap = employeeSlots({ shopLevel }, shopLevels);
  return rawEmployees
    .filter((item) => item !== null && typeof item === "object")
    .slice(0, cap)
    .map((item) => {
      const legacyLevel = clamp(Math.floor(toNumber(item.level, 1)), 1, 9);
      const legacySkill = clamp(Math.floor(toNumber(item.skill, 0)), 0, 5);
      const hasGrowth = item.exp !== undefined || item.base_wage !== undefined;
      return {
        id: String(item.id ?? "").slice(0, 64),
        name: String(item.name ?? "雇员").slice(0, 32),
        role: ["clerk", "guard", "alchemist", "forge"].includes(item.role) ? item.role : "clerk",
        realm_index: clamp(Math.floor(toNumber(item.realm_index, (legacyLevel - 1) * 2 + 2)), 0, 16),
        craft: clamp(Math.floor(toNumber(item.craft, legacySkill)), 0, 8),
        sales: clamp(Math.floor(toNumber(item.sales, legacySkill)), 0, 8),
        wage: Math.max(0, Math.floor(toNumber(item.wage, 0))),
        base_wage: Math.max(0, Math.floor(toNumber(item.base_wage, toNumber(item.wage, 0)))),
        exp: Math.max(0, Math.floor(toNumber(item.exp, 0))),
        level: hasGrowth ? clamp(Math.floor(toNumber(item.level, 1)), 1, 5) : 1,
        trainedToday: item.trainedToday === true,
        auto_serve_limit: Math.max(0, Math.floor(toNumber(item.auto_serve_limit, 1))),
        traits: sanitizeTraits(item.traits),
        servedToday: Math.max(0, Math.floor(toNumber(item.servedToday, 0))),
        unpaidDays: Math.max(0, Math.floor(toNumber(item.unpaidDays, 0))),
      };
    })
    .filter((item) => item.id);
}

function sanitizeRegion(rawRegion) {
  const base = {
    current: "region_luoxia",
    unlocked: ["region_luoxia"],
    rent: 0,
    taxModifier: 1,
    risk: 1,
    customerModifier: 1,
    budgetModifier: 1,
  };
  if (!rawRegion || typeof rawRegion !== "object") return base;
  const current = String(rawRegion.current ?? "region_luoxia").slice(0, 64);
  const unlocked = (Array.isArray(rawRegion.unlocked) ? rawRegion.unlocked : [])
    .filter((item) => typeof item === "string")
    .slice(0, 8);
  if (!unlocked.includes(current)) unlocked.push(current);
  return {
    current,
    unlocked,
    rent: Math.max(0, Math.floor(toNumber(rawRegion.rent, 0))),
    taxModifier: Math.max(0.1, toNumber(rawRegion.taxModifier, 1)),
    risk: Math.max(0.1, toNumber(rawRegion.risk, 1)),
    customerModifier: Math.max(0.1, toNumber(rawRegion.customerModifier, 1)),
    budgetModifier: Math.max(0.1, toNumber(rawRegion.budgetModifier, 1)),
  };
}

function sanitizeNeed(raw) {
  const need = {};
  if (!raw || typeof raw !== "object") return need;
  for (const key of Object.keys(raw)) {
    const count = Math.max(0, Math.floor(toNumber(raw[key], 0)));
    if (count > 0) need[String(key).slice(0, 64)] = count;
  }
  return need;
}

function sanitizeAuction(rawAuction) {
  const base = { nextDay: 30, lots: [] };
  if (!rawAuction || typeof rawAuction !== "object") return base;
  base.nextDay = Math.max(1, Math.floor(toNumber(rawAuction.nextDay, 30)));
  base.lots = (Array.isArray(rawAuction.lots) ? rawAuction.lots : [])
    .filter((lot) => lot !== null && typeof lot === "object" && lot.goodsId)
    .slice(0, 6)
    .map((lot) => ({
      uid: String(lot.uid ?? "").slice(0, 64),
      goodsId: String(lot.goodsId).slice(0, 64),
      startPrice: Math.max(1, Math.floor(toNumber(lot.startPrice, 1))),
      currentBid: Math.max(1, Math.floor(toNumber(lot.currentBid, 1))),
      rivalCap: Math.max(1, Math.floor(toNumber(lot.rivalCap, 1))),
      roundsLeft: Math.max(0, Math.floor(toNumber(lot.roundsLeft, 0))),
      status: ["open", "won", "lost"].includes(lot.status) ? lot.status : "open",
      winner: lot.winner === "player" || lot.winner === "npc" ? lot.winner : null,
      total: Math.max(0, Math.floor(toNumber(lot.total, 0))),
    }));
  return base;
}

function sanitizeConsignments(raw) {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter((item) => item !== null && typeof item === "object" && item.goodsId)
    .slice(0, 6)
    .map((item) => ({
      uid: String(item.uid ?? "").slice(0, 96),
      goodsId: String(item.goodsId).slice(0, 64),
      price: Math.max(1, Math.floor(toNumber(item.price, 1))),
      daysLeft: Math.max(0, Math.floor(toNumber(item.daysLeft, 0))),
    }));
}

function sanitizeCommissions(raw) {
  const base = { nextDay: 30, available: [], active: [] };
  if (!raw || typeof raw !== "object") return base;
  base.nextDay = Math.max(1, Math.floor(toNumber(raw.nextDay, 30)));

  const mapCommission = (item) => ({
    uid: String(item.uid ?? "").slice(0, 96),
    commissionId: String(item.commissionId ?? "").slice(0, 64),
    title: String(item.title ?? "委托").slice(0, 64),
    need: sanitizeNeed(item.need),
    daysLeft: Math.max(0, Math.floor(toNumber(item.daysLeft, 0))),
    reward: Math.max(0, Math.floor(toNumber(item.reward, 0))),
    favor: Math.max(0, Math.floor(toNumber(item.favor, 0))),
    penaltyFavor: Math.max(0, Math.floor(toNumber(item.penaltyFavor, 0))),
    penaltyRep: Math.max(0, Math.floor(toNumber(item.penaltyRep, 0))),
    status: item.status === "active" ? "active" : "open",
  });

  base.available = (Array.isArray(raw.available) ? raw.available : [])
    .filter((item) => item !== null && typeof item === "object")
    .slice(0, 6)
    .map(mapCommission);
  base.active = (Array.isArray(raw.active) ? raw.active : [])
    .filter((item) => item !== null && typeof item === "object")
    .slice(0, 12)
    .map(mapCommission);
  return base;
}

function sanitizeEvents(rawEvents) {
  const base = { pending: [], history: [] };
  if (!rawEvents || typeof rawEvents !== "object") return base;

  base.pending = (Array.isArray(rawEvents.pending) ? rawEvents.pending : [])
    .filter((item) => item !== null && typeof item === "object" && item.eventId)
    .slice(0, 4)
    .map((item) => ({
      uid: String(item.uid ?? "").slice(0, 64),
      eventId: String(item.eventId).slice(0, 64),
      type: String(item.type ?? "rumor").slice(0, 32),
      title: String(item.title ?? "突发事件").slice(0, 64),
      desc: String(item.desc ?? "").slice(0, 256),
      severity: clamp(Math.floor(toNumber(item.severity, 1)), 1, 9),
      pay_cost_base: Math.max(0, Math.floor(toNumber(item.pay_cost_base, 100))),
      pay_cost_per_level: Math.max(0, Math.floor(toNumber(item.pay_cost_per_level, 0))),
      money_loss_base: Math.max(0, Math.floor(toNumber(item.money_loss_base, 0))),
      money_loss_per_level: Math.max(0, Math.floor(toNumber(item.money_loss_per_level, 0))),
      rep_loss_base: Math.max(0, Math.floor(toNumber(item.rep_loss_base, 0))),
      rep_loss_per_level: Math.max(0, Math.floor(toNumber(item.rep_loss_per_level, 0))),
      targetEmployeeId: item.targetEmployeeId ? String(item.targetEmployeeId).slice(0, 64) : null,
    }));

  base.history = (Array.isArray(rawEvents.history) ? rawEvents.history : [])
    .filter((item) => item !== null && typeof item === "object")
    .slice(-50)
    .map((item) => ({
      day: Math.max(1, Math.floor(toNumber(item.day, 1))),
      eventId: String(item.eventId ?? "").slice(0, 64),
      title: String(item.title ?? "").slice(0, 64),
      choice: String(item.choice ?? "").slice(0, 32),
      outcome: String(item.outcome ?? "").slice(0, 32),
      detail: item.detail && typeof item.detail === "object" ? JSON.parse(JSON.stringify(item.detail)) : {},
    }));

  return base;
}

function sanitizeSect(rawSect) {
  const base = {
    id: "sect_taixu",
    favor: 0,
    debt: 0,
    debtMonths: 0,
    nextTaxDay: 30,
    monthRevenue: 0,
    switched: false,
    supportOffer: null,
  };
  if (!rawSect || typeof rawSect !== "object") return base;
  return {
    id: String(rawSect.id ?? "sect_taixu").slice(0, 64),
    favor: clamp(Math.floor(toNumber(rawSect.favor, 0)), 0, 100),
    debt: Math.max(0, Math.floor(toNumber(rawSect.debt, 0))),
    debtMonths: Math.max(0, Math.floor(toNumber(rawSect.debtMonths, 0))),
    nextTaxDay: Math.max(1, Math.floor(toNumber(rawSect.nextTaxDay, 30))),
    monthRevenue: Math.max(0, Math.floor(toNumber(rawSect.monthRevenue, 0))),
    switched: Boolean(rawSect.switched),
    supportOffer: sanitizeSupportOffer(rawSect.supportOffer),
  };
}

function sanitizeProduction(rawProduction) {
  const result = {
    alchemy: { level: 0, queue: [], employeeId: null },
    forge: { level: 0, queue: [], employeeId: null },
  };
  if (!rawProduction || typeof rawProduction !== "object") return result;

  for (const buildingId of ["alchemy", "forge"]) {
    const raw = rawProduction[buildingId];
    if (!raw || typeof raw !== "object") continue;
    const queue = (Array.isArray(raw.queue) ? raw.queue : [])
      .filter((job) => job !== null && typeof job === "object" && job.recipeId)
      .slice(0, 12)
      .map((job) => ({
        uid: String(job.uid ?? "").slice(0, 64),
        recipeId: String(job.recipeId).slice(0, 64),
        daysLeft: Math.max(0, Math.floor(toNumber(job.daysLeft, 0))),
        employeeId: job.employeeId ? String(job.employeeId).slice(0, 64) : null,
      }));
    result[buildingId] = {
      level: clamp(Math.floor(toNumber(raw.level, 0)), 0, 5),
      queue,
      employeeId: raw.employeeId ? String(raw.employeeId).slice(0, 64) : null,
    };
  }
  return result;
}