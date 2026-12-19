/**
 * 全系统 100 天经营模拟（Node 直接跑）
 *
 *   node code/tests/sim_full.mjs
 *
 * 覆盖：多件交易、时辰/雇员、炼丹炼器、宗门税、骚扰事件、
 *      拍卖/委托/寄卖、地区迁店、手动突破。
 * 仅用于平衡观察，不参与冒烟测试断言。
 */

import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import * as Game from "../web/game.mjs";
import * as Endings from "../web/endings.mjs";
import * as Daily from "../web/daily.mjs";
import * as Decorations from "../web/decorations.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const DATA_ROOT = path.resolve(HERE, "..", "data");
const read = (name) => JSON.parse(readFileSync(path.join(DATA_ROOT, name), "utf8"));

const baseGoods = Object.values(read("goods.json"));
const factionGoods = Object.values(read("faction_goods.json"));
const factionId = String(process.env.FACTION ?? "").trim();
const seed = Number(process.env.SEED ?? 777);
const goods = factionId ? [...baseGoods, ...factionGoods] : baseGoods;
const byId = new Map(goods.map((item) => [item.id, item]));
const customers = read("customers.json");
const shopLevels = read("shop_levels.json");
const peddlers = read("peddlers.json");
const employees = read("employees.json");
const employeeTraits = read("employee_traits.json");
const employeeLevels = read("employee_levels.json");
const achievements = read("achievements.json");
const achievementMilestones = read("achievement_milestones.json");
const dailyTasks = read("daily_tasks.json");
const decorationDefs = read("decorations.json");
const buildings = read("buildings.json");
const recipes = read("recipes.json");
const sects = read("sects.json");
const events = read("events.json");
const auctions = read("auctions.json");
const commissions = read("commissions.json");
const regions = read("regions.json");
const story = read("story.json");
const rivals = read("rivals.json");
const endingData = read("endings.json");

const insights = read("insights.json");

const state = Game.newGame(goods, shopLevels, seed, factionId, Boolean(factionId), null, insights);
const totalDays = Math.max(1, Math.floor(Number(process.env.DAYS ?? 100)));
const metrics = { deals: 0, autoServed: 0, left: 0, travel: 0, craftedOk: 0, craftedFail: 0 };
const goodsStats = new Map();
let traveledYunhai = false;
let traveledChisha = false;
const days = [];
const storyTimeline = [];
const marketMarks = {};
const curveMarks = {
  realm15: 0, realm16: 0, cultivation250k: 0, cultivation350k: 0,
  revenue2m: 0, commission6000: 0, days120: 0, days140: 0, days150: 0,
};

function trackDay(processedDay) {
  const step = state.story.step;
  if (storyTimeline.length === 0 || storyTimeline[storyTimeline.length - 1].step !== step) {
    storyTimeline.push({ day: processedDay, step });
  }
  for (const mark of [40, 60, 80]) {
    if (state.market.share >= mark && !marketMarks[mark]) marketMarks[mark] = processedDay;
  }
  if (state.realmIndex >= 15 && !curveMarks.realm15) curveMarks.realm15 = processedDay;
  if (state.realmIndex >= 16 && !curveMarks.realm16) curveMarks.realm16 = processedDay;
  if (state.cultivation >= 250000 && !curveMarks.cultivation250k) curveMarks.cultivation250k = processedDay;
  if (state.cultivation >= 350000 && !curveMarks.cultivation350k) curveMarks.cultivation350k = processedDay;
  if (state.totals.revenue >= 2000000 && !curveMarks.revenue2m) curveMarks.revenue2m = processedDay;
  if (state.totals.commissionReward >= 6000 && !curveMarks.commission6000) curveMarks.commission6000 = processedDay;
  if (state.day >= 121 && !curveMarks.days120) curveMarks.days120 = processedDay;
  if (state.day >= 141 && !curveMarks.days140) curveMarks.days140 = processedDay;
  if (state.day >= 151 && !curveMarks.days150) curveMarks.days150 = processedDay;
}

function recordSale(goodsId, price) {
  const current = goodsStats.get(goodsId) ?? { count: 0, revenue: 0 };
  current.count += 1;
  current.revenue += Number(price);
  goodsStats.set(goodsId, current);
}

const stock = (id) => Game.stockOf(state, id);
const canPay = (cost, reserve = 0) => state.money >= cost + reserve;

function hireByRole(role, wantCount) {
  const current = state.employees.filter((item) => item.role === role).length;
  if (current >= wantCount) return;
  if (state.employees.length >= Game.employeeSlots(state, shopLevels)) return;
  const candidates = employees
    .filter((template) => template.role === role && !state.employees.some((employee) => employee.id === template.id))
    .filter((template) => Number(template.unlock_shop_level ?? 1) <= state.shopLevel)
    .filter((template) => canPay(Number(template.hire_cost ?? 0), 200))
    .sort((a, b) => Number(b.level ?? 1) - Number(a.level ?? 1) || String(a.id).localeCompare(String(b.id)));
  if (candidates[0]) Game.hireEmployee(state, candidates[0], shopLevels, employeeTraits);
}

function tryHire() {
  hireByRole("clerk", Math.min(2, Math.max(1, state.shopLevel)));
  hireByRole("guard", 1);
  if ((state.production?.alchemy?.level ?? 0) > 0) hireByRole("alchemist", 1);
  if ((state.production?.forge?.level ?? 0) > 0) hireByRole("forge", 1);
}

function tryTrain() {
  if (state.money < 6000) return;
  for (const employee of state.employees ?? []) {
    if (!employee || employee.trainedToday) continue;
    const info = Game.employeeLevelInfo(employee, employeeLevels);
    const stat = Game.employeeTrainStat(employee);
    if (stat && Number(employee[stat] ?? 0) >= info.attrCap) continue;
    const cost = Game.employeeTrainCost(employee, employeeLevels);
    if (state.money < cost + 5000) continue;
    Game.trainEmployee(state, employee.id, employeeLevels);
  }
}

function tryBuild() {
  const alchemy = state.production?.alchemy?.level ?? 0;
  const forge = state.production?.forge?.level ?? 0;
  const alchemyPlans = [
    { level: 0, shop: 2, cost: 800, reserve: 1200 },
    { level: 1, shop: 3, cost: 3000, reserve: 2000 },
    { level: 2, shop: 4, cost: 10000, reserve: 5000 },
    { level: 3, shop: 5, cost: 20000, reserve: 12000 },
    { level: 4, shop: 5, cost: 50000, reserve: 25000 },
  ];
  const forgePlans = [
    { level: 0, shop: 3, cost: 800, reserve: 1200 },
    { level: 1, shop: 4, cost: 3000, reserve: 2000 },
    { level: 2, shop: 4, cost: 10000, reserve: 5000 },
    { level: 3, shop: 5, cost: 20000, reserve: 12000 },
    { level: 4, shop: 5, cost: 50000, reserve: 25000 },
  ];
  const alchemyNext = alchemyPlans.find((item) => item.level === alchemy);
  if (alchemyNext && state.shopLevel >= alchemyNext.shop && canPay(alchemyNext.cost, alchemyNext.reserve)) {
    Game.buildCrafting(state, "alchemy", buildings);
  }
  const forgeNext = forgePlans.find((item) => item.level === forge);
  if (forgeNext && state.shopLevel >= forgeNext.shop && canPay(forgeNext.cost, forgeNext.reserve)) {
    Game.buildCrafting(state, "forge", buildings);
  }

  const alchemist = state.employees.find((item) => item.role === "alchemist");
  if (alchemist && alchemy > 0 && !state.production.alchemy.employeeId) {
    Game.assignEmployee(state, alchemist.id, "alchemy", buildings);
  }
  const forger = state.employees.find((item) => item.role === "forge");
  if (forger && forge > 0 && !state.production.forge.employeeId) {
    Game.assignEmployee(state, forger.id, "forge", buildings);
  }
}

function procure(recipe) {
  const plan = {};
  let cost = 0;
  for (const [id, count] of Object.entries(recipe.inputs ?? {})) {
    const need = Math.max(0, Number(count) - stock(id));
    if (need > 0) {
      plan[id] = need;
      cost += need * Number(byId.get(id)?.cost ?? 0);
    }
  }
  if (cost > state.money - Number(recipe.wage ?? 0) - 200) return false;
  if (Object.keys(plan).length > 0) Game.restockManual(state, plan, goods, shopLevels);
  return true;
}

function tryCraft() {
  for (const buildingId of ["alchemy", "forge"]) {
    const building = state.production?.[buildingId];
    if (!building || Number(building.level ?? 0) <= 0) continue;
    const slots = Game.buildingSlots(state, buildingId, buildings);
    let guard = 0;
    while (Game.craftSlotsUsed(state, buildingId) < slots && guard < 3) {
      guard += 1;
      const candidates = recipes
        .filter((recipe) => recipe.building === buildingId && Number(recipe.level) <= Number(building.level))
        .filter((recipe) => Game.recipeAllowed(state, recipe))
        .filter((recipe) => stock(recipe.output) < Game.capFor(state, shopLevels))
        .sort((a, b) => {
          const valueA = Number(byId.get(a.output)?.base_price ?? 0) * Number(a.output_count ?? 1);
          const valueB = Number(byId.get(b.output)?.base_price ?? 0) * Number(b.output_count ?? 1);
          return valueB - valueA || String(a.id).localeCompare(String(b.id));
        });
      const recipe = candidates[0];
      if (!recipe) break;
      if (!procure(recipe)) break;
      const result = Game.startRecipe(state, recipe, goods, buildings);
      if (process.env.DEBUG_CRAFT) {
        console.log("DEBUG_CRAFT " + JSON.stringify({
          day: state.day, b: buildingId, recipe: recipe.id, ok: result.ok,
          stockOut: stock(recipe.output), cap: Game.capFor(state, shopLevels),
          money: state.money,
        }));
      }
      if (!result.ok) break;
    }
  }
}

function resolveEvents() {
  for (const event of [...(state.events.pending ?? [])]) {
    const cost = Game.eventPayCost(state, event);
    const score = Game.defenseScore(state, sects);
    const difficulty = Game.RULES.eventDifficultyBase
      + Number(event.severity ?? 1) * 3 + Number(state.shopLevel ?? 1) * 2;
    if (score >= difficulty) {
      Game.resolveEvent(state, event.uid, "stand", sects, shopLevels);
    } else if (Game.guardCount(state) > 0 && score + Game.RULES.eventGuardBonus >= difficulty) {
      Game.resolveEvent(state, event.uid, "guard", sects, shopLevels);
    } else if (canPay(cost, 300)) {
      Game.resolveEvent(state, event.uid, "pay", sects, shopLevels);
    } else if (Game.guardCount(state) > 0) {
      Game.resolveEvent(state, event.uid, "guard", sects, shopLevels);
    } else if (Number(state.sect?.favor ?? 0) >= Game.RULES.eventSectFavorCost) {
      Game.resolveEvent(state, event.uid, "sect", sects, shopLevels);
    } else {
      Game.resolveEvent(state, event.uid, "stand", sects, shopLevels);
    }
  }
}

function handleCommissions() {
  // 接单前先判断能否备齐：凑不齐的委托不接，避免逾期扣好感（M12-2-2）。
  for (const offer of [...state.commissions.available]) {
    if (state.commissions.active.length >= 2) break;
    if (!Game.canFulfillCommission(state, offer, goods, shopLevels)) continue;
    Game.acceptCommission(state, offer.uid);
  }
  // 按进行中委托备货，再尝试交付。
  const plan = Game.commissionRestockPlan(state, goods, shopLevels);
  for (const [goodsId, count] of Object.entries(plan.plan ?? {})) {
    if (count <= 0) continue;
    Game.restockManual(state, { [goodsId]: count }, goods, shopLevels);
  }
  for (const active of [...state.commissions.active]) {
    const ready = Object.entries(active.need ?? {}).every(([id, count]) => stock(id) >= Number(count));
    if (ready) Game.deliverCommission(state, active.uid, goods, sects);
  }
}

function handleConsignment() {
  if (state.consignments.length >= Game.RULES.consignmentMax) return;
  const craftingInputs = new Set(recipes.flatMap((recipe) => Object.keys(recipe.inputs ?? {})));
  const candidates = goods
    .filter((item) => stock(item.id) >= 3 && !craftingInputs.has(item.id))
    .sort((a, b) => stock(b.id) - stock(a.id) || String(a.id).localeCompare(String(b.id)));
  const pick = candidates[0];
  if (pick) Game.listConsignment(state, pick.id, 1, goods);
}

function handleAuction() {
  if (state.shopLevel < Game.RULES.auctionUnlockLevel) return;
  for (let index = 0; index < state.auction.lots.length; index += 1) {
    const lot = state.auction.lots[index];
    if (lot.status !== "open") continue;
    const nextBid = Math.round(Number(lot.currentBid) * (1 + Game.RULES.auctionBidStep));
    const total = Math.round(nextBid * (1 + Game.RULES.auctionBuyerPremium));
    if (canPay(total, 3000) && stock(lot.goodsId) < Game.capFor(state, shopLevels)) {
      Game.auctionBid(state, index, goods, shopLevels);
    }
  }
}

function tryTravel() {
  if (!traveledYunhai && state.shopLevel >= 3 && state.realmIndex >= 9 && state.region.current !== "region_yunhai") {
    const result = Game.travelToRegion(state, "region_yunhai", regions, shopLevels);
    if (result.ok) {
      traveledYunhai = true;
      metrics.travel += 1;
      return true;
    }
  }
  if (!traveledChisha && state.shopLevel >= 4 && state.realmIndex >= 12 && state.region.current !== "region_chisha") {
    const result = Game.travelToRegion(state, "region_chisha", regions, shopLevels);
    if (result.ok) {
      traveledChisha = true;
      metrics.travel += 1;
      return true;
    }
  }
  return false;
}

function tryBreakthrough() {
  const check = Game.canBreakthrough(state);
  if (check.ok && (check.cost === 0 || canPay(check.cost, 500))) Game.breakthrough(state);
}

function tryBuyDecor() {
  for (const item of decorationDefs) {
    if (state.decorations.owned.includes(item.id)) continue;
    if (state.shopLevel < Number(item.required_level ?? 1)) continue;
    if (state.money < Number(item.cost ?? 0) + 45000) continue;
    Decorations.buyDecoration(state, item.id, decorationDefs);
  }
}

function sellDay() {
  state.timeLeft = Game.timeSlotsFor(state, shopLevels);
  state.queue = Game.buildQueue(
    customers, state.day, state.seed, state.shopLevel, shopLevels,
    Game.queueWaitBonus(state) + Decorations.decorationWaitBonus(state, decorationDefs), state.region,
    Game.salesBudgetBonus(state) + Decorations.decorationBudgetBonus(state, decorationDefs),
    Decorations.decorationCustomerBonus(state, decorationDefs),
    state.faction?.id ?? "",
  );
  while (state.timeLeft > 0 && state.queue.length > 0) {
    const customer = state.queue.shift();
    const time = Game.advanceTime(state, state.queue, goods);
    state.queue = time.queue;
    metrics.autoServed += time.served;
    metrics.left += time.left;

    const candidates = goods
      .filter((item) => Game.isUnlocked(item, state.shopLevel) && stock(item.id) > 0 && Game.wants(customer, item))
      .filter((item) => Game.marketPrice(item, state.day, state.seed) <= Number(customer.budget ?? 0))
      // base_price 相同时按 id 兜底，保证与 Godot 侧选品确定（M13-3 修复）。
      .sort((a, b) => Number(b.base_price) - Number(a.base_price) || String(a.id).localeCompare(String(b.id)));
    if (candidates.length === 0) continue;
    const pick = candidates[0];
    const price = Game.marketPrice(pick, state.day, state.seed);
    const result = Game.evaluate(customer, pick, price, state.reputation, state);
    if (result.outcome === "accept") {
      Game.recordDeal(state, pick, price);
      recordSale(pick.id, price);
      metrics.deals += 1;
    } else if (result.outcome === "counter") {
      Game.recordDeal(state, pick, result.counter);
      recordSale(pick.id, result.counter);
      metrics.deals += 1;
    }
  }
}

function claimDaily() {
  const status = Daily.dailyStatus(state, dailyTasks);
  for (const task of status.tasks) {
    if (task.claimed || task.current < task.target) continue;
    Daily.claimDailyTask(state, task.id, dailyTasks);
  }
}

for (let day = 1; day <= totalDays; day += 1) {
  if (tryTravel()) {
    const report = Game.endDay(state, goods, shopLevels, recipes, buildings, sects, story, rivals, endingData, employeeLevels, achievements, achievementMilestones, dailyTasks);
    metrics.left += report.leftUnserved;
    metrics.craftedOk += report.crafted.filter((item) => item.ok).length;
    metrics.craftedFail += report.crafted.filter((item) => !item.ok).length;
    trackDay(day);
    days.push({ day: state.day, money: state.money, level: state.shopLevel, realm: Game.realmName(state), note: "迁店" });
    continue;
  }

  tryHire();
  tryBuild();
  tryBuyDecor();
  tryTrain();
  state.events.pending = Game.rollDailyEvents(state, events, shopLevels, sects);
  resolveEvents();
  Game.refreshAuctions(state, auctions, goods, shopLevels);
  Game.refreshCommissions(state, commissions, shopLevels, goods);
  handleCommissions();
  tryCraft();
  handleAuction();
  handleConsignment();
  sellDay();
  claimDaily();

  const report = Game.endDay(state, goods, shopLevels, recipes, buildings, sects, story, rivals, endingData, employeeLevels, achievements, achievementMilestones, dailyTasks);
  metrics.left += report.leftUnserved;
  metrics.craftedOk += report.crafted.filter((item) => item.ok).length;
  metrics.craftedFail += report.crafted.filter((item) => !item.ok).length;

  let upgrade = Game.upgradeShop(state, goods, shopLevels);
  while (upgrade.ok) upgrade = Game.upgradeShop(state, goods, shopLevels);
  tryBreakthrough();
  // 曲线打点放在突破之后：否则当天达成的 realm15 会漏记（M12-2-4）。
  trackDay(day);

  days.push({
    day: state.day,
    money: state.money,
    level: state.shopLevel,
    realm: Game.realmName(state),
    employees: state.employees.length,
    region: state.region.current,
  });
  if (process.env.DEBUG_DAY) {
    console.log("DEBUG_DAY " + JSON.stringify({
      day: state.day,
      money: state.money,
      revenue: state.totals.revenue,
      cost: state.totals.cost,
      restock: state.totals.restock,
      wages: state.totals.wages,
      tax: state.totals.tax,
      rent: state.totals.rent,
      crafted: state.totals.crafted,
      deals: metrics.deals,
      consignment: state.totals.consignment,
      auctionSpend: state.totals.auctionSpend,
      employees: state.employees.length,
      alchemy: state.production.alchemy.level,
      forge: state.production.forge.level,
      storyStep: state.story.step,
      share: state.market.share,
    }));
  }
}

const checkpoints = days.filter((item) =>
  [10, 20, 30, 40, 50, 60, 70, 80, 90, 100].includes(item.day - 1) ||
  (item.day - 1 > 100 && (item.day - 1) % 20 === 0) ||
  item.note);

const finalEnding = Endings.endingStatus(state, endingData);
let chosenEnding = "";
if (state.story.step >= story.length) {
  const preferred = finalEnding.endings.find((item) => item.id === "ending_merchant" && item.unlocked)
    ?? finalEnding.endings.find((item) => item.unlocked);
  if (preferred) {
    const picked = Endings.chooseEnding(state, preferred.id, endingData);
    if (picked.ok) chosenEnding = preferred.id;
  }
}
console.log("最终：", {
  天数: state.day,
  铺子: state.shopLevel,
  境界: Game.realmName(state),
  灵石: state.money,
  修为: state.cultivation,
  地区: state.region.current,
  雇员: state.employees.map((item) => `${item.name}(${item.role})`).join("、"),
  建筑: `炼丹房 Lv.${state.production.alchemy.level} / 炼器房 Lv.${state.production.forge.level}`,
});
console.log("累计：", {
  成交: metrics.deals,
  迟到: state.totals.left,
  代接: state.totals.autoServed,
  营业额: state.totals.revenue,
  成本: state.totals.cost,
  备货: state.totals.restock,
  工资: state.totals.wages,
  税: state.totals.tax,
  租金: state.totals.rent,
  炼制: state.totals.crafted,
  拍卖支出: state.totals.auctionSpend,
  寄卖实收: state.totals.consignment,
  委托报酬: state.totals.commissionReward,
  事件: state.events.history.length,
});
console.log("节点：");
for (const item of checkpoints) console.log(item);
console.log("STORY_TIMELINE " + JSON.stringify(storyTimeline));
console.log("MARKET_MARKS " + JSON.stringify(marketMarks));
console.log("CURVE_MARKS " + JSON.stringify(curveMarks));
console.log("日现金流：", days.map((item) => item.money));
console.log("FACTION_SUMMARY " + JSON.stringify({
  faction: factionId || "none",
  seed,
  day: state.day,
  money: state.money,
  level: state.shopLevel,
  realm: Game.realmName(state),
  cultivation: state.cultivation,
  reputation: state.reputation,
  deals: metrics.deals,
  left: state.totals.left,
  autoServed: state.totals.autoServed,
  revenue: state.totals.revenue,
  cost: state.totals.cost,
  restock: state.totals.restock,
  wages: state.totals.wages,
  tax: state.totals.tax,
  rent: state.totals.rent,
  crafted: state.totals.crafted,
  alchemy: state.production.alchemy.level,
  forge: state.production.forge.level,
  auctionSpend: state.totals.auctionSpend,
  consignment: state.totals.consignment,
  commissionReward: state.totals.commissionReward,
  events: state.events.history.length,
  region: state.region.current,
  storyStep: state.story.step,
  storyCompleted: state.story.completed.length,
  storyFlags: state.story.flags.length,
  sectFavor: state.sect.favor,
  auctionWins: state.totals.auctionWins,
  marketShare: state.market.share,
  marketBest: state.market.best,
  marketDays: state.market.history.length,
  ending: chosenEnding,
  endingUnlocked: finalEnding.unlockedCount,
  seenEndings: state.legacy.endings.length,
  legacyRuns: state.legacy.runs,
  achievements: state.achievements.unlocked.length,
  achievementMilestones: state.achievements.milestones.length,
  decorations: state.decorations.owned.length,
}));
if (process.env.GOODS_STATS) {
  const rows = [...goodsStats.entries()]
    .map(([id, value]) => ({ id, count: value.count, revenue: value.revenue }))
    .sort((a, b) => b.revenue - a.revenue);
  console.log("GOODS_STATS " + JSON.stringify(rows));
}

// ────────────────────────── 阈值断言（M12-2-4）──────────────────────────
// 用 ASSERT_THRESHOLDS=1 开启；不开启时只输出指标，保持 parity 夹具流程不变。
// 阈值来源：docs/ROADMAP.md §二「改动前后必须对照的基线数据」。
if (process.env.ASSERT_THRESHOLDS) {
  const windowDays = totalDays;
  const checks = [];

  // 100 天窗口的检查（只在 DAYS>=100 时生效）
  if (windowDays >= 100) {
    checks.push({
      name: "100 天主线步数 ≥ 12",
      pass: state.story.step >= 12,
      actual: state.story.step,
      expect: "≥ 12",
    });
    // 现金口径：加上已投入的突破成本。突破是「把钱换成境界」的主动投资，
    // 若只看剩余现金，会在「恰好于窗口内突破」时误判为经营恶化（M13-2 实测）。
    const breakthroughSpent = Game.REALMS.slice(1, state.realmIndex + 1)
      .reduce((sum, realm) => sum + Number(realm.cost ?? 0), 0);
    const operatingCash = state.money + breakthroughSpent;
    checks.push({
      name: "100 天经营现金（含突破投入）≥ 60000",
      pass: operatingCash >= 60000,
      actual: `${operatingCash}（现金 ${state.money} + 突破 ${breakthroughSpent}）`,
      expect: "≥ 60000",
    });
    checks.push({
      name: "100 天成就 ≥ 30",
      pass: state.achievements.unlocked.length >= 30,
      actual: state.achievements.unlocked.length,
      expect: "≥ 30",
    });
    checks.push({
      name: "100 天委托收益 ≥ 4000",
      pass: state.totals.commissionReward >= 4000,
      actual: state.totals.commissionReward,
      expect: "≥ 4000",
    });
  }

  // 160 天窗口的检查（只在 DAYS>=160 时生效）
  if (windowDays >= 160) {
    checks.push({
      name: "160 天主线全通（18 步）",
      pass: state.story.step >= 18,
      actual: state.story.step,
      expect: "≥ 18",
    });
    checks.push({
      name: "160 天成就 ≥ 42",
      pass: state.achievements.unlocked.length >= 42,
      actual: state.achievements.unlocked.length,
      expect: "≥ 42",
    });
    checks.push({
      name: "元婴初期（realm15）≤ 第 125 天",
      pass: curveMarks.realm15 > 0 && curveMarks.realm15 <= 125,
      actual: curveMarks.realm15 || "未达成",
      expect: "≤ 125",
    });
    checks.push({
      name: "160 天终局现金 ≥ 120000",
      pass: state.money >= 120000,
      actual: state.money,
      expect: "≥ 120000",
    });
    checks.push({
      name: "160 天至少解锁 1 个结局",
      pass: Endings.endingStatus(state, endingData).unlockedCount >= 1,
      actual: Endings.endingStatus(state, endingData).unlockedCount,
      expect: "≥ 1",
    });
  }

  let failed = 0;
  for (const check of checks) {
    if (check.pass) {
      console.log(`THRESHOLD PASS ${check.name}（实际 ${check.actual}）`);
    } else {
      failed += 1;
      console.log(`THRESHOLD FAIL ${check.name}（实际 ${check.actual}，期望 ${check.expect}）`);
    }
  }
  console.log(`THRESHOLD SUMMARY ${checks.length - failed}/${checks.length} passed`);
  if (failed > 0) process.exitCode = 1;
}