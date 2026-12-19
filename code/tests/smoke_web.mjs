/**
 * Web 版冒烟测试（Node 直接跑，不需要浏览器）
 *
 *   node code/tests/smoke_web.mjs
 *
 * 覆盖：数据完整性、客流确定性、价格边界、预算生效、议价四分支、
 *      按昨日销量补货、店铺升级、货品解锁、时辰/排队/雇员、100 天经营、
 *      骚扰事件/修为威慑、拍卖/委托/寄卖、地区迁店、主线目标、坊市份额、三结局、雇员属性与培养、成就与阶段奖励、每日任务、装修、存档 v19 与旧档迁移。
 */

import { readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import * as Game from "../web/game.mjs";
import * as Story from "../web/story.mjs";
import * as Market from "../web/market.mjs";
import * as Endings from "../web/endings.mjs";
import * as Achievements from "../web/achievements.mjs";
import * as Daily from "../web/daily.mjs";
import * as Decorations from "../web/decorations.mjs";
import { shopSceneSvg } from "../web/art.mjs";
import * as SaveStore from "../web/save_store.mjs";
import { portraitSvg, shopSvg, goodsIconSvg } from "../web/art.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const DATA_ROOT = path.resolve(HERE, "..", "data");

const goodsJson = JSON.parse(readFileSync(path.join(DATA_ROOT, "goods.json"), "utf8"));
const factionGoodsJson = JSON.parse(readFileSync(path.join(DATA_ROOT, "faction_goods.json"), "utf8"));
const customers = JSON.parse(readFileSync(path.join(DATA_ROOT, "customers.json"), "utf8"));
const shopLevels = JSON.parse(readFileSync(path.join(DATA_ROOT, "shop_levels.json"), "utf8"));
const employeeTemplates = JSON.parse(readFileSync(path.join(DATA_ROOT, "employees.json"), "utf8"));
const employeeTraits = JSON.parse(readFileSync(path.join(DATA_ROOT, "employee_traits.json"), "utf8"));
const employeeLevels = JSON.parse(readFileSync(path.join(DATA_ROOT, "employee_levels.json"), "utf8"));
const achievements = JSON.parse(readFileSync(path.join(DATA_ROOT, "achievements.json"), "utf8"));
const decorations = JSON.parse(readFileSync(path.join(DATA_ROOT, "decorations.json"), "utf8"));
const achievementMilestones = JSON.parse(readFileSync(path.join(DATA_ROOT, "achievement_milestones.json"), "utf8"));
const dailyTaskDefs = JSON.parse(readFileSync(path.join(DATA_ROOT, "daily_tasks.json"), "utf8"));
const buildings = JSON.parse(readFileSync(path.join(DATA_ROOT, "buildings.json"), "utf8"));
const recipes = JSON.parse(readFileSync(path.join(DATA_ROOT, "recipes.json"), "utf8"));
const sects = JSON.parse(readFileSync(path.join(DATA_ROOT, "sects.json"), "utf8"));
const eventTemplates = JSON.parse(readFileSync(path.join(DATA_ROOT, "events.json"), "utf8"));
const auctionPool = JSON.parse(readFileSync(path.join(DATA_ROOT, "auctions.json"), "utf8"));
const commissionTemplates = JSON.parse(readFileSync(path.join(DATA_ROOT, "commissions.json"), "utf8"));
const regions = JSON.parse(readFileSync(path.join(DATA_ROOT, "regions.json"), "utf8"));
const story = JSON.parse(readFileSync(path.join(DATA_ROOT, "story.json"), "utf8"));
const rivals = JSON.parse(readFileSync(path.join(DATA_ROOT, "rivals.json"), "utf8"));
const endings = JSON.parse(readFileSync(path.join(DATA_ROOT, "endings.json"), "utf8"));
const goodsList = [...Object.values(goodsJson), ...Object.values(factionGoodsJson)];
const goodsById = new Map(goodsList.map((goods) => [goods.id, goods]));
const factions = JSON.parse(readFileSync(path.join(DATA_ROOT, "factions.json"), "utf8"));
const sharedGoods = goodsList.filter((goods) => !Array.isArray(goods.factions) || goods.factions.length === 0);

const failures = [];
function check(condition, message) {
  if (!condition) failures.push(message);
}

// 1. 数据完整性
check(goodsList.length === 99, `货品应为 99 种，实际 ${goodsList.length}`);
check(new Set(goodsList.map((goods) => goods.id)).size === goodsList.length, "货品 id 不应重复");
check(customers.length === 14, `顾客身份应为 14 类，实际 ${customers.length}`);
check(shopLevels.length === 5, `店铺等级应为 5 级，实际 ${shopLevels.length}`);
check(employeeTemplates.length === 13, `雇员模板应为 13 名，实际 ${employeeTemplates.length}`);
check(employeeTraits.length === 6, `雇员特性应为 6 条，实际 ${employeeTraits.length}`);
check(employeeLevels.length === 5, `雇员等级应为 5 级，实际 ${employeeLevels.length}`);
for (let index = 0; index < employeeLevels.length; index += 1) {
  const level = employeeLevels[index];
  check(level.level === index + 1, `雇员等级 ${index + 1} 应连续`);
  check(level.exp >= 0 && level.wage_mult >= 1 && level.attr_cap >= 5, `雇员等级 ${level.level} 数值异常`);
  if (index > 0) {
    check(level.exp > employeeLevels[index - 1].exp, `雇员等级 ${level.level} 经验阈值应递增`);
    check(level.wage_mult >= employeeLevels[index - 1].wage_mult, `雇员等级 ${level.level} 工资倍率应递增`);
  }
}
let levelOneCandidates = 0;
for (const template of employeeTemplates) {
  check(
    Number.isFinite(template.realm_index) && Number.isFinite(template.craft) && Number.isFinite(template.sales),
    `${template.id} 缺少雇员属性`,
  );
  check(template.realm_index >= 0 && template.realm_index <= 16, `${template.id} 修为越界`);
  check(template.craft >= 0 && template.craft <= 5, `${template.id} 炼制越界`);
  check(template.sales >= 0 && template.sales <= 5, `${template.id} 售卖越界`);
  const shop = shopLevels.find((item) => Number(item.level) === Number(template.unlock_shop_level));
  check(template.realm_index <= Number(shop?.employee_realm_cap ?? 14), `${template.id} 修为超过解锁店铺上限`);
  if (Number(template.unlock_shop_level) <= 1) levelOneCandidates += 1;
  for (const traitId of template.traits ?? []) {
    check(employeeTraits.some((trait) => trait.id === traitId), `${template.id} 特性 ${traitId} 不存在`);
  }
}
check(levelOneCandidates >= 1, "Lv.1 应至少有一名可招雇员");
check(shopLevels[4].employee_realm_cap === 14, "Lv.5 可招修为上限应为金丹后期");
check(buildings.length === 2, `建筑应为 2 座，实际 ${buildings.length}`);
check(recipes.length === 32, `配方应为 32 个，实际 ${recipes.length}`);
check(story.length === 18, `主线目标应为 18 个（第一~五章），实际 ${story.length}`);
check(new Set(story.map((step) => step.id)).size === story.length, "主线目标 id 不应重复");
check(story.every((step, index) => index === 0 || Number(step.chapter) >= Number(story[index - 1].chapter)), "主线章节应单调推进");
const storyTypes = new Set([
  "money", "reputation", "shop_level", "realm_index", "day", "total_revenue",
  "total_deals", "total_days", "commission_reward", "employees", "building_level",
  "sect_favor", "flag", "auction_wins", "region_visited", "market_share",
  "cultivation", "ending_ready",
]);
for (const step of story) {
  check(Boolean(step.id && step.title && step.chapter_title), `${step.id ?? "主线"} 缺少标题字段`);
  check(Array.isArray(step.objectives) && step.objectives.length > 0, `${step.id} 应有目标`);
  for (const objective of step.objectives ?? []) {
    check(storyTypes.has(objective.type), `${step.id} 目标类型未知：${objective.type}`);
    check(Number(objective.value) >= 0, `${step.id}/${objective.id} 目标值异常`);
  }
}
check(endings.length === 3, `结局应为 3 个，实际 ${endings.length}`);
check(new Set(endings.map((item) => item.id)).size === endings.length, "结局 id 不应重复");
for (const ending of endings) {
  check(Boolean(ending.id && ending.name && ending.title && ending.desc), `${ending.id ?? "结局"} 缺少文案字段`);
  check(Array.isArray(ending.requirements) && ending.requirements.length > 0, `${ending.id} 应有条件`);
  for (const requirement of ending.requirements ?? []) {
    check(storyTypes.has(requirement.type), `${ending.id} 条件类型未知：${requirement.type}`);
    check(Number(requirement.value) >= 0, `${ending.id}/${requirement.id} 条件值异常`);
  }
}
check(achievements.length === 50, `成就应为 50 个，实际 ${achievements.length}`);
check(new Set(achievements.map((item) => item.id)).size === achievements.length, "成就 id 不应重复");
check(achievements.filter((item) => item.hidden === true).length === 5, "隐藏成就应为 5 个");
check(achievementMilestones.length === 5, `成就阶段奖励应为 5 档，实际 ${achievementMilestones.length}`);
check(dailyTaskDefs.length === 8, `每日任务模板应为 8 条，实际 ${dailyTaskDefs.length}`);
check(decorations.length === 9, `装修项目应为 9 个，实际 ${decorations.length}`);
check(new Set(decorations.map((item) => item.id)).size === decorations.length, "装修 id 不应重复");
for (const item of decorations) {
  check(Boolean(item.id && item.name && item.desc && item.category), `${item.id ?? "装修"} 缺少字段`);
  check(Number(item.cost) > 0 && Number(item.required_level) >= 1, `${item.id} 数值异常`);
  check(item.effects && typeof item.effects === "object", `${item.id} 缺少效果`);
}
for (const task of dailyTaskDefs) {
  check(Boolean(task.id && task.name && task.desc && task.type), `${task.id ?? "任务"} 缺少字段`);
  check(Number(task.value) >= 1 && Number(task.reward) >= 0, `${task.id} 数值异常`);
}
const achievementTypes = new Set([
  ...storyTypes,
  "crafted", "consignment", "auction_spend", "employee_max_level", "employee_max_craft",
  "employee_max_sales", "guards", "alchemists", "forges", "story_completed", "story_flags",
  "ending_seen", "regions_visited", "event_handled", "broke", "all_roles", "unique_traits", "stock_total",
]);
for (const achievement of achievements) {
  check(Boolean(achievement.id && achievement.name && achievement.desc && achievement.category), `${achievement.id ?? "成就"} 缺少字段`);
  check(achievementTypes.has(achievement.type), `${achievement.id} 成就类型未知：${achievement.type}`);
  check(Number(achievement.value) >= 1, `${achievement.id} 成就目标值异常`);
}
check(sects.length === 3, `宗门应为 3 家，实际 ${sects.length}`);
check(new Set(sects.map((sect) => sect.id)).size === sects.length, "宗门 id 不应重复");
for (const sect of sects) {
  check(sect.tax_rate > 0 && sect.tax_rate < 0.2, `${sect.id} 税率异常`);
  check(sect.base_tax >= 0, `${sect.id} 底额异常`);
  check(sect.exempt_realm_index < Game.REALMS.length, `${sect.id} 豁免境界越界`);
  check(sect.support_realm_index < Game.REALMS.length, `${sect.id} 支持境界越界`);
  for (const goodsId of sect.support_goods ?? []) {
    check(Boolean(goodsById.get(goodsId)), `${sect.id} 支持货品 ${goodsId} 不存在`);
  }
}

const expectedCategories = {
  pill: 14, talisman: 13, weapon: 12, artifact: 11, manual: 11, puppet: 9, herb: 10, material: 10, beast: 9,
};
for (const [category, count] of Object.entries(expectedCategories)) {
  const actual = goodsList.filter((goods) => goods.category === category).length;
  check(actual === count, `${category} 应有 ${count} 件，实际 ${actual}`);
}

check(factions.length === 3, `势力应为 3 个，实际 ${factions.length}`);
for (const faction of factions) {
  check(Boolean(faction.id && faction.name && faction.owner_cast), `${faction.id} 势力字段缺失`);
  const exclusive = goodsList.filter((goods) => (goods.factions ?? []).includes(faction.id));
  check(exclusive.length === 3, `${faction.id} 应有 3 件专属货，实际 ${exclusive.length}`);
  check(exclusive.some((goods) => Number(goods.unlock_level) === 1), `${faction.id} 缺少 Lv.1 专属货`);
  for (const goods of exclusive) {
    check(goods.factions.length === 1, `${goods.id} 不应同时属于多个势力`);
  }
}

const immortalGame = Game.newGame(goodsList, shopLevels, 777, "faction_immortal", true);
check(immortalGame.faction.id === "faction_immortal" && immortalGame.faction.chosen, "新档应记录势力");
check(Game.stockOf(immortalGame, "pill_xuanqing_1") > 0, "本势力 Lv.1 专属货应有初始库存");
check(Game.stockOf(immortalGame, "weapon_duangu_1") === 0, "其他势力专属货不应有库存");
check(Game.isAvailable(immortalGame, goodsById.get("pill_xuanqing_1")), "本势力专属货应可用");
check(!Game.isAvailable(immortalGame, goodsById.get("weapon_duangu_1")), "其他势力专属货应不可用");
check(Game.unlockedGoods(immortalGame, goodsList).some((goods) => goods.id === "pill_xuanqing_1"), "货架应包含本势力专属货");
check(!Game.unlockedGoods(immortalGame, goodsList).some((goods) => goods.id === "weapon_duangu_1"), "货架不应包含其他势力专属货");
const immortalPlan = Game.planAutoRestock(immortalGame, goodsList, shopLevels).plan;
check(!immortalPlan.weapon_duangu_1, "自动补货不应补其他势力专属货");
check(!Game.shortageIds(immortalGame, goodsList, shopLevels).has("weapon_duangu_1"), "缺货清单不应包含其他势力专属货");
const beforeOther = Game.stockOf(immortalGame, "weapon_duangu_1");
Game.restockManual(immortalGame, { weapon_duangu_1: 1 }, goodsList, shopLevels);
check(Game.stockOf(immortalGame, "weapon_duangu_1") === beforeOther, "手动进货应拒绝其他势力专属货");
// 主线：初始状态、目标推进、存档往返与旧档默认值
const storyState = Game.newGame(goodsList, shopLevels, 777);
check(storyState.story.step === 0, "新档主线应停在第 1 步");
check(storyState.story.flags.length === 0 && storyState.story.completed.length === 0, "新档主线旗标/完成记录应为空");
const storyStart = Story.storyStatus(storyState, story, endings);
check(storyStart.title === "开门第一单" && storyStart.objectiveCount === 2, "初始主线目标应为开门第一单（2 条）");
check(storyStart.doneCount < storyStart.objectiveCount, "初始主线不应提前整步完成");
storyState.totals.deals = 1;
storyState.money = 520;
const firstStory = Story.syncStory(storyState, story, endings);
check(firstStory.advanced.length === 1 && firstStory.advanced[0].id === "story_1_open", "完成第一单后应推进主线第 1 步");
check(storyState.story.flags.includes("opened"), "推进后应写入 opened 旗标");
check(storyState.story.step === 1, "推进后主线应进入第 2 步");
check(storyState.money === 620, `完成第 1 步应奖励 100 灵石，实际 ${storyState.money}`);
Story.syncStory(storyState, story, endings);
check(storyState.money === 620, "重复同步不应重复发主线奖励");
check(Story.storyStatus(storyState, story, endings).title === "第一笔像样的买卖", "第 2 步标题应同步");

storyState.totals.revenue = 25000;
storyState.totals.deals = 12;
storyState.shopLevel = 3;
storyState.employees = [{ id: "story_employee", role: "clerk" }];
storyState.totals.commissionReward = 600;
storyState.sect.favor = 6;
storyState.production.alchemy.level = 1;
storyState.money = 12000;
const allStory = Story.syncStory(storyState, story, endings);
check(allStory.advanced.length === 5, `补齐条件后应连续推进 5 步，实际 ${allStory.advanced.length}`);
check(storyState.story.step === 6 && storyState.story.completed.length === 6, "主线第一批 6 步应全部完成");
check(storyState.story.flags.includes("chapter1_done"), "第一章完成旗标应写入");
check(allStory.status.finished === false, "第一章完成后主线不应标记 finished");

// 第二章：拍卖、地区、份额
storyState.shopLevel = 4;
storyState.totals.auctionWins = 1;
storyState.region.unlocked = ["region_luoxia", "region_yunhai"];
storyState.reputation = 32;
const chapter2a = Story.syncStory(storyState, story, endings);
check(chapter2a.advanced.length === 2, `拍卖与云海渡应推进 2 步，实际 ${chapter2a.advanced.length}`);
check(storyState.story.step === 8 && storyState.story.flags.includes("yunhai_guest"), "第二章前两步旗标应写入");
storyState.totals.revenue = 90000;
storyState.market.share = 41;
const chapter2b = Story.syncStory(storyState, story, endings);
check(chapter2b.advanced.length === 1 && storyState.story.step === 9, "份额四成应完成第二章");
check(storyState.story.flags.includes("share_40"), "四成份额旗标应写入");

// 第三章：委托、赤砂城、六成
storyState.totals.commissionReward = 3200;
storyState.sect.favor = 9;
storyState.region.unlocked.push("region_chisha");
storyState.day = 55;
storyState.market.share = 61;
storyState.market.history = [{ day: 55, revenue: 6100, rival: 3900 }];
storyState.shopLevel = 5;
const chapter3 = Story.syncStory(storyState, story, endings);
check(chapter3.advanced.length === 3, `第三章应连续推进 3 步，实际 ${chapter3.advanced.length}`);
check(storyState.story.step === 12 && storyState.story.completed.length === 12, "第一~三章 12 步应全部完成");
check(storyState.story.flags.includes("chapter3_done"), "第三章完成旗标应写入");
check(chapter3.status.finished === false, "第三章完成后主线仍应继续");

// 第四章：元婴积淀、万通旧账、九洲货路
storyState.cultivation = 250000;
storyState.production.alchemy.level = 4;
storyState.totals.commissionReward = 4500;
storyState.sect.favor = 20;
storyState.totals.days = 100;
storyState.day = 101;
const chapter4 = Story.syncStory(storyState, story, endings);
check(chapter4.advanced.length === 3, `第四章应连续推进 3 步，实际 ${chapter4.advanced.length}`);
check(storyState.story.step === 15, "第四章完成后应进入第 16 步");
for (const flag of ["nascent_prep", "wantong_ledger", "jiuzhou_route"]) {
  check(storyState.story.flags.includes(flag), `第四章旗标 ${flag} 应写入`);
}
check(chapter4.status.finished === false, "第四章完成后主线仍应继续");

// 第五章：元婴、万宝阁主、择道
storyState.realmIndex = 15;
storyState.cultivation = 300000;
storyState.totals.revenue = 2000000;
storyState.market.share = 80;
storyState.market.history = [{ day: 151, revenue: 8000, rival: 2000 }];
storyState.sect.favor = 26;
storyState.totals.days = 150;
storyState.day = 151;
const chapter5 = Story.syncStory(storyState, story, endings);
check(chapter5.advanced.length === 3, `第五章应连续推进 3 步，实际 ${chapter5.advanced.length}`);
check(storyState.story.step === 18 && storyState.story.completed.length === 18, "第一~五章 18 步应全部完成");
check(storyState.story.flags.includes("chapter5_done"), "第五章完成旗标应写入");
check(chapter5.status.finished, "五章完成后 status 应标记 finished");

// 三结局：解锁、择道、二周目继承
const endingState = Endings.endingStatus(storyState, endings);
check(endingState.endings.length === 3 && endingState.unlockedCount === 3, `三个结局应全部解锁，实际 ${endingState.unlockedCount}`);
check(endingState.chosen === "" && endingState.seenCount === 0, "择道前不应有结局记录");
const picked = Endings.chooseEnding(storyState, "ending_merchant", endings);
check(picked.ok && picked.ending.id === "ending_merchant", "条件达成后应能选择结局");
check(storyState.ending.chosen === "ending_merchant" && storyState.ending.day === 151, "结局选择应写入 ending");
check(storyState.legacy.runs === 1 && storyState.legacy.endings.includes("ending_merchant"), "择道应写入 legacy");
check(!Endings.chooseEnding(storyState, "ending_ascend", endings).ok, "本局已择道后不应改选");
const lockedEnding = Endings.chooseEnding(Game.newGame(goodsList, shopLevels, 321), "ending_merchant", endings);
check(!lockedEnding.ok && lockedEnding.reason.includes("条件"), "条件未达成时不应选择结局");

const storySave = Game.deserialize(Game.serialize(storyState), goodsList, shopLevels);
check(storySave?.story?.step === 18, "存档往返应保留主线进度");
check(storySave?.story?.flags?.includes("chapter5_done"), "存档往返应保留主线旗标");
check(storySave?.market?.share === 80, "存档往返应保留坊市份额");
check(storySave?.market?.history?.length === 1, "存档往返应保留份额历史");
check(storySave?.ending?.chosen === "ending_merchant", "存档往返应保留结局选择");
check(storySave?.legacy?.runs === 1 && storySave?.legacy?.endings?.includes("ending_merchant"), "存档往返应保留二周目记录");
const legacyNoStory = Game.deserialize({ version: 12, state: { day: 3, money: 800 } }, goodsList, shopLevels);
check(legacyNoStory?.story?.step === 0, "旧档无 story 字段时应从第 1 步开始");
check(legacyNoStory?.market?.share === 0, "旧档无 market 字段时份额应为 0");
check(legacyNoStory?.ending?.chosen === "" && legacyNoStory?.legacy?.runs === 0, "旧档无结局字段时应未通关、无继承");
const dirtyStory = Story.sanitizeStory({ step: -4, flags: ["a", "a", ""], completed: ["x", "x"] });
check(dirtyStory.step === 0 && dirtyStory.flags.length === 1 && dirtyStory.completed.length === 1, "主线存档字段应去重并夹取步数");
const dirtyEnding = Endings.sanitizeEnding({ chosen: 7, day: -3 });
check(dirtyEnding.chosen === "7" && dirtyEnding.day === 0, "结局存档字段应夹取天数并转字符串");
const dirtyLegacy = Endings.sanitizeLegacy({ runs: -2, endings: ["a", "a", ""] });
check(dirtyLegacy.runs === 0 && dirtyLegacy.endings.length === 1, "二周目记录应去重并夹取次数");

const plusState = Game.newGame(goodsList, shopLevels, 4321, "faction_immortal", true, storyState.legacy);
check(plusState.reputation === 15, `二周目开局声望应为 15，实际 ${plusState.reputation}`);
check(plusState.legacy.runs === 1 && plusState.legacy.endings.includes("ending_merchant"), "二周目应继承结局记录");
check(plusState.story.step === 0 && plusState.market.history.length === 0 && plusState.ending.chosen === "", "二周目应重置经营与结局进度");
check(plusState.shopLevel === 1 && plusState.money === 500, "二周目不应继承灵石与铺子等级");

// M10-B 全局结局图鉴：跨存档保存、合并、清空
const galleryMem = SaveStore.createMemoryStorage();
check(SaveStore.readLegacy(galleryMem).runs === 0, "新环境图鉴应为空");
SaveStore.recordLegacy({ runs: 1, endings: ["ending_ascend"] }, galleryMem);
const legacyAfterFirst = SaveStore.readLegacy(galleryMem);
check(legacyAfterFirst.runs === 1 && legacyAfterFirst.endings.includes("ending_ascend"), "图鉴应记录首个结局");
SaveStore.recordLegacy({ runs: 2, endings: ["ending_merchant"] }, galleryMem);
const legacyAfterSecond = SaveStore.readLegacy(galleryMem);
check(legacyAfterSecond.runs === 2, "图鉴次数应取较大值");
check(legacyAfterSecond.endings.length === 2, "图鉴应合并不同结局");
const mergedLegacy = Endings.mergeLegacy(
  { runs: 1, endings: ["ending_ascend"] },
  { runs: 3, endings: ["ending_ascend", "ending_jiuzhou"] },
);
check(mergedLegacy.runs === 3 && mergedLegacy.endings.length === 2, "结局图鉴合并不应丢记录");
SaveStore.clearLegacy(galleryMem);
check(SaveStore.readLegacy(galleryMem).runs === 0, "图鉴应可清空");

// M10-C 成就：解锁、幂等、日结报告、存档往返
const achState = Game.newGame(goodsList, shopLevels, 94001);
check(achState.achievements.unlocked.length === 0, "新档不应有已解锁成就");
achState.totals.deals = 1;
achState.day = 2;
const firstAch = Achievements.syncAchievements(achState, achievements);
check(firstAch.some((item) => item.id === "ach_first_deal"), "完成第一单应解锁开张成就");
check(Achievements.syncAchievements(achState, achievements).length === 0, "成就解锁应幂等");
achState.totals.deals = 100;
const secondAch = Achievements.syncAchievements(achState, achievements);
check(secondAch.some((item) => item.id === "ach_deals_100"), "100 单应解锁百单成就");
const achStatus = Achievements.achievementStatus(achState, achievements);
check(achStatus.unlockedCount === 2, `已解锁成就应为 2，实际 ${achStatus.unlockedCount}`);
const achSave = Game.deserialize(Game.serialize(achState), goodsList, shopLevels);
check(achSave?.achievements?.unlocked?.length === 2, "存档往返应保留成就");
const oldAchSave = Game.deserialize({ version: 15, state: { day: 3, money: 800 } }, goodsList, shopLevels);
check(oldAchSave?.achievements?.unlocked?.length === 0, "旧档应以空成就开始");
check(oldAchSave?.achievements?.milestones?.length === 0, "旧档应以空阶段奖励开始");

const endAchState = Game.newGame(goodsList, shopLevels, 94002);
endAchState.totals.deals = 1;
const endAchReport = Game.endDay(
  endAchState, goodsList, shopLevels, [], [], [], story, rivals, [], employeeLevels, achievements,
);
check(
  endAchReport.achievements.some((item) => item.id === "ach_first_deal"),
  "日结报告应包含新解锁成就",
);

// 隐藏彩蛋：破产、全岗位、特性收集、满库存、元婴
const hiddenState = Game.newGame(goodsList, shopLevels, 94003);
hiddenState.money = 0;
hiddenState.realmIndex = 16;
hiddenState.inventory = { a: 30, b: 30 };
hiddenState.employees = [
  { id: "h1", role: "clerk", traits: [{ id: "sweet_tongue", effect: "sales", value: 1 }] },
  { id: "h2", role: "guard", traits: [{ id: "tough", effect: "guard_defense", value: 3 }] },
  { id: "h3", role: "alchemist", traits: [{ id: "steady_hand", effect: "craft_success", value: 0.05 }] },
  { id: "h4", role: "forge", traits: [
    { id: "forge_eye", effect: "forge_success", value: 0.05 },
    { id: "herb_sense", effect: "alchemy_success", value: 0.05 },
    { id: "sharp_eye", effect: "auto_serve_price", value: 0.02 },
  ] },
];
const hiddenNew = Achievements.syncAchievements(hiddenState, achievements);
for (const id of [
  "ach_hidden_broke", "ach_hidden_all_roles", "ach_hidden_trait_collector",
  "ach_hidden_stock_full", "ach_hidden_realm_max",
]) {
  check(hiddenNew.some((item) => item.id === id), `隐藏成就 ${id} 应解锁`);
}

// 成就阶段奖励：一次性、补领、存档
const milestoneState = Game.newGame(goodsList, shopLevels, 94006);
milestoneState.money = 0;
milestoneState.achievements.unlocked = Array.from({ length: 10 }, (_, index) => ({ id: `m${index}`, day: 1 }));
const firstMilestone = Achievements.grantAchievementMilestones(milestoneState, achievementMilestones);
check(firstMilestone.length === 1 && firstMilestone[0].count === 10, "10 项应领取第一阶段奖励");
check(milestoneState.money === 1000, "第一阶段奖励应为 1,000 灵石");
check(Achievements.grantAchievementMilestones(milestoneState, achievementMilestones).length === 0, "阶段奖励不应重复领取");
milestoneState.achievements.unlocked.push(
  ...Array.from({ length: 10 }, (_, index) => ({ id: `n${index}`, day: 1 })),
);
const secondMilestone = Achievements.grantAchievementMilestones(milestoneState, achievementMilestones);
check(secondMilestone.length === 1 && secondMilestone[0].count === 20, "20 项应领取第二阶段奖励");
check(milestoneState.money === 4000, `两个阶段累计应为 4,000，实际 ${milestoneState.money}`);
const milestoneSave = Game.deserialize(Game.serialize(milestoneState), goodsList, shopLevels);
check(milestoneSave?.achievements?.milestones?.length === 2, "存档往返应保留阶段奖励记录");

// M11-B 每日任务：确定性生成、领取、重置、存档
const dailyState = Game.newGame(goodsList, shopLevels, 95101);
dailyState.shopLevel = 3;
const generatedA = Daily.generateDaily(dailyState, dailyTaskDefs);
const generatedB = Daily.generateDaily(dailyState, dailyTaskDefs);
check(generatedA.tasks.length === 3, "每日任务应生成 3 条");
check(new Set(generatedA.tasks.map((item) => item.id)).size === 3, "每日任务不应重复");
check(
  JSON.stringify(generatedA.tasks.map((item) => item.id)) === JSON.stringify(generatedB.tasks.map((item) => item.id)),
  "同一天同种子每日任务应一致",
);
dailyState.daily = { day: dailyState.day, tasks: [{ id: "task_deals_8", claimed: false }] };
dailyState.today.deals = 8;
const moneyBeforeDaily = dailyState.money;
const dailyClaim = Daily.claimDailyTask(dailyState, "task_deals_8", dailyTaskDefs);
check(dailyClaim.ok && dailyState.money === moneyBeforeDaily + 200, "完成每日任务应领取 200 灵石");
check(!Daily.claimDailyTask(dailyState, "task_deals_8", dailyTaskDefs).ok, "每日任务不应重复领取");
dailyState.daily.tasks.push({ id: "task_revenue_3000", claimed: false });
dailyState.today.revenue = 100;
check(!Daily.claimDailyTask(dailyState, "task_revenue_3000", dailyTaskDefs).ok, "未完成任务不应领取");
const dailyReport = Game.endDay(
  dailyState, goodsList, shopLevels, [], [], [], story, rivals, [], employeeLevels,
  achievements, achievementMilestones, dailyTaskDefs,
);
check(dailyState.daily.day === dailyState.day, "日结应生成次日任务");
check(dailyState.daily.tasks.length === 3, "次日应重新生成 3 条任务");
check(dailyState.daily.tasks.every((item) => item.claimed === false), "次日任务应全部未领取");
check(dailyReport, "日结应正常返回");
const dailySave = Game.deserialize(Game.serialize(dailyState), goodsList, shopLevels);
check(dailySave?.daily?.tasks?.length === 3, "存档往返应保留每日任务");
const oldDailySave = Game.deserialize({ version: 17, state: { day: 3, money: 800 } }, goodsList, shopLevels);
check(oldDailySave?.daily?.tasks?.length === 0, "旧档应以空每日任务开始");

// M10-D 装修：购置、效果、风格、存档、叠加层
const decorState = Game.newGame(goodsList, shopLevels, 96001);
decorState.shopLevel = 3;
decorState.money = 100000;
const levelGate = Decorations.buyDecoration(decorState, "deco_jade_screen", decorations);
check(!levelGate.ok && levelGate.reason.includes("Lv.5"), "铺子等级不足不应能买高阶装修");
const poorGate = (() => {
  const poor = Game.newGame(goodsList, shopLevels, 96002);
  poor.shopLevel = 5;
  poor.money = 10;
  return Decorations.buyDecoration(poor, "deco_lantern", decorations);
})();
check(!poorGate.ok && poorGate.reason.includes("灵石不足"), "灵石不足不应能买装修");
const firstBuy = Decorations.buyDecoration(decorState, "deco_lantern", decorations);
check(firstBuy.ok && firstBuy.cost === 600, "购置红灯笼应花 600");
check(decorState.money === 99400, "购置后应扣灵石");
check(!Decorations.buyDecoration(decorState, "deco_lantern", decorations).ok, "同一装修不应重复购买");
Decorations.buyDecoration(decorState, "deco_incense", decorations);
const decorSummary = Decorations.decorationSummary(decorState, decorations);
check(decorSummary.ownedCount === 2, "应已购置 2 件装修");
check(Math.abs(decorSummary.budgetBonus - 0.05) < 1e-9, `预算加成应为 5%，实际 ${decorSummary.budgetBonus}`);
check(decorSummary.customerBonus === 1, "客流加成应为 1");
check(decorSummary.waitBonus === 1, "耐心加成应为 1");
check(Decorations.setDecorationStyle(decorState, "jade").ok, "应能切换装修风格");
check(!Decorations.setDecorationStyle(decorState, "unknown").ok, "未知风格应被拒绝");
const plainDecorQueue = Game.buildQueue(customers, 3, 4242, 5, shopLevels);
const decorQueue = Game.buildQueue(
  customers, 3, 4242, 5, shopLevels, decorSummary.waitBonus, null, decorSummary.budgetBonus, decorSummary.customerBonus,
);
check(decorQueue.length === plainDecorQueue.length + 1, "客流加成应多 1 位客人");
const sumDecorBudget = (queue) => queue.reduce((sum, item) => sum + Number(item.budget ?? 0), 0);
check(sumDecorBudget(decorQueue) > sumDecorBudget(plainDecorQueue), "装修预算加成应提高客群预算");
const decorSave = Game.deserialize(Game.serialize(decorState), goodsList, shopLevels);
check(decorSave?.decorations?.owned?.length === 2, "存档往返应保留已购置装修");
check(decorSave?.decorations?.style === "jade", "存档往返应保留装修风格");
const oldDecorSave = Game.deserialize({ version: 18, state: { day: 3, money: 800 } }, goodsList, shopLevels);
check(oldDecorSave?.decorations?.owned?.length === 0, "旧档应以空装修开始");
check(oldDecorSave?.decorations?.style === "classic", "旧档应使用默认风格");
const plainShop = shopSceneSvg(3);
const decoratedShop = shopSceneSvg(3, ["deco_lantern"], "classic");
check(plainShop === shopSceneSvg(3, [], "classic"), "无装修时应与基础店面一致");
check(decoratedShop !== plainShop && decoratedShop.includes("#C8402F"), "有装修时应叠加灯笼图层");

// 坊市份额：按日记账、滚动 7 日、同日幂等、脏档清洗
const marketState = Game.newGame(goodsList, shopLevels, 888);
marketState.day = 1;
marketState.today.revenue = 1000;
Market.recordMarketDay(marketState, rivals);
check(marketState.market.history.length === 1, "收店后应记录 1 天流水");
check(marketState.market.player7 === 1000, "当日玩家流水应计入近 7 日");
check(marketState.market.rival7 === 5000, "万通首日流水应按基准计算");
check(marketState.market.share === 17, `首日份额应按 1000/(1000+5000) 取整，实际 ${marketState.market.share}`);
Market.recordMarketDay(marketState, rivals);
check(marketState.market.history.length === 1, "同日重复记账不应重复");
marketState.day = 2;
marketState.today.revenue = 2000;
Market.recordMarketDay(marketState, rivals);
check(marketState.market.history.length === 2 && marketState.market.player7 === 3000, "第二日应累计近 7 日流水");
check(marketState.market.rival7 === 10004, `两日万通流水应为 5000 + 5004，实际 ${marketState.market.rival7}`);
for (let day = 3; day <= 9; day += 1) {
  marketState.day = day;
  marketState.today.revenue = 1000;
  Market.recordMarketDay(marketState, rivals);
}
check(marketState.market.history.length === 9, "记账应保留完整历史");
check(marketState.market.player7 === 7000, "近 7 日只应统计最近 7 天玩家流水");
const dirtyMarket = Market.sanitizeMarket({
  history: [
    { day: 2, revenue: 300, rival: 100 },
    { day: 2, revenue: 999, rival: 999 },
    { day: 1, revenue: 100, rival: 200 },
  ],
  share: 999,
  best: 42,
});
check(dirtyMarket.history.length === 2 && dirtyMarket.history[0].day === 1, "份额历史应按天去重并排序");
check(dirtyMarket.share === 57 && dirtyMarket.best === 57, `份额应按历史重算并保留最高值，实际 ${dirtyMarket.share}/${dirtyMarket.best}`);

check(employeeTemplates.some((item) => item.role === "alchemist"), "缺少炼丹师模板");
check(employeeTemplates.some((item) => item.role === "forge"), "缺少炼器师模板");
check(employeeTemplates.filter((item) => item.role === "guard").length >= 2, "护卫模板不足 2 名");
check(eventTemplates.length === 24, `事件模板应为 24 个，实际 ${eventTemplates.length}`);
for (const event of eventTemplates) {
  check(Boolean(event.type && event.title && event.desc), `${event.id} 事件字段缺失`);
  check(event.severity >= 1, `${event.id} 严重度异常`);
  check(event.min_shop_level >= 1, `${event.id} 等级门槛异常`);
}
check(auctionPool.length >= 6, `拍品池应至少 6 件，实际 ${auctionPool.length}`);
for (const lot of auctionPool) {
  check(Boolean(goodsById.get(lot.goodsId)), `${lot.id} 拍品货品不存在`);
}
check(commissionTemplates.length >= 4, `委托模板应至少 4 个，实际 ${commissionTemplates.length}`);
for (const template of commissionTemplates) {
  check(template.days > 0 && template.reward > 0, `${template.id} 委托天数/报酬异常`);
  for (const goodsId of Object.keys(template.need ?? {})) {
    check(Boolean(goodsById.get(goodsId)), `${template.id} 委托货物 ${goodsId} 不存在`);
  }
}
check(regions.length === 3, `地区应为 3 个，实际 ${regions.length}`);
for (const region of regions) {
  check(region.unlock_shop_level >= 1 && region.unlock_realm_index >= 0, `${region.id} 解锁条件异常`);
  check(region.rent >= 0 && region.tax_modifier > 0 && region.risk > 0, `${region.id} 地区修正异常`);
}

for (const recipe of recipes) {
  check(Boolean(Game.buildingDef(buildings, recipe.building)), `${recipe.id} 建筑不存在`);
  check(Boolean(goodsById.get(recipe.output)), `${recipe.id} 产出货品不存在`);
  for (const goodsId of Object.keys(recipe.inputs ?? {})) {
    check(Boolean(goodsById.get(goodsId)), `${recipe.id} 材料 ${goodsId} 不存在`);
  }
  check(recipe.success > 0 && recipe.success <= 1, `${recipe.id} 成功率越界`);
  check(recipe.days > 0 && recipe.wage >= 0, `${recipe.id} 天数/工资异常`);

  const outputGoods = goodsById.get(recipe.output);
  const inputCost = Object.entries(recipe.inputs ?? {}).reduce(
    (sum, [goodsId, count]) => sum + Number(goodsById.get(goodsId)?.cost ?? 0) * Number(count),
    0,
  );
  const expectedRevenue = Number(outputGoods?.base_price ?? 0) * Number(recipe.output_count ?? 1) * Number(recipe.success);
  const margin = expectedRevenue - inputCost - Number(recipe.wage ?? 0);
  check(margin > 0, `${recipe.id} 期望毛利应为正，实际 ${margin.toFixed(1)}`);
}

for (const goods of goodsList) {
  check(goods.unlock_level >= 1 && goods.unlock_level <= 5, `${goods.id} 解锁等级越界`);
  check(goods.base_price > goods.cost, `${goods.id} 售价应高于成本`);
}
for (const customer of customers) {
  check(customer.min_shop_level >= 1 && customer.min_shop_level <= 5, `${customer.id} 等级门槛越界`);
  check(Boolean(customer.realm), `${customer.id} 缺少修为展示字段`);
}
for (const level of shopLevels) {
  check(level.stock_cap > 0 && level.customers_per_day > 0, `等级 ${level.level} 配置异常`);
}

// 2. 客流确定性 + 等级过滤
const queueA = Game.buildQueue(customers, 3, 12345, 1, shopLevels);
const queueB = Game.buildQueue(customers, 3, 12345, 1, shopLevels);
check(JSON.stringify(queueA) === JSON.stringify(queueB), "同种子同日期客流应完全一致");
check(queueA.every((guest) => guest.min_shop_level <= 1), "1 级铺子不应出现高阶客人");
const highQueue = Game.buildQueue(customers, 3, 12345, 5, shopLevels);
check(highQueue.length >= 5, `5 级铺子客流应更多，实际 ${highQueue.length}`);

// 3. 价格边界
for (const goods of goodsList) {
  for (let day = 1; day <= 60; day += 1) {
    const price = Game.marketPrice(goods, day, 999);
    if (!(Number.isInteger(price) && price >= 1 && price <= goods.base_price * 2)) {
      check(false, `市价越界：${goods.id} 第 ${day} 天 = ${price}`);
      break;
    }
  }
}

// 4. 预算生效
const poor = { ...customers[0], patienceLeft: 3, annoyed: 0, budget: 40 };
const cheapPill = goodsById.get("pill_huiling_1");
const priceySword = goodsById.get("weapon_qingfeng_1");
check(Game.valueTo(poor, cheapPill, 10) <= 40, "心理价不应超过预算");
const thinWallet = { ...customers[1], patienceLeft: 3, annoyed: 0, budget: 50 };
check(
  Game.evaluate(thinWallet, goodsById.get("pill_yusui_1"), 320, 10).outcome === "cannot_afford",
  "成本超过预算应判定买不起",
);

// 5. 议价分支
const buyer = { ...customers[1], patienceLeft: 4, annoyed: 0 };
buyer.budget = 5000;
const baseValue = Game.valueTo(buyer, cheapPill, 10);
check(baseValue > 0, "心理价应大于 0");
check(Game.evaluate(buyer, cheapPill, Math.round(baseValue * 0.9), 10).outcome === "accept", "低于心理价应成交");

const counterCase = Game.evaluate(buyer, cheapPill, Math.round(baseValue * 1.2), 10);
check(counterCase.outcome === "counter", "略高于心理价应还价");
check(
  counterCase.counter === Math.max(1, Math.round(baseValue * Game.RULES.counterDiscount)),
  `还价应为心理价的 80%，实际 ${counterCase.counter}`,
);
check(counterCase.counter < Math.round(baseValue * 1.2), "还价必须低于玩家报价");

check(Game.evaluate(buyer, cheapPill, Math.round(baseValue * 2), 10).outcome === "reject", "远高于心理价应拒单");
check(Game.evaluate(buyer, priceySword, 100, 10).outcome !== "accept", "不想要的品类不应成交");
check(
  Game.evaluate({ ...buyer, patienceLeft: 1 }, cheapPill, Math.round(baseValue * 1.2), 10).outcome === "reject",
  "耐心为 1 时不应还价",
);

// 6. 补货与库存上限
const fresh = Game.newGame(goodsList, shopLevels, 42);
check(Game.stockOf(fresh, "pill_huiling_1") === 3, "开局库存应等于 1 级上限");
check(Game.stockOf(fresh, "pill_taiyi_1") === 0, "未解锁货品库存应为 0");

fresh.money = 100000;
fresh.inventory.pill_huiling_1 = 0;
const spent = Game.restock(fresh, goodsList, shopLevels);
check(spent > 0, "补货应花钱");
check(Game.stockOf(fresh, "pill_huiling_1") === 1, "无昨日销量时自动补货应补到 1 件（同品类货品变多，摊薄到每件 1）");
check(Game.stockOf(fresh, "pill_huiling_1") < Game.capFor(fresh, shopLevels), "自动补货不应直接补到上限");
check(Game.stockOf(fresh, "pill_taiyi_1") === 0, "锁定货品不应被补货");

// 自动补货按品类昨日销量 + 2，摊到该品类已解锁货品
const demand = Game.newGame(goodsList, shopLevels, 55);
demand.shopLevel = 5;
demand.money = 1e9;
for (const goods of goodsList) demand.inventory[goods.id] = 0;
demand.lastSales = { pill: 10 };
const demandPlan = Game.planAutoRestock(demand, goodsList, shopLevels);
let pillTarget = 0;
for (const [goodsId, count] of Object.entries(demandPlan.plan)) {
  if (goodsById.get(goodsId).category === "pill") pillTarget += count;
}
check(pillTarget === 12, `昨日卖 10 件丹药时目标应为 12 件，实际 ${pillTarget}`);
const demandSpent = Game.restock(demand, goodsList, shopLevels);
check(demandSpent === demandPlan.spent, `按昨日需求的计划花费应与实际一致（${demandPlan.spent} / ${demandSpent}）`);
check(demand.money >= 0, "按昨日需求补货后灵石不得为负");

const broke = Game.newGame(goodsList, shopLevels, 43);
broke.money = 0;
for (const goods of goodsList) broke.inventory[goods.id] = 0;
check(Game.restock(broke, goodsList, shopLevels) === 0, "没钱时不应进货");

// 7. 店铺升级
const climber = Game.newGame(goodsList, shopLevels, 44);
const failMoney = Game.upgradeShop(climber, goodsList, shopLevels);
check(!failMoney.ok, "灵石不足时不应升级成功");

climber.money = 50000;
climber.cultivation = 500;
const upgrade = Game.upgradeShop(climber, goodsList, shopLevels);
check(upgrade.ok, `条件满足时应升级成功：${upgrade.reason ?? ""}`);
check(climber.shopLevel === 2, "升级后应为 2 级");
check(climber.money < 50000, "升级应扣灵石");
const l2Expected = sharedGoods.filter((goods) => Number(goods.unlock_level ?? 1) <= 2).length;
check(
  Game.unlockedGoods(climber, goodsList).length === l2Expected,
  `2 级铺子应解锁 ${l2Expected} 种货，实际 ${Game.unlockedGoods(climber, goodsList).length}`,
);

const lowCult = Game.newGame(goodsList, shopLevels, 45);
lowCult.money = 50000;
lowCult.cultivation = 0;
check(!Game.upgradeShop(lowCult, goodsList, shopLevels).ok, "修为不足时不应升级");

const maxed = Game.newGame(goodsList, shopLevels, 46);
maxed.shopLevel = 5;
maxed.money = 1e9;
maxed.cultivation = 1e6;
check(!Game.upgradeShop(maxed, goodsList, shopLevels).ok, "满级后不应再升级");
check(Game.unlockedGoods(maxed, goodsList).length === sharedGoods.length, "5 级铺子应解锁全部共享货品");

// 7.5 按比例补货（修复"新货抢不到钱"）
const thin = Game.newGame(goodsList, shopLevels, 46);
for (const goods of goodsList) thin.inventory[goods.id] = 0;
thin.money = 200;

const forecast = Game.restockQuote(thin, goodsList, shopLevels);
check(forecast.fullCost === 1308, `1 级补满应需 1308 灵石，实际 ${forecast.fullCost}`);
check(forecast.affordable === false, "灵石不足时应标记未补满");
check(forecast.cost === 200, "预览花费应受现有灵石限制");

const spentThin = Game.restock(thin, goodsList, shopLevels);
check(spentThin <= 200, `补货不得超支，实际 ${spentThin}`);
check(thin.money >= 0, "补货后灵石不得为负");

let stockedKinds = 0;
for (const goods of goodsList) {
  if (Game.stockOf(thin, goods.id) > 0) stockedKinds += 1;
}
check(stockedKinds >= 2, `按比例补货应让多种货都有库存，实际只有 ${stockedKinds} 种`);

const emptied = Game.newGame(goodsList, shopLevels, 47);
for (const goods of goodsList) emptied.inventory[goods.id] = 0;
check(Game.shortageIds(emptied, goodsList, shopLevels).size === 14, "1 级铺子应报 14 种缺货");

// 7.6 购物篮
const shopper = { ...customers[1], patienceLeft: 4, annoyed: 0, budget: 2000, wantCount: 2 };
const basketItems = [
  { goods: goodsById.get("pill_huiling_1") },
  { goods: goodsById.get("pill_juqi_1") },
];

const basketValue = Game.basketValue(shopper, basketItems, 10);
check(basketValue > 0, "整单心理价应大于 0");
check(Game.evaluateBasket(shopper, basketItems, Math.round(basketValue * 0.9), 10).outcome === "accept", "整单低价应成交");

const basketCounter = Game.evaluateBasket(shopper, basketItems, Math.round(basketValue * 1.2), 10);
check(basketCounter.outcome === "counter", "整单略高应还价");
check(
  basketCounter.counter === Math.max(1, Math.round(basketValue * Game.RULES.counterDiscount)),
  `整单还价应为心理价的 80%，实际 ${basketCounter.counter}`,
);

check(Game.evaluateBasket(shopper, [], 100, 10).outcome === "empty", "空篮子不应报价成功");
check(
  Game.evaluateBasket(shopper, [{ goods: goodsById.get("weapon_qingfeng_1") }], 100, 10).outcome === "not_needed",
  "不想要的品类应拒收",
);
check(
  Game.evaluateBasket({ ...shopper, budget: 30 }, basketItems, 60, 10).outcome === "cannot_afford",
  "整单成本超预算应买不起",
);

const dealState = Game.newGame(goodsList, shopLevels, 48);
const moneyBefore = dealState.money;
const stockBefore = Game.stockOf(dealState, "pill_huiling_1");
Game.recordBasketDeal(dealState, basketItems, 100);
check(dealState.money === moneyBefore + 100, `整单成交应入账 100，实际 ${dealState.money - moneyBefore}`);
check(Game.stockOf(dealState, "pill_huiling_1") === stockBefore - 1, "整单成交应逐件扣库存");
check(dealState.today.deals === 2, `成交件数应为 2，实际 ${dealState.today.deals}`);

// 7.7 手动进货
const manual = Game.newGame(goodsList, shopLevels, 49);
manual.money = 1000;
manual.inventory.pill_huiling_1 = 0;
const spentManual = Game.restockManual(manual, { pill_huiling_1: 2, pill_taiyi_1: 5 }, goodsList, shopLevels);
check(Game.stockOf(manual, "pill_huiling_1") === 2, "手动进货应按指定数量补");
check(Game.stockOf(manual, "pill_taiyi_1") === 0, "未解锁货品不应被进货");
check(spentManual === 36, `手动进货应扣 36 灵石，实际 ${spentManual}`);

const capped = Game.newGame(goodsList, shopLevels, 50);
capped.inventory.pill_huiling_1 = 0;
Game.restockManual(capped, { pill_huiling_1: 99 }, goodsList, shopLevels);
check(Game.stockOf(capped, "pill_huiling_1") === Game.capFor(capped, shopLevels), "手动进货不得超过等级上限");

// 7.8 客群权重与境界分层
const mixL1 = Game.crowdMix(customers, 1);
const mixL5 = Game.crowdMix(customers, 5);
check(mixL1.foundation === 0 && mixL1.golden === 0, "1 级铺子不应出现筑基/金丹客");
check(mixL5.foundation + mixL5.golden > mixL5.qi, `5 级铺子高修为客应占多数，实际 ${JSON.stringify(mixL5)}`);

// 7.9 行商生成
const peddlers = JSON.parse(readFileSync(path.join(DATA_ROOT, "peddlers.json"), "utf8"));
check(peddlers.length === 3, `行商模板应为 3 个，实际 ${peddlers.length}`);

const pedState = Game.newGame(goodsList, shopLevels, 1234);
pedState.shopLevel = 3;
let peddler = null;
for (let i = 0; i < 200 && !peddler; i += 1) {
  pedState.day += 1;
  peddler = Game.rollPeddler(pedState, peddlers, goodsList, shopLevels);
}
check(peddler !== null, "200 天内应至少出现一次行商");
if (peddler) {
  check(peddler.items.length >= 1, "行商至少带一件货");
  check(peddler.items[0].price > 0, "行商报价应为正");
  check(["genuine", "fake", "stolen"].includes(peddler.items[0].authenticity), "货源标记非法");
}

// 7.10 行商买卖与风险标记
const buyState = Game.newGame(goodsList, shopLevels, 55);
buyState.money = 100000;
const fakePeddler = { uid: "t", items: [{ goodsId: "weapon_qingfeng_1", price: 100, authenticity: "fake" }] };
const buy = Game.peddlerBuy(buyState, fakePeddler, 0, goodsList);
check(buy.ok && buyState.money === 99900, "买下应扣款");
check(buyState.suspect.weapon_qingfeng_1 === 1, "赝品应记一笔嫌疑");

const stolenState = Game.newGame(goodsList, shopLevels, 56);
stolenState.money = 100000;
const stolenPeddler = { uid: "s", items: [{ goodsId: "weapon_qingfeng_1", price: 100, authenticity: "stolen" }] };
Game.peddlerBuy(stolenState, stolenPeddler, 0, goodsList);
check(stolenState.stolenHeat === 3, "赃物应留下 3 天追查热度");

// 以物易物
const barterState = Game.newGame(goodsList, shopLevels, 57);
barterState.money = 100000;
const tradeItem = { goodsId: "pill_jiuzhuan_1", price: 900, authenticity: "genuine" };
const barterCheck = Game.evaluateBarter(barterState, goodsList, "pill_huiling_1", tradeItem);
check(barterCheck.ok === false || barterCheck.needMoney > 0, "低价换高价应要求补差");
const applied = Game.applyBarter(barterState, { uid: "b", items: [tradeItem] }, 0, "pill_huiling_1", goodsList);
check(applied.ok === true, `补差够时应能成交：${applied.reason ?? ""}`);
check(Game.stockOf(barterState, "pill_jiuzhuan_1") === 1, "换来的货应入库");

// 砍价每件只能一次
const hState = Game.newGame(goodsList, shopLevels, 62);
hState.money = 100000;
const hPeddler = { uid: "h", items: [{ goodsId: "pill_huiling_1", price: 100, authenticity: "genuine" }] };
Game.peddlerHaggle(hState, hPeddler, 0);
check(Game.peddlerHaggle(hState, hPeddler, 0).ok === false, "同一件货不应允许重复砍价");

// 统一补货计划：计划与实际花费必须一致，且不得超支
const planState = Game.newGame(goodsList, shopLevels, 63);
planState.money = 200;
for (const goods of goodsList) planState.inventory[goods.id] = 0;
const planned = Game.planRestock(planState, goodsList, shopLevels);
let planCost = 0;
for (const [goodsId, count] of Object.entries(planned.plan)) {
  planCost += count * Number(goodsById.get(goodsId).cost);
}
check(planCost === planned.spent, `计划花费应与实际一致（${planCost} / ${planned.spent}）`);
check(planCost <= planState.money, "补货计划不应超支");

// 7.11 赝品与赃物的后果
const clean = Game.newGame(goodsList, shopLevels, 59);
check(Game.exposureCheck(clean, goodsById.get("pill_huiling_1")).exposed === false, "没有嫌疑时不应识破");

const suspicious = Game.newGame(goodsList, shopLevels, 60);
suspicious.suspect = { pill_huiling_1: 2 };
let lastSuspect = 2;
for (let d = 1; d <= 20 && lastSuspect > 0; d += 1) {
  suspicious.day = d;
  const result = Game.exposureCheck(suspicious, goodsById.get("pill_huiling_1"));
  check(result.left <= lastSuspect, "嫌疑次数只应减少");
  lastSuspect = result.left;
}

const heatState = Game.newGame(goodsList, shopLevels, 61);
let penalized = 0;
for (let d = 0; d < 20; d += 1) {
  heatState.stolenHeat = 3;
  const report = Game.endDay(heatState, goodsList, shopLevels);
  if (report.stolenPenalty > 0) penalized += 1;
}
check(penalized > 0, "赃物应偶尔被查并按罚灵石");

// 7.12 时辰、排队与雇员
const clock = Game.newGame(goodsList, shopLevels, 70);
check(clock.month === 1, "开局应为第 1 月");
check(clock.timeLeft === 4, "开局应有 4 个时辰");
check(Game.timeSlotsFor(clock, shopLevels) === 4, "无雇员时每日 4 时辰");

const waitState = Game.newGame(goodsList, shopLevels, 71);
const repBefore = waitState.reputation;
waitState.timeLeft = 1;
waitState.queue = [{
  uid: "w1", name: "等待客", realm_tier: "qi", budget: 100,
  want_categories: ["pill"], patienceLeft: 2, waitLeft: 1,
}];
const waitResult = Game.advanceTime(waitState, waitState.queue, goodsList);
check(waitResult.left === 1 && waitResult.queue.length === 0, "等待归零应离开");
check(waitState.timeLeft === 0, "应消耗 1 个时辰");
check(waitState.reputation === repBefore, "超时离开不应扣声望");
check(waitState.today.left === 1, "日统计应记录超时流失");

const hireState = Game.newGame(goodsList, shopLevels, 72);
hireState.shopLevel = 2;
hireState.money = 1000;
const clerkTemplate = employeeTemplates.find((item) => item.role === "clerk");
const hireResult = Game.hireEmployee(hireState, clerkTemplate, shopLevels);
check(hireResult.ok, `应能雇伙计：${hireResult.reason ?? ""}`);
check(hireState.employees.length === 1, "雇员应入列");
check(Game.timeSlotsFor(hireState, shopLevels) === 5, "雇 1 名伙计后应有 5 个时辰");
check(hireState.money === 1000 - clerkTemplate.hire_cost, "招聘应扣费");
const fireResult = Game.fireEmployee(hireState, hireState.employees[0].id);
check(fireResult.ok && hireState.employees.length === 0, "应能解雇");
check(Game.timeSlotsFor(hireState, shopLevels) === 4, "解雇后次日时辰恢复");

const autoState = Game.newGame(goodsList, shopLevels, 73);
autoState.shopLevel = 2;
autoState.money = 1000;
Game.hireEmployee(autoState, clerkTemplate, shopLevels);
autoState.timeLeft = 4;
autoState.queue = [{
  uid: "a1", name: "散修", realm_tier: "qi", budget: 200,
  want_categories: ["pill"], patienceLeft: 3, waitLeft: 1,
}];
const autoResult = Game.advanceTime(autoState, autoState.queue, goodsList);
check(autoResult.served === 1 && autoResult.left === 0, "伙计应代接低阶客");
check(autoState.today.autoServed === 1, "应记代接 1 单");
check(autoState.employees[0].servedToday === 1, "伙计当日代接次数应增加");
check(autoState.money > 1000 - clerkTemplate.hire_cost, "代接应产生收入");

const wageState = Game.newGame(goodsList, shopLevels, 74);
wageState.shopLevel = 2;
wageState.money = 1000;
Game.hireEmployee(wageState, clerkTemplate, shopLevels);
wageState.timeLeft = 0;
const wageReport = Game.endDay(wageState, goodsList, shopLevels);
check(wageReport.wages === clerkTemplate.wage, "日结应扣工资");
check(wageState.timeLeft === Game.timeSlotsFor(wageState, shopLevels), "日结后时辰应重置");
check(wageState.employees[0].servedToday === 0, "次日代接次数应重置");

const brokeStaff = Game.newGame(goodsList, shopLevels, 75);
brokeStaff.shopLevel = 2;
brokeStaff.money = 1000;
Game.hireEmployee(brokeStaff, clerkTemplate, shopLevels);
brokeStaff.money = 0;
brokeStaff.autoRestock = false;
let quitReport = null;
for (let day = 0; day < 3; day += 1) quitReport = Game.endDay(brokeStaff, goodsList, shopLevels);
check(brokeStaff.employees.length === 0, "连续 3 天欠薪应离职");
check(quitReport.quit.length === 1, "日结应报告离职");

// 雇员属性：修为门槛、售卖加成、护卫特性、炼制加成
const capState = Game.newGame(goodsList, shopLevels, 76);
capState.shopLevel = 1;
capState.money = 5000;
const highTemplate = employeeTemplates.find((item) => item.id === "emp_alchemist_03");
const capResult = Game.hireEmployee(
  capState, { ...highTemplate, unlock_shop_level: 1 }, shopLevels, employeeTraits,
);
check(!capResult.ok && capResult.reason.includes("最多可招"), "修为超过铺子上限时招聘应失败");

const salesState = Game.newGame(goodsList, shopLevels, 77);
salesState.shopLevel = 1;
salesState.money = 5000;
const clerk01 = employeeTemplates.find((item) => item.id === "emp_clerk_01");
const salesHire = Game.hireEmployee(salesState, clerk01, shopLevels, employeeTraits);
check(
  salesHire.ok && salesHire.employee.realm_index === 3 && salesHire.employee.traits.length === 1,
  "雇员应带修为与特性",
);
check(Game.employeeSalesTotal(salesState) === 3, "伙计售卖 2 + 嘴甜 1 应为 3");
check(Math.abs(Game.salesBudgetBonus(salesState) - 0.03) < 1e-9, "售卖预算加成应为 3%");
check(Game.queueWaitBonus(salesState) === 1, "1 名伙计等待加成为 1");
const plainQueue = Game.buildQueue(customers, 3, 4242, 5, shopLevels);
const boostedQueue = Game.buildQueue(
  customers, 3, 4242, 5, shopLevels, 0, null, Game.salesBudgetBonus(salesState),
);
const sumBudget = (queue) => queue.reduce((sum, item) => sum + Number(item.budget ?? 0), 0);
check(sumBudget(boostedQueue) > sumBudget(plainQueue), "售卖加成应提高客群预算");

const baseGuardState = Game.newGame(goodsList, shopLevels, 78);
baseGuardState.shopLevel = 2;
baseGuardState.money = 5000;
Game.hireEmployee(
  baseGuardState, employeeTemplates.find((item) => item.id === "emp_guard_01"), shopLevels,
);
const traitGuardState = Game.newGame(goodsList, shopLevels, 78);
traitGuardState.shopLevel = 2;
traitGuardState.money = 5000;
Game.hireEmployee(
  traitGuardState, employeeTemplates.find((item) => item.id === "emp_guard_01"), shopLevels, employeeTraits,
);
check(
  Game.defenseScore(traitGuardState, sects) === Game.defenseScore(baseGuardState, sects) + 3,
  "皮糙肉厚应让护卫防御 +3",
);

const craftTraitState = Game.newGame(goodsList, shopLevels, 79);
craftTraitState.shopLevel = 3;
craftTraitState.money = 20000;
Game.buildCrafting(craftTraitState, "alchemy", buildings);
const alchHire = Game.hireEmployee(
  craftTraitState, employeeTemplates.find((item) => item.id === "emp_alchemist_01"), shopLevels, employeeTraits,
);
check(alchHire.ok, "Lv.3 应能雇炼丹师");
Game.assignEmployee(craftTraitState, alchHire.employee.id, "alchemy", buildings);
const huilingTraitRecipe = recipes.find((item) => item.id === "recipe_huiling_1");
const craftChance = Game.craftSuccessChance(huilingTraitRecipe, alchHire.employee, "alchemy");
check(craftChance > huilingTraitRecipe.success + 0.07, "炼制 3 + 手稳应提高成功率");
check(
  Math.abs(Game.craftExtraOutputChance(alchHire.employee) - 0.105) < 1e-9,
  "炼制 3 的额外产出概率应为 10.5%",
);

// M10 雇员培养：经验、升级、工资、属性上限、每日一次
const trainState = Game.newGame(goodsList, shopLevels, 90);
trainState.shopLevel = 2;
trainState.money = 10000;
const trainClerk = employeeTemplates.find((item) => item.id === "emp_clerk_01");
const trainHire = Game.hireEmployee(trainState, trainClerk, shopLevels, employeeTraits);
check(trainHire.ok, "培养测试应能雇到伙计");
const trainEmployee = trainHire.employee;
const trainCost = Game.employeeTrainCost(trainEmployee, employeeLevels);
check(trainCost === 90, `1 级售卖 2 的培养费应为 90，实际 ${trainCost}`);
const beforeTrainSales = trainEmployee.sales;
const beforeTrainMoney = trainState.money;
const trainResult = Game.trainEmployee(trainState, trainEmployee.id, employeeLevels);
check(trainResult.ok && trainState.money === beforeTrainMoney - trainCost, "培养应扣费");
check(trainEmployee.sales === beforeTrainSales + 1, "培养应提高主属性");
check(trainEmployee.exp === 10 && trainEmployee.trainedToday, "培养应加经验并标记当日");
check(!Game.trainEmployee(trainState, trainEmployee.id, employeeLevels).ok, "每人每天只能培养一次");

trainEmployee.sales = 5;
trainEmployee.trainedToday = false;
check(
  !Game.trainEmployee(trainState, trainEmployee.id, employeeLevels).ok,
  "已达到当前等级属性上限时不应继续培养",
);

const levelState = Game.newGame(goodsList, shopLevels, 91);
levelState.shopLevel = 2;
levelState.money = 10000;
const levelHire = Game.hireEmployee(levelState, trainClerk, shopLevels, employeeTraits);
levelHire.employee.exp = 60;
const promotions = Game.syncEmployeeLevels(levelState, employeeLevels);
check(levelHire.employee.level === 3, "60 经验应升到 Lv.3");
check(levelHire.employee.wage === 31, `Lv.3 工资应为 31，实际 ${levelHire.employee.wage}`);
check(promotions.length === 1 && promotions[0].level === 3, "升级应报告晋升");
check(Game.employeeLevelInfo(levelHire.employee, employeeLevels).attrCap === 6, "Lv.3 属性上限应为 6");

const promoState = Game.newGame(goodsList, shopLevels, 92);
promoState.shopLevel = 2;
promoState.money = 10000;
const promoHire = Game.hireEmployee(promoState, trainClerk, shopLevels, employeeTraits);
promoHire.employee.exp = 14;
const promoReport = Game.endDay(
  promoState, goodsList, shopLevels, [], [], [], story, rivals, [], employeeLevels,
);
check(promoHire.employee.level === 2, "日结在岗经验应触发升级");
check(promoReport.employeePromotions.length === 1, "日结报告应记录晋升");
check(promoHire.employee.trainedToday === false, "日结应重置培养标记");

const guardLevelState = Game.newGame(goodsList, shopLevels, 93);
guardLevelState.shopLevel = 2;
guardLevelState.money = 10000;
const guardLevelHire = Game.hireEmployee(
  guardLevelState, employeeTemplates.find((item) => item.id === "emp_guard_01"), shopLevels, employeeTraits,
);
guardLevelHire.employee.level = 3;
check(Game.guardLevelDefense(guardLevelState) === 2, "护卫等级防御应为等级 - 1");

// 7.13 炼丹房 / 炼器房
const craftState = Game.newGame(goodsList, shopLevels, 80);
check(buildings.find((item) => item.id === "alchemy")?.name === "炼丹房", "炼丹建筑应命名为炼丹房");
check(buildings.find((item) => item.id === "forge")?.name === "炼器房", "炼器建筑应命名为炼器房");

craftState.shopLevel = 1;
craftState.money = 50000;
const levelBlocked = Game.buildCrafting(craftState, "alchemy", buildings);
check(!levelBlocked.ok && levelBlocked.reason.includes("Lv.2"), "铺子 Lv.1 不应能建炼丹房");

craftState.shopLevel = 4;
craftState.money = 100;
const moneyBlocked = Game.buildCrafting(craftState, "alchemy", buildings);
check(!moneyBlocked.ok && moneyBlocked.reason.includes("灵石不足"), "灵石不足不应能建炼丹房");

craftState.money = 50000;
const alchemyBuild = Game.buildCrafting(craftState, "alchemy", buildings);
check(alchemyBuild.ok && craftState.production.alchemy.level === 1, "应能建炼丹房 Lv.1");
const forgeBuild = Game.buildCrafting(craftState, "forge", buildings);
check(forgeBuild.ok && craftState.production.forge.level === 1, "应能建炼器房 Lv.1");
check(Game.buildingSlots(craftState, "alchemy", buildings) === 1, "Lv.1 应有 1 个生产槽");

const juqiRecipe = recipes.find((item) => item.id === "recipe_juqi_1");
const juqiGate = Game.canStartRecipe(craftState, juqiRecipe, goodsList, buildings);
check(!juqiGate.ok && juqiGate.reason.includes("Lv.2"), "炼丹房 Lv.2 前不应能炼聚气散");

const alchemyUp2 = Game.buildCrafting(craftState, "alchemy", buildings);
check(alchemyUp2.ok && craftState.production.alchemy.level === 2, "炼丹房应能升到 Lv.2");
check(Game.buildingSlots(craftState, "alchemy", buildings) === 2, "Lv.2 应有 2 个生产槽");

craftState.inventory.herb_lingzhi_1 = 2;
craftState.inventory.herb_qingxin_1 = 2;
const juqiUnlocked = Game.canStartRecipe(craftState, juqiRecipe, goodsList, buildings);
check(juqiUnlocked.ok, "炼丹房 Lv.2 应解锁聚气散");

const forgeUp2 = Game.buildCrafting(craftState, "forge", buildings);
check(forgeUp2.ok && craftState.production.forge.level === 2, "炼器房应能升到 Lv.2");
const chitongRecipe = recipes.find((item) => item.id === "recipe_chitong_1");
craftState.inventory.material_tongjing_1 = 4;
craftState.inventory.material_lingquan_1 = 1;
const chitongUnlocked = Game.canStartRecipe(craftState, chitongRecipe, goodsList, buildings);
check(chitongUnlocked.ok, "炼器房 Lv.2 应解锁赤铜小钟");
check(
  goodsList.find((item) => item.id === chitongRecipe.output)?.category === "artifact",
  "赤铜小钟应属于法器（法宝）品类",
);

// 7.14 建筑 Lv.4 / Lv.5 与高阶配方
const highState = Game.newGame(goodsList, shopLevels, 82);
highState.shopLevel = 4;
highState.money = 500000;
check(Game.buildCrafting(highState, "alchemy", buildings).ok, "应能建炼丹房 Lv.1");
check(Game.buildCrafting(highState, "alchemy", buildings).ok, "炼丹房应能升到 Lv.2");
check(Game.buildCrafting(highState, "alchemy", buildings).ok, "炼丹房应能升到 Lv.3");
const lv4Gate = Game.buildCrafting(highState, "alchemy", buildings);
check(!lv4Gate.ok && lv4Gate.reason.includes("Lv.5"), "铺子 Lv.4 不应能升炼丹房 Lv.4");

const jiuzhuanRecipe = recipes.find((item) => item.id === "recipe_jiuzhuan_1");
const jiuzhuanGate = Game.canStartRecipe(highState, jiuzhuanRecipe, goodsList, buildings);
check(!jiuzhuanGate.ok && jiuzhuanGate.reason.includes("Lv.4"), "炼丹房 Lv.3 不应能炼九转还魂丹");

highState.shopLevel = 5;
const alchemyLv4 = Game.buildCrafting(highState, "alchemy", buildings);
check(alchemyLv4.ok && highState.production.alchemy.level === 4, "炼丹房应能升到 Lv.4");
check(Game.buildingSlots(highState, "alchemy", buildings) === 4, "Lv.4 应有 4 个生产槽");
highState.inventory.herb_jiuye_1 = 1;
highState.inventory.herb_zizhi_1 = 1;
highState.inventory.material_lingquan_1 = 1;
check(Game.canStartRecipe(highState, jiuzhuanRecipe, goodsList, buildings).ok, "炼丹房 Lv.4 应解锁九转还魂丹");

const alchemyLv5 = Game.buildCrafting(highState, "alchemy", buildings);
check(alchemyLv5.ok && highState.production.alchemy.level === 5, "炼丹房应能升到 Lv.5");
check(Game.buildingSlots(highState, "alchemy", buildings) === 5, "Lv.5 应有 5 个生产槽");
check(Game.nextBuildingLevel(highState, "alchemy", buildings) === null, "炼丹房 Lv.5 后应无下一级");

for (let i = 0; i < 4; i += 1) Game.buildCrafting(highState, "forge", buildings);
check(highState.production.forge.level === 4, "炼器房应能升到 Lv.4");
const jiuxiaoRecipe = recipes.find((item) => item.id === "recipe_jiuxiao_1");
const jiuxiaoGate = Game.canStartRecipe(highState, jiuxiaoRecipe, goodsList, buildings);
check(!jiuxiaoGate.ok && jiuxiaoGate.reason.includes("Lv.5"), "炼器房 Lv.4 不应能炼九霄环佩");
const forgeLv5 = Game.buildCrafting(highState, "forge", buildings);
check(forgeLv5.ok && highState.production.forge.level === 5, "炼器房应能升到 Lv.5");
highState.inventory.material_xingchen_1 = 2;
highState.inventory.material_lingquan_1 = 4;
highState.inventory.herb_ninglu_1 = 2;
check(Game.canStartRecipe(highState, jiuxiaoRecipe, goodsList, buildings).ok, "炼器房 Lv.5 应解锁九霄环佩");
check(
  goodsList.find((item) => item.id === jiuxiaoRecipe.output)?.category === "artifact",
  "九霄环佩应属于法器（法宝）品类",
);

const huilingRecipe = recipes.find((item) => item.id === "recipe_huiling_1");
const missing = Game.canStartRecipe(craftState, huilingRecipe, goodsList, buildings);
check(!missing.ok, "材料不足不应能开工");

craftState.inventory.herb_qingxin_1 = 10;
craftState.inventory.material_lingquan_1 = 5;
const moneyBeforeCraft = craftState.money;
const craftStart = Game.startRecipe(craftState, huilingRecipe, goodsList, buildings);
check(craftStart.ok, `回灵丹应能开工：${craftStart.reason ?? ""}`);
check(craftState.inventory.herb_qingxin_1 === 7, "应扣 3 株清心草");
check(craftState.inventory.material_lingquan_1 === 4, "应扣 1 壶灵泉");
check(craftState.money === moneyBeforeCraft - huilingRecipe.wage, "应扣开工工资");
check(craftState.production.alchemy.queue.length === 1, "应占 1 个生产槽");

check(Game.startRecipe(craftState, huilingRecipe, goodsList, buildings).ok, "第二个槽应能开工");
check(!Game.startRecipe(craftState, huilingRecipe, goodsList, buildings).ok, "槽满后不应能继续开工");

const testRecipeOk = {
  id: "test_craft_ok", name: "测试丹", building: "alchemy", level: 1,
  inputs: { herb_qingxin_1: 1 }, output: "pill_huiling_1",
  output_count: 1, success: 1, days: 1, wage: 0,
};
const testRecipeFail = { ...testRecipeOk, id: "test_craft_fail", success: 0 };

const successState = Game.newGame(goodsList, shopLevels, 81);
successState.shopLevel = 4;
successState.money = 5000;
Game.buildCrafting(successState, "alchemy", buildings);
successState.inventory.herb_qingxin_1 = 5;
Game.startRecipe(successState, testRecipeOk, goodsList, buildings);
const okBefore = Game.stockOf(successState, "pill_huiling_1");
const okDone = Game.advanceProduction(successState, goodsList, shopLevels, [...recipes, testRecipeOk], buildings);
check(okDone.length === 1 && okDone[0].ok && okDone[0].count === 1, "必成功配方应出炉 1 件");
check(Game.stockOf(successState, "pill_huiling_1") === okBefore + 1, "产出应入库");

const failState = Game.newGame(goodsList, shopLevels, 82);
failState.shopLevel = 4;
failState.money = 5000;
Game.buildCrafting(failState, "alchemy", buildings);
failState.inventory.herb_qingxin_1 = 5;
Game.startRecipe(failState, testRecipeFail, goodsList, buildings);
const failBefore = Game.stockOf(failState, "pill_huiling_1");
const failDone = Game.advanceProduction(failState, goodsList, shopLevels, [...recipes, testRecipeFail], buildings);
check(failDone.length === 1 && failDone[0].ok === false, "必失败配方应失败");
check(Game.stockOf(failState, "pill_huiling_1") === failBefore, "失败不应产出");

const endCraftState = Game.newGame(goodsList, shopLevels, 85);
endCraftState.shopLevel = 4;
endCraftState.money = 5000;
Game.buildCrafting(endCraftState, "alchemy", buildings);
endCraftState.inventory.herb_qingxin_1 = 5;
Game.startRecipe(endCraftState, testRecipeOk, goodsList, buildings);
const craftReport = Game.endDay(endCraftState, goodsList, shopLevels, [...recipes, testRecipeOk], buildings);
check(craftReport.crafted.length === 1 && craftReport.crafted[0].ok, "日结应推进生产并报告出炉");

const overState = Game.newGame(goodsList, shopLevels, 86);
overState.shopLevel = 4;
overState.money = 5000;
Game.buildCrafting(overState, "alchemy", buildings);
overState.inventory.herb_qingxin_1 = 5;
overState.inventory.pill_huiling_1 = Game.capFor(overState, shopLevels);
Game.startRecipe(overState, testRecipeOk, goodsList, buildings);
const overDone = Game.advanceProduction(overState, goodsList, shopLevels, [...recipes, testRecipeOk], buildings);
check(overDone.length === 1 && overDone[0].count === 0 && overDone[0].overflow === 1, "仓满时应报告溢出");

const alchemistTemplate = employeeTemplates.find((item) => item.role === "alchemist");
const assignState = Game.newGame(goodsList, shopLevels, 83);
assignState.shopLevel = 4;
assignState.money = 5000;
Game.buildCrafting(assignState, "alchemy", buildings);
Game.buildCrafting(assignState, "forge", buildings);
const hireAlchemist = Game.hireEmployee(assignState, alchemistTemplate, shopLevels);
check(hireAlchemist.ok, "应能雇炼丹师");
const assignOk = Game.assignEmployee(assignState, hireAlchemist.employee.id, "alchemy", buildings);
check(assignOk.ok && assignState.production.alchemy.employeeId === hireAlchemist.employee.id, "炼丹师应能驻店");
const assignWrong = Game.assignEmployee(assignState, hireAlchemist.employee.id, "forge", buildings);
check(!assignWrong.ok, "炼丹师不应能驻炼器房");
check(
  Game.craftSuccessChance(huilingRecipe, hireAlchemist.employee) > huilingRecipe.success,
  "驻店应提高成功率",
);
Game.unassignEmployee(assignState, "alchemy");
check(assignState.production.alchemy.employeeId === null, "应能撤下驻店雇员");

const craftSave = Game.newGame(goodsList, shopLevels, 84);
craftSave.shopLevel = 4;
craftSave.money = 5000;
Game.buildCrafting(craftSave, "alchemy", buildings);
craftSave.inventory.herb_qingxin_1 = 5;
craftSave.inventory.material_lingquan_1 = 5;
Game.startRecipe(craftSave, huilingRecipe, goodsList, buildings);
const restoredCraft = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(craftSave))), goodsList, shopLevels);
check(restoredCraft !== null, "v5 生产存档往返失败");
if (restoredCraft) {
  check(restoredCraft.production.alchemy.level === 1, "v5 存档应保留建筑等级");
  check(restoredCraft.production.alchemy.queue.length === 1, "v5 存档应保留生产队列");
  check(restoredCraft.production.alchemy.queue[0]?.recipeId === huilingRecipe.id, "v5 存档应保留配方");
}

const v4 = Game.deserialize(
  { version: 4, state: { day: 10, money: 500, shopLevel: 2, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(v4 !== null, "v4 存档应能迁移到 v5");
if (v4) {
  check(v4.production.alchemy.level === 0 && v4.production.forge.level === 0, "v4 存档默认没有建筑");
  check(v4.production.alchemy.queue.length === 0, "v4 存档默认没有生产队列");
}

// 7.14 宗门税 / 豁免 / 支持
const taxState = Game.newGame(goodsList, shopLevels, 90);
taxState.day = 30;
taxState.sect.nextTaxDay = 30;
taxState.money = 100000;
taxState.today.revenue = 10000;
taxState.autoRestock = false;
const taxReport = Game.endDay(taxState, goodsList, shopLevels, [], [], sects);
check(taxReport.tax === 500, `1 级太虚宗应缴 500，实际 ${taxReport.tax}`);
check(taxReport.taxPaid === 500, `应实缴 500，实际 ${taxReport.taxPaid}`);
check(taxState.money === 99500, `缴税后灵石应为 99500，实际 ${taxState.money}`);
check(taxState.sect.favor === 5, "按时缴税应加 5 好感");
check(taxState.sect.nextTaxDay === 60, "下次缴税应推到第 60 天");
check(taxState.sect.monthRevenue === 0, "缴税后本月营收应清零");
check(taxState.totals.tax === 500, "累计税赋应记 500");

const exemptState = Game.newGame(goodsList, shopLevels, 91);
exemptState.day = 30;
exemptState.realmIndex = 15;
exemptState.sect.nextTaxDay = 30;
exemptState.money = 1000;
exemptState.today.revenue = 10000;
exemptState.autoRestock = false;
const exemptReport = Game.endDay(exemptState, goodsList, shopLevels, [], [], sects);
check(exemptReport.taxExempt === true && exemptReport.tax === 0, "修为达标应豁免");
check(exemptState.money === 1000, "豁免不应扣灵石");
check(exemptState.sect.favor === 5, "豁免也应加好感");
check(exemptState.sect.supportOffer === null, "元婴初期只豁免，支持要到元婴中期");

const debtState = Game.newGame(goodsList, shopLevels, 92);
debtState.day = 30;
debtState.sect.nextTaxDay = 30;
debtState.money = 100;
debtState.today.revenue = 10000;
debtState.autoRestock = false;
const debtReport = Game.endDay(debtState, goodsList, shopLevels, [], [], sects);
check(debtReport.taxPaid === 100 && debtReport.taxDebt === 400, `首月应欠 400，实际 ${debtReport.taxDebt}`);
check(debtState.money === 0 && debtState.sect.debt === 400, "欠税应入账");
check(debtState.sect.debtMonths === 1, "欠税月数应为 1");
check(debtState.reputation === 5, `欠税应扣 5 声望，实际 ${debtState.reputation}`);

debtState.day = 60;
debtState.sect.nextTaxDay = 60;
debtState.today.revenue = 10000;
const debt2 = Game.endDay(debtState, goodsList, shopLevels, [], [], sects);
check(debt2.taxDebt === 900, `第二月应累计欠 900，实际 ${debt2.taxDebt}`);
check(debtState.sect.debtMonths === 2, "欠税月数应为 2");
check(Game.sectSupportLocked(debtState), "连续两月欠税应停支持");
debtState.money = 1000;
const debtPaid = Game.paySectDebt(debtState);
check(debtPaid.ok && debtState.sect.debt === 0, "补缴后欠税应清零");
check(!Game.sectSupportLocked(debtState), "补清后应恢复支持");

const supportState = Game.newGame(goodsList, shopLevels, 93);
supportState.shopLevel = 4;
supportState.realmIndex = 16;
supportState.day = 30;
supportState.sect.nextTaxDay = 30;
supportState.money = 100000;
supportState.today.revenue = 10000;
supportState.autoRestock = false;
const supportReport = Game.endDay(supportState, goodsList, shopLevels, [], [], sects);
check(supportReport.supportOffer === true, "缴税日应刷新宗门供货");
const offer = supportState.sect.supportOffer;
check(Boolean(offer), "应有七折供货");
const offerStockBefore = Game.stockOf(supportState, offer.goodsId);
const bought = Game.buySectSupport(supportState, goodsList, shopLevels, sects);
check(bought.ok, `应能购入宗门供货：${bought.reason ?? ""}`);
check(supportState.money === 100000 - offer.price, "购入应扣七折价");
check(Game.stockOf(supportState, offer.goodsId) === offerStockBefore + 1, "供货应入库");
check(supportState.sect.supportOffer === null, "购入后供货应清空");
check(supportState.sect.favor === 7, `豁免 +5、购入 +2，好感应为 7，实际 ${supportState.sect.favor}`);

const switchState = Game.newGame(goodsList, shopLevels, 94);
switchState.shopLevel = 2;
switchState.money = 1000;
const switched = Game.switchSect(switchState, "sect_sanxiu", sects);
check(switched.ok && switchState.sect.id === "sect_sanxiu", "应能改投散修盟");
check(switchState.money === 1000 - Game.RULES.sectSwitchCost, "改投应扣灵石");
check(switchState.sect.switched === true, "应记录已改投");
check(switchState.sect.nextTaxDay === switchState.day + 30, "改投后税期应重算");
check(!Game.switchSect(switchState, "sect_wantong", sects).ok, "只能改投一次");
const lowShopSwitch = Game.newGame(goodsList, shopLevels, 95);
lowShopSwitch.money = 1000;
check(!Game.switchSect(lowShopSwitch, "sect_sanxiu", sects).ok, "Lv.1 不应能改投");

const sectSave = Game.newGame(goodsList, shopLevels, 96);
sectSave.sect.favor = 12;
sectSave.sect.debt = 300;
sectSave.sect.debtMonths = 1;
sectSave.sect.supportOffer = { goodsId: "pill_taiyi_1", price: 3640 };
const restoredSectState = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(sectSave))), goodsList, shopLevels);
check(restoredSectState !== null, "v6 宗门存档往返失败");
if (restoredSectState) {
  check(restoredSectState.sect.favor === 12, "v6 存档应保留好感");
  check(restoredSectState.sect.debt === 300, "v6 存档应保留欠税");
  check(restoredSectState.sect.supportOffer?.goodsId === "pill_taiyi_1", "v6 存档应保留宗门供货");
}

const v5 = Game.deserialize(
  { version: 5, state: { day: 10, money: 500, shopLevel: 2, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(v5 !== null, "v5 存档应能迁移到 v6");
if (v5) {
  check(v5.sect.id === "sect_taixu" && v5.sect.nextTaxDay === 30, "v5 存档默认太虚宗");
  check(v5.sect.debt === 0 && v5.sect.favor === 0, "v5 存档默认无欠税、无好感");
}

// 7.15 骚扰事件与修为威慑
const lowRealm = Game.newGame(goodsList, shopLevels, 100);
check(Game.eventChanceFactor(lowRealm) === 1, "练气期事件触发率不应降低");
const highRealm = Game.newGame(goodsList, shopLevels, 100);
highRealm.realmIndex = 16;
check(Game.eventChanceFactor(highRealm) < 0.6, "高境界应显著降低事件触发率");

const defState = Game.newGame(goodsList, shopLevels, 101);
defState.reputation = 60;
defState.realmIndex = 6;
const baseDefense = Game.defenseScore(defState, sects);
check(baseDefense === 33, `基础防御应为 33，实际 ${baseDefense}`);
defState.employees = [
  { id: "g1", role: "guard", wage: 40 },
  { id: "g2", role: "guard", wage: 40 },
];
check(Game.defenseScore(defState, sects) === 39, "两名护卫应 +6 防御");

let triggered = null;
for (let seed = 100; seed < 200 && !triggered; seed += 1) {
  const probe = Game.newGame(goodsList, shopLevels, seed);
  probe.shopLevel = 5;
  probe.day = 10;
  probe.employees = [{ id: "g1", role: "guard", wage: 40 }];
  const rolled = Game.rollDailyEvents(probe, eventTemplates, shopLevels, sects);
  if (rolled.length > 0) {
    triggered = { seed, rolled, probe };
  }
}
check(triggered !== null, "100 个事件种子中应至少触发一次");
if (triggered) {
  const repeat = Game.newGame(goodsList, shopLevels, triggered.seed);
  repeat.shopLevel = 5;
  repeat.day = 10;
  repeat.employees = [{ id: "g1", role: "guard", wage: 40 }];
  const again = Game.rollDailyEvents(repeat, eventTemplates, shopLevels, sects);
  check(
    JSON.stringify(again.map((item) => item.eventId)) === JSON.stringify(triggered.rolled.map((item) => item.eventId)),
    "同种子同日期事件应一致",
  );
  check(triggered.rolled.every((item) => item.uid && item.title && item.severity), "事件实例字段缺失");
}

const payState = Game.newGame(goodsList, shopLevels, 102);
payState.shopLevel = 1;
payState.money = 1000;
payState.events.pending = [{
  uid: "e-pay", eventId: "evt_rumor", type: "rumor", title: "坊市流言", desc: "测试",
  severity: 1, targetEmployeeId: null,
  pay_cost_base: 100, pay_cost_per_level: 50,
  money_loss_base: 0, money_loss_per_level: 0, rep_loss_base: 4, rep_loss_per_level: 1,
}];
const payCost = Game.eventPayCost(payState, payState.events.pending[0]);
check(payCost === 150, `1 级破财价应为 150，实际 ${payCost}`);
const payResult = Game.resolveEvent(payState, "e-pay", "pay", sects, shopLevels);
check(payResult.ok && payState.money === 850, "破财消灾应扣钱");
check(payState.events.pending.length === 0 && payState.events.history.length === 1, "事件应转为历史");

const standState = Game.newGame(goodsList, shopLevels, 103);
standState.realmIndex = 16;
standState.reputation = 100;
standState.shopLevel = 1;
standState.employees = [{ id: "g1", role: "guard" }, { id: "g2", role: "guard" }];
standState.events.pending = [{
  uid: "e-stand", eventId: "evt_rumor", type: "rumor", title: "坊市流言", desc: "测试",
  severity: 1, targetEmployeeId: null,
}];
const standResult = Game.resolveEvent(standState, "e-stand", "stand", sects, shopLevels);
check(standResult.ok && standResult.outcome === "stood", "高修为 + 护卫应能靠防御解决");

const guardState = Game.newGame(goodsList, shopLevels, 104);
guardState.shopLevel = 1;
guardState.employees = [{ id: "g1", role: "guard" }, { id: "g2", role: "guard" }];
guardState.events.pending = [{
  uid: "e-guard", eventId: "evt_rumor", type: "rumor", title: "坊市流言", desc: "测试",
  severity: 1, targetEmployeeId: null,
}];
const guardResult = Game.resolveEvent(guardState, "e-guard", "guard", sects, shopLevels);
check(guardResult.ok && guardResult.outcome === "guarded", "让护卫处理应成功");

const eventFailState = Game.newGame(goodsList, shopLevels, 105);
eventFailState.shopLevel = 5;
eventFailState.money = 1000;
eventFailState.events.pending = [{
  uid: "e-fail", eventId: "evt_extort", type: "extort", title: "坏修士勒索", desc: "测试",
  severity: 10, targetEmployeeId: null,
  pay_cost_base: 200, pay_cost_per_level: 120,
  money_loss_base: 250, money_loss_per_level: 150, rep_loss_base: 2, rep_loss_per_level: 0,
}];
const failResult = Game.resolveEvent(eventFailState, "e-fail", "stand", sects, shopLevels);
check(failResult.ok && failResult.outcome === "failed", "低防御应失败");
check(eventFailState.money < 1000, "失败应造成损失");

const sectResolveState = Game.newGame(goodsList, shopLevels, 106);
sectResolveState.shopLevel = 1;
sectResolveState.sect.favor = 10;
sectResolveState.events.pending = [{
  uid: "e-sect", eventId: "evt_extort", type: "extort", title: "坏修士勒索", desc: "测试",
  severity: 2, targetEmployeeId: null,
}];
const sectResolve = Game.resolveEvent(sectResolveState, "e-sect", "sect", sects, shopLevels);
check(sectResolve.ok && sectResolve.outcome === "sect", "请宗门出面应解决");
check(sectResolveState.sect.favor === 0, "请宗门出面应扣 10 好感");

const poachState = Game.newGame(goodsList, shopLevels, 107);
poachState.shopLevel = 2;
poachState.money = 1000;
const poachTarget = employeeTemplates.find((item) => item.role === "clerk");
Game.hireEmployee(poachState, poachTarget, shopLevels);
const poachEmployeeId = poachState.employees[0].id;
poachState.events.pending = [{
  uid: "e-poach", eventId: "evt_poach", type: "poach", title: "同行挖角", desc: "测试",
  severity: 10, targetEmployeeId: poachEmployeeId,
}];
const poachPay = Game.resolveEvent(poachState, "e-poach", "pay", sects, shopLevels);
check(poachPay.ok && poachState.employees.length === 1, "花钱应能留住雇员");

const poachFail = Game.newGame(goodsList, shopLevels, 108);
poachFail.shopLevel = 2;
const poachFailEmployee = employeeTemplates.find((item) => item.role === "clerk");
Game.hireEmployee(poachFail, poachFailEmployee, shopLevels);
poachFail.events.pending = [{
  uid: "e-poach-fail", eventId: "evt_poach", type: "poach", title: "同行挖角", desc: "测试",
  severity: 10, targetEmployeeId: poachFail.employees[0].id,
}];
const poachFailResult = Game.resolveEvent(poachFail, "e-poach-fail", "stand", sects, shopLevels);
check(poachFailResult.ok && poachFailResult.outcome === "failed", "低防御应被挖走");
check(poachFail.employees.length === 0, "失败应失去雇员");

const eventSave = Game.newGame(goodsList, shopLevels, 109);
eventSave.events.pending = [{
  uid: "e-save", eventId: "evt_rumor", type: "rumor", title: "坊市流言", desc: "存档测试",
  severity: 1, targetEmployeeId: null,
}];
eventSave.events.history.push({ day: 3, eventId: "evt_rumor", title: "旧事", choice: "pay", outcome: "paid", detail: {} });
const restoredEventState = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(eventSave))), goodsList, shopLevels);
check(restoredEventState !== null, "v7 事件存档往返失败");
if (restoredEventState) {
  check(restoredEventState.events.pending.length === 1, "v7 存档应保留待办事件");
  check(restoredEventState.events.history.length === 1, "v7 存档应保留事件历史");
}

const v6 = Game.deserialize(
  { version: 6, state: { day: 10, money: 500, shopLevel: 2, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(v6 !== null, "v6 存档应能迁移到 v7");
if (v6) check(v6.events.pending.length === 0 && v6.events.history.length === 0, "v6 存档默认没有事件");

// 7.16 拍卖 / 委托 / 寄卖
const auctionState = Game.newGame(goodsList, shopLevels, 110);
auctionState.shopLevel = 4;
auctionState.day = 30;
auctionState.auction.nextDay = 30;
auctionState.money = 100000;
const lots = Game.refreshAuctions(auctionState, auctionPool, goodsList, shopLevels);
check(lots.length === 3, `Lv.4 应生成 3 件拍品，实际 ${lots.length}`);
check(auctionState.auction.nextDay === 60, "下次拍卖应推到第 60 天");
check(lots.every((lot) => goodsById.get(lot.goodsId)), "拍品货品应存在");

const auctionRepeat = Game.newGame(goodsList, shopLevels, 110);
auctionRepeat.shopLevel = 4;
auctionRepeat.day = 30;
auctionRepeat.auction.nextDay = 30;
const lotsRepeat = Game.refreshAuctions(auctionRepeat, auctionPool, goodsList, shopLevels);
check(
  JSON.stringify(lots.map((lot) => lot.goodsId)) === JSON.stringify(lotsRepeat.map((lot) => lot.goodsId)),
  "同种子拍卖应一致",
);
const lowLevelAuction = Game.newGame(goodsList, shopLevels, 111);
lowLevelAuction.shopLevel = 3;
check(Game.refreshAuctions(lowLevelAuction, auctionPool, goodsList, shopLevels).length === 0, "Lv.3 不应有拍卖");

auctionState.auction.lots[0].rivalCap = 1;
const stockBeforeAuction = Game.stockOf(auctionState, auctionState.auction.lots[0].goodsId);
const moneyBeforeAuction = auctionState.money;
const winBid = Game.auctionBid(auctionState, 0, goodsList, shopLevels);
check(winBid.ok && winBid.won === true, "低对手上限应拍下");
check(auctionState.money === moneyBeforeAuction - winBid.total, "拍下应扣含佣总价");
check(auctionState.totals.auctionWins === 1, "拍下后胜场应 +1");
check(winBid.total === Math.round(winBid.bid * 1.1), "成交价应含 10% 佣金");
check(Game.stockOf(auctionState, auctionState.auction.lots[0].goodsId) === stockBeforeAuction + 1, "拍品应入库");
check(!Game.auctionBid(auctionState, 0, goodsList, shopLevels).ok, "已结束拍品不应能再出价");

auctionState.auction.lots[1].rivalCap = 999999;
const moneyBeforeLoss = auctionState.money;
for (let round = 0; round < 3; round += 1) Game.auctionBid(auctionState, 1, goodsList, shopLevels);
check(auctionState.auction.lots[1].status === "lost", "三轮后对手应拍走");
check(auctionState.money === moneyBeforeLoss, "输掉拍卖不应扣钱");

const commissionState = Game.newGame(goodsList, shopLevels, 112);
commissionState.shopLevel = 4;
commissionState.day = 30;
commissionState.commissions.nextDay = 30;
commissionState.autoRestock = false;
const offers = Game.refreshCommissions(commissionState, commissionTemplates, shopLevels, goodsList);
check(offers.length === 2, `应刷新 2 个委托，实际 ${offers.length}`);
check(commissionState.commissions.nextDay === 60, "下次委托应推到第 60 天");

const commissionOffer = offers[0];
const accepted = Game.acceptCommission(commissionState, commissionOffer.uid);
check(accepted.ok && commissionState.commissions.active.length === 1, "应能接下委托");
for (const [goodsId, count] of Object.entries(commissionOffer.need)) {
  commissionState.inventory[goodsId] = Number(count) + 2;
}
const moneyBeforeCommission = commissionState.money;
const favorBeforeCommission = commissionState.sect.favor;
const delivered = Game.deliverCommission(commissionState, commissionOffer.uid, goodsList, sects);
check(delivered.ok && commissionState.commissions.active.length === 0, "应能交付委托");
check(commissionState.money === moneyBeforeCommission + Number(commissionOffer.reward), "交付应得报酬");
check(commissionState.sect.favor === favorBeforeCommission + Number(commissionOffer.favor), "交付应加好感");

const secondOffer = commissionState.commissions.available[0];
Game.acceptCommission(commissionState, secondOffer.uid);
commissionState.commissions.active[0].daysLeft = 1;
const favorBeforeFail = commissionState.sect.favor;
const repBeforeFail = commissionState.reputation;
const failReport = Game.endDay(commissionState, goodsList, shopLevels);
check(failReport.commissions.length === 1, "逾期应报告委托失败");
check(commissionState.commissions.active.length === 0, "逾期委托应移除");
check(commissionState.sect.favor < favorBeforeFail, "逾期应扣宗门好感");
check(commissionState.reputation < repBeforeFail, "逾期应扣声望");

const consignState = Game.newGame(goodsList, shopLevels, 113);
consignState.shopLevel = 4;
consignState.autoRestock = false;
consignState.sect.nextTaxDay = 999;
const consignGoods = "pill_huiling_1";
const stockBeforeConsign = Game.stockOf(consignState, consignGoods);
const listed = Game.listConsignment(consignState, consignGoods, 0.9, goodsList);
check(listed.ok && consignState.consignments.length === 1, "应能寄卖");
check(Game.stockOf(consignState, consignGoods) === stockBeforeConsign - 1, "寄卖应暂时移出库存");
const withdrawn = Game.withdrawConsignment(consignState, listed.consignment.uid, goodsList, shopLevels);
check(withdrawn.ok && consignState.consignments.length === 0, "应能撤回寄卖");
check(Game.stockOf(consignState, consignGoods) === stockBeforeConsign, "撤回应回库");

consignState.inventory.pill_juqi_1 = 2;
const listGoods = goodsList.filter((goods) => Game.stockOf(consignState, goods.id) > 0).slice(0, 4);
for (let i = 0; i < 3; i += 1) {
  check(Game.listConsignment(consignState, listGoods[i].id, 1, goodsList).ok, `第 ${i + 1} 件应能寄卖`);
}
check(!Game.listConsignment(consignState, listGoods[3].id, 1, goodsList).ok, "超过 3 件应不能再寄卖");

const sellState = Game.newGame(goodsList, shopLevels, 114);
sellState.shopLevel = 4;
sellState.autoRestock = false;
sellState.sect.nextTaxDay = 999;
Game.listConsignment(sellState, "pill_huiling_1", 0.9, goodsList);
const moneyBeforeSell = sellState.money;
let consignResult = null;
for (let day = 0; day < 7 && sellState.consignments.length > 0; day += 1) {
  const report = Game.endDay(sellState, goodsList, shopLevels);
  if (report.consignments.length > 0) consignResult = report.consignments[0];
}
check(sellState.consignments.length === 0, "7 天内寄卖应售出或退回");
check(Boolean(consignResult), "应产生寄卖结算结果");
if (consignResult?.ok) {
  check(sellState.money >= moneyBeforeSell, "寄卖售出应增加灵石");
  check(consignResult.net === Math.round(consignResult.price * 0.85), "寄卖应抽佣 15%");
}

const marketSave = Game.newGame(goodsList, shopLevels, 115);
marketSave.auction.lots = [{
  uid: "lot-save", goodsId: "pill_taiyi_1", startPrice: 100, currentBid: 120,
  rivalCap: 300, roundsLeft: 2, status: "open", winner: null, total: 0,
}];
marketSave.consignments = [{ uid: "consign-save", goodsId: "pill_huiling_1", price: 30, daysLeft: 5 }];
marketSave.commissions.available = [{
  uid: "comm-save", commissionId: "comm_pill", title: "宗门急用丹药",
  need: { pill_juqi_1: 3 }, daysLeft: 7, reward: 600, favor: 8,
  penaltyFavor: 4, penaltyRep: 2, status: "open",
}];
const restoredMarket = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(marketSave))), goodsList, shopLevels);
check(restoredMarket !== null, "v8 市场存档往返失败");
if (restoredMarket) {
  check(restoredMarket.auction.lots.length === 1, "v8 存档应保留拍品");
  check(restoredMarket.consignments.length === 1, "v8 存档应保留寄卖");
  check(restoredMarket.commissions.available.length === 1, "v8 存档应保留委托");
}

const v7 = Game.deserialize(
  { version: 7, state: { day: 10, money: 500, shopLevel: 2, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(v7 !== null, "v7 存档应能迁移到 v8");
if (v7) {
  check(v7.auction.lots.length === 0 && v7.consignments.length === 0, "v7 存档默认没有市场内容");
  check(v7.commissions.available.length === 0, "v7 存档默认没有委托");
}

// 7.17 地区与迁店
const regionState = Game.newGame(goodsList, shopLevels, 120);
check(regionState.region.current === "region_luoxia", "开局应在落霞坊市");
check(Game.regionInfo(regionState, regions).name === "落霞坊市", "地区信息应正确");
check(Game.regionLockReason(regionState, regions[1]) !== "", "Lv.1 应锁云海渡");
regionState.shopLevel = 3;
regionState.realmIndex = 9;
check(Game.regionLockReason(regionState, regions[1]) === "", "Lv.3/筑基应解锁云海渡");
regionState.shopLevel = 4;
regionState.realmIndex = 12;
check(Game.regionLockReason(regionState, regions[2]) === "", "Lv.4/金丹应解锁赤砂城");

const travelState = Game.newGame(goodsList, shopLevels, 121);
travelState.shopLevel = 4;
travelState.realmIndex = 12;
travelState.money = 5000;
const travel = Game.travelToRegion(travelState, "region_yunhai", regions, shopLevels);
check(travel.ok && travelState.region.current === "region_yunhai", "应能迁到云海渡");
check(travelState.money === 5000 - regions[1].travel_cost, "迁店应扣路费");
check(travelState.timeLeft === 0, "迁店当天应歇业");
check(travelState.region.unlocked.includes("region_yunhai"), "迁过的地区应记录为已解锁");
check(Game.travelToRegion(travelState, "region_yunhai", regions, shopLevels).ok === false, "同地区不应再迁");
const lowTravel = Game.newGame(goodsList, shopLevels, 122);
lowTravel.money = 5000;
check(!Game.travelToRegion(lowTravel, "region_yunhai", regions, shopLevels).ok, "等级不足不应能迁店");

const baseQueue = Game.buildQueue(customers, 3, 321, 3, shopLevels);
const regionQueue = Game.buildQueue(customers, 3, 321, 3, shopLevels, 0, {
  customerModifier: 1,
  budgetModifier: 1.25,
});
const baseBudgetSum = baseQueue.reduce((sum, guest) => sum + guest.budget, 0);
const regionBudgetSum = regionQueue.reduce((sum, guest) => sum + guest.budget, 0);
check(regionBudgetSum > baseBudgetSum, "地区预算修正应提高客群预算");

const riskState = Game.newGame(goodsList, shopLevels, 123);
riskState.shopLevel = 5;
riskState.region.risk = 1;
const lowRiskChance = Game.dailyEventChance(riskState);
riskState.region.risk = 2;
check(Game.dailyEventChance(riskState) > lowRiskChance, "高风地区应提高事件触发率");

const taxWithRegion = (modifier) => {
  const state = Game.newGame(goodsList, shopLevels, 124);
  state.shopLevel = 1;
  state.day = 30;
  state.sect.nextTaxDay = 30;
  state.money = 100000;
  state.today.revenue = 10000;
  state.region.taxModifier = modifier;
  state.autoRestock = false;
  return Game.endDay(state, goodsList, shopLevels, [], [], sects).tax;
};
check(taxWithRegion(2) === taxWithRegion(1) * 2, "地区税率修正应成比例影响税赋");

const rentState = Game.newGame(goodsList, shopLevels, 125);
rentState.region.rent = 30;
rentState.money = 100;
rentState.sect.nextTaxDay = 999;
rentState.autoRestock = false;
const rentReport = Game.endDay(rentState, goodsList, shopLevels);
check(rentReport.rent === 30 && rentState.money === 70, "日租应在日结扣除");

const regionSave = Game.newGame(goodsList, shopLevels, 126);
regionSave.region = {
  current: "region_yunhai",
  unlocked: ["region_luoxia", "region_yunhai"],
  rent: 30,
  taxModifier: 1.15,
  risk: 1.1,
  customerModifier: 1.2,
  budgetModifier: 1.25,
};
const restoredRegion = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(regionSave))), goodsList, shopLevels);
check(restoredRegion !== null, "v9 地区存档往返失败");
if (restoredRegion) {
  check(restoredRegion.region.current === "region_yunhai", "v9 存档应保留地区");
  check(restoredRegion.region.rent === 30, "v9 存档应保留日租");
}

const v8 = Game.deserialize(
  { version: 8, state: { day: 10, money: 500, shopLevel: 2, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(v8 !== null, "v8 存档应能迁移到 v9");
if (v8) {
  check(v8.region.current === "region_luoxia", "v8 存档默认落霞坊市");
  check(v8.region.rent === 0, "v8 存档默认无租金");
}

// 7.18 手动突破消耗
const breakState = Game.newGame(goodsList, shopLevels, 130);
breakState.realmIndex = 10;
breakState.cultivation = 25000;
breakState.money = 100000;
const canBreak = Game.canBreakthrough(breakState);
check(canBreak.ok && canBreak.next.name === "筑基后期" && canBreak.cost === 6000, "应可突破到筑基后期");
const breakResult = Game.breakthrough(breakState);
check(breakResult.ok && breakState.realmIndex === 11, "突破后境界应提升");
check(breakState.money === 94000, `突破应扣 6000，实际 ${breakState.money}`);
check(!Game.canBreakthrough(breakState).ok, "修为不足时不应继续突破");

const noAuto = Game.newGame(goodsList, shopLevels, 131);
noAuto.realmIndex = 10;
noAuto.cultivation = 30000;
Game.addCultivation(noAuto, 1);
check(noAuto.realmIndex === 10, "修为增加不应自动升境");

const poorBreak = Game.newGame(goodsList, shopLevels, 132);
poorBreak.realmIndex = 10;
poorBreak.cultivation = 25000;
poorBreak.money = 1000;
check(!Game.canBreakthrough(poorBreak).ok, "灵石不足不应能突破");

const maxRealm = Game.newGame(goodsList, shopLevels, 133);
maxRealm.realmIndex = Game.REALMS.length - 1;
check(!Game.canBreakthrough(maxRealm).ok, "最高境界不应能再突破");

// 7.9 悟性（M14-2）：封顶后修为换悟性，加成需真实生效
const insightData = JSON.parse(readFileSync(path.join(HERE, "../data/insights.json"), "utf8"));
const insightState = Game.newGame(goodsList, shopLevels, 140, "", false, null, insightData);
insightState.realmIndex = Game.REALMS.length - 1;
Game.addCultivation(insightState, 120000);
check(Game.canInsight(insightState).ok, "封顶且修为足够应能参悟");
const insightResult = Game.insightOnce(insightState);
check(insightResult.ok, "参悟应成功");
check(insightState.cultivation === 70000, `参悟应扣 50000 修为，实际 ${insightState.cultivation}`);
check(Number(insightState.insight.points) === 1, "参悟应 +1 悟性点");
check(!Game.canInsight(Game.newGame(goodsList, shopLevels, 141)).ok, "未封顶不应能参悟");
// 主线口径：参悟后历史最高修为不变
check(Number(insightState.cultivationPeak) >= 120000, "参悟不应降低历史最高修为");

// 气运加成必须真实生效（防止 state.insightTable 未挂载导致静默失效）
insightState.insight = { points: 0, total: 5, allocated: { insight_luck: 5 } };
insightState.shopLevel = 3;
const chanceWithLuck = Game.dailyEventChance(insightState);
const chanceNoLuck = (() => {
  const plain = Game.newGame(goodsList, shopLevels, 140, "", false, null, insightData);
  plain.shopLevel = 3;
  return Game.dailyEventChance(plain);
})();
check(chanceWithLuck < chanceNoLuck, `气运满点应降低事件概率（${chanceNoLuck} → ${chanceWithLuck}）`);

// 神识加成同理
insightState.insight = { points: 0, total: 5, allocated: { insight_sense: 5 } };
check(Math.abs(Game.insightBonus(insightState, "expose_reduction") - 0.25) < 0.0001, "5 点神识应给 0.25 减免");

// 8. 一百天经营（含升级、时辰与等待）
function tryHireClerks(sim) {
  const slots = Game.employeeSlots(sim, shopLevels);
  if (sim.employees.length >= slots) return;
  const candidates = employeeTemplates
    .filter((template) => template.role === "clerk")
    .filter((template) => !sim.employees.some((employee) => employee.id === template.id))
    .filter((template) => Number(sim.shopLevel) >= Number(template.unlock_shop_level ?? 1))
    .filter((template) => sim.money >= Number(template.hire_cost ?? 0) + 200)
    .sort((a, b) => Number(a.hire_cost ?? 0) - Number(b.hire_cost ?? 0));
  if (candidates.length > 0) Game.hireEmployee(sim, candidates[0], shopLevels);
}

function runSimulation(days, options = {}) {
  const markup = Number(options.markup ?? 0);
  const sim = Game.newGame(goodsList, shopLevels, options.seed ?? 777);
  let dealCount = 0;
  let walkCount = 0;
  let autoServed = 0;
  let leftCount = 0;
  let noStock = 0;
  const capHistory = [];
  const levelLog = [];

  for (let round = 0; round < days; round += 1) {
    if (options.hireClerks) tryHireClerks(sim);
    if (options.events) {
      sim.events.pending = Game.rollDailyEvents(sim, eventTemplates, shopLevels, sects);
      for (const event of [...sim.events.pending]) {
        Game.resolveEvent(sim, event.uid, "stand", sects, shopLevels);
      }
    }
    sim.timeLeft = Game.timeSlotsFor(sim, shopLevels);
    sim.queue = Game.buildQueue(
      customers, sim.day, sim.seed, sim.shopLevel, shopLevels,
      Game.queueWaitBonus(sim), sim.region, Game.salesBudgetBonus(sim),
    );

    while (sim.timeLeft > 0 && sim.queue.length > 0) {
      const customer = sim.queue.shift();
      const time = Game.advanceTime(sim, sim.queue, goodsList);
      sim.queue = time.queue;

      const candidates = goodsList
        .filter((goods) => Game.isUnlocked(goods, sim.shopLevel) && Game.stockOf(sim, goods.id) > 0 && Game.wants(customer, goods))
        .filter((goods) => Game.marketPrice(goods, sim.day, sim.seed) <= Number(customer.budget ?? 0))
        .sort((a, b) => b.base_price - a.base_price);
      if (candidates.length === 0) {
        noStock += 1;
        continue;
      }

      const goods = candidates[0];
      const price = Math.round(Game.marketPrice(goods, sim.day, sim.seed) * (1 + markup));
      const result = Game.evaluate(customer, goods, price, sim.reputation);

      if (result.outcome === "accept") {
        Game.recordDeal(sim, goods, price);
        dealCount += 1;
      } else if (result.outcome === "counter") {
        Game.recordDeal(sim, goods, result.counter);
        dealCount += 1;
      } else {
        customer.patienceLeft -= 1;
        if (customer.patienceLeft <= 0) {
          Game.recordWalkaway(sim);
          walkCount += 1;
        }
      }
    }

    const report = Game.endDay(sim, goodsList, shopLevels, [], [], options.sects ?? [], story, rivals, endings, employeeLevels);
    autoServed += report.autoServed;
    leftCount += report.leftUnserved;
    capHistory.push(Game.capFor(sim, shopLevels));

    let upgradeResult = Game.upgradeShop(sim, goodsList, shopLevels);
    while (upgradeResult.ok) {
      capHistory.push(Game.capFor(sim, shopLevels));
      levelLog.push(`第 ${sim.day} 天升到 Lv.${sim.shopLevel}`);
      upgradeResult = Game.upgradeShop(sim, goodsList, shopLevels);
    }

    const breakCheck = Game.canBreakthrough(sim);
    if (breakCheck.ok && (breakCheck.cost === 0 || sim.money >= breakCheck.cost + 500)) {
      Game.breakthrough(sim);
    }
  }

  return { sim, dealCount, walkCount, autoServed, leftCount, noStock, capHistory, levelLog };
}

const run = runSimulation(100, { seed: 777 });
const state = run.sim;
const deals = run.dealCount;
const walked = run.walkCount;
const capHistory = run.capHistory;
const levelLog = run.levelLog;

check(state.day === 101, `跑完 100 天后天数应为 101，实际 ${state.day}`);
check(Number.isFinite(state.money) && state.money >= 0, `灵石异常：${state.money}`);
check(Number.isFinite(state.cultivation), `修为异常：${state.cultivation}`);
check(state.cultivation > 0, "修为没有增长");
check(Game.realmName(state) !== "练气一层", `应至少突破一次，实际 ${Game.realmName(state)}`);
check(state.shopLevel >= 2, `100 天后铺子应至少升到 2 级，实际 ${state.shopLevel}`);
check(state.today.revenue === 0 && state.today.deals === 0, "日结后今日统计未清零");
check(state.totals.left > 0, "无雇员时应有顾客因等待/收店离开");
check(run.leftCount === state.totals.left, `流失计数不一致：${run.leftCount} / ${state.totals.left}`);
check(state.totals.wages === 0, "没有雇员时不应有工资支出");
check(state.timeLeft === Game.timeSlotsFor(state, shopLevels), "日结后时辰应重置");
check(state.queue.length === 0, "日结后旧队列应清空");
check(state.month === Math.floor((state.day - 1) / 30) + 1, `月份应与天数同步，实际 ${state.month}`);
check(state.story.step >= 2, `100 天经营应至少完成前 2 个主线目标，实际第 ${state.story.step} 步`);
console.log(`主线：第 ${state.story.step} 步 · 完成 ${state.story.completed.length} 个 · 旗标 ${state.story.flags.length} 个`);

const capNow = Game.capFor(state, shopLevels);
let totalStock = 0;
for (const goods of goodsList) {
  const stock = Game.stockOf(state, goods.id);
  check(stock >= 0, `${goods.id} 库存为负`);
  check(stock <= capNow, `${goods.id} 库存超过上限：${stock} > ${capNow}`);
  totalStock += stock;
}

// 自动补货按昨日销量走之后，库存不应长期贴着上限，备货支出也不应远高于售出成本
const stockCeiling = capNow * Game.unlockedGoods(state, goodsList).length;
check(totalStock <= stockCeiling * 0.6, `库存积压过多：${totalStock} / 上限 ${stockCeiling}`);
check(
  state.totals.restock <= state.totals.cost * 1.2,
  `备货支出应贴近售出成本：备货 ${state.totals.restock} / 成本 ${state.totals.cost}`,
);

// 8.5 策略对比：按市价报价 vs 每件加价 5%
const strategyBase = runSimulation(100, { seed: 777, markup: 0 });
const strategyPlus = runSimulation(100, { seed: 777, markup: 0.05 });
console.log("策略对比（同一存档种子，各跑 100 天）：");
console.log(`  按市价：成交 ${strategyBase.dealCount} · 走客 ${strategyBase.walkCount} · 迟到 ${strategyBase.leftCount} · 代接 ${strategyBase.autoServed} · 营业额 ${strategyBase.sim.totals.revenue} · 成本 ${strategyBase.sim.totals.cost} · 备货 ${strategyBase.sim.totals.restock} · 现金 ${strategyBase.sim.money} · 修为 ${strategyBase.sim.cultivation}`);
console.log(`  加价5%：成交 ${strategyPlus.dealCount} · 走客 ${strategyPlus.walkCount} · 迟到 ${strategyPlus.leftCount} · 代接 ${strategyPlus.autoServed} · 营业额 ${strategyPlus.sim.totals.revenue} · 成本 ${strategyPlus.sim.totals.cost} · 备货 ${strategyPlus.sim.totals.restock} · 现金 ${strategyPlus.sim.money} · 修为 ${strategyPlus.sim.cultivation}`);
check(strategyBase.sim.day === 101 && strategyPlus.sim.day === 101, "两个策略都应完整跑完 100 天");

const staffedRun = runSimulation(100, { seed: 777, hireClerks: true });
check(staffedRun.sim.totals.wages > 0, "雇伙计跑法应产生工资支出");
check(staffedRun.leftCount <= run.leftCount, `雇伙计后流失不应增加（${run.leftCount} / ${staffedRun.leftCount}）`);
check(staffedRun.dealCount >= run.dealCount, `雇伙计后成交不应减少（${run.dealCount} / ${staffedRun.dealCount}）`);
console.log(
  `  雇伙计：成交 ${staffedRun.dealCount} · 迟到 ${staffedRun.leftCount} · 代接 ${staffedRun.autoServed} · ` +
    `工资 ${staffedRun.sim.totals.wages} · 现金 ${staffedRun.sim.money} · Lv.${staffedRun.sim.shopLevel}`,
);

const sectRun = runSimulation(100, { seed: 777, sects });
check(sectRun.sim.totals.tax > 0, "缴税跑法应产生宗门税");
check(sectRun.sim.money >= 0, "缴税跑法灵石不应为负");
console.log(
  `  宗门税：累计 ${sectRun.sim.totals.tax} · 现金 ${sectRun.sim.money} · ` +
    `境界 ${Game.realmName(sectRun.sim)} · 欠税 ${sectRun.sim.sect.debt}`,
);

const eventRun = runSimulation(100, { seed: 777, sects, events: true });
check(eventRun.sim.events.history.length > 0, "100 天应至少处理一次骚扰事件");
check(eventRun.sim.events.pending.length === 0, "事件跑法不应留下待办事件");
check(eventRun.sim.money >= 0, "事件跑法灵石不应为负");
console.log(
  `  骚扰事件：处理 ${eventRun.sim.events.history.length} 件 · 现金 ${eventRun.sim.money} · ` +
    `声望 ${eventRun.sim.reputation}`,
);

// 8.6 雇员对比：同一队列（Lv.4），无伙计 vs 2 名伙计
function runControlledDay(level, clerkCount, seed) {
  const sim = Game.newGame(goodsList, shopLevels, seed);
  sim.shopLevel = level;
  sim.money = 100000;
  sim.cultivation = 1e6;
  const cap = Game.capFor(sim, shopLevels);
  for (const goods of goodsList) {
    sim.inventory[goods.id] = Game.isUnlocked(goods, level) ? cap : 0;
  }

  const picks = employeeTemplates
    .filter((template) => template.role === "clerk" && Number(template.unlock_shop_level ?? 1) <= level)
    .sort((a, b) => Number(a.hire_cost ?? 0) - Number(b.hire_cost ?? 0))
    .slice(0, clerkCount);
  for (const template of picks) Game.hireEmployee(sim, template, shopLevels);

  sim.timeLeft = Game.timeSlotsFor(sim, shopLevels);
  sim.queue = Game.buildQueue(customers, 7, seed, level, shopLevels, Game.clerkCount(sim));

  while (sim.timeLeft > 0 && sim.queue.length > 0) {
    const customer = sim.queue.shift();
    const time = Game.advanceTime(sim, sim.queue, goodsList);
    sim.queue = time.queue;

    const candidates = goodsList
      .filter((goods) => Game.isUnlocked(goods, sim.shopLevel) && Game.stockOf(sim, goods.id) > 0 && Game.wants(customer, goods))
      .filter((goods) => Game.marketPrice(goods, sim.day, sim.seed) <= Number(customer.budget ?? 0))
      .sort((a, b) => b.base_price - a.base_price);
    if (candidates.length === 0) continue;

    const goods = candidates[0];
    const price = Game.marketPrice(goods, sim.day, sim.seed);
    const result = Game.evaluate(customer, goods, price, sim.reputation);
    if (result.outcome === "accept") Game.recordDeal(sim, goods, price);
    else if (result.outcome === "counter") Game.recordDeal(sim, goods, result.counter);
  }

  const report = Game.endDay(sim, goodsList, shopLevels);
  return {
    sim,
    auto: sim.totals.autoServed,
    left: sim.totals.left,
    wages: report.wages,
    revenue: sim.totals.revenue,
  };
}

const soloDay = runControlledDay(4, 0, 9001);
const staffedDay = runControlledDay(4, 2, 9001);
check(staffedDay.revenue >= soloDay.revenue, `雇伙计后营业额不应下降（${soloDay.revenue} / ${staffedDay.revenue}）`);
check(staffedDay.left <= soloDay.left, `雇伙计后流失不应增加（${soloDay.left} / ${staffedDay.left}）`);
check(staffedDay.wages > 0, "雇伙计应产生工资支出");
console.log(`雇员对比（Lv.4 同队列）：无伙计 收入 ${soloDay.revenue} · 流失 ${soloDay.left} ｜ 2 伙计 收入 ${staffedDay.revenue} · 流失 ${staffedDay.left} · 工资 ${staffedDay.wages}`);

// 9. 存档 v2 与 v1 迁移
state.queue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);
const restored = Game.deserialize(JSON.parse(JSON.stringify(Game.serialize(state))), goodsList, shopLevels);
check(restored !== null, "存档往返失败");
if (restored) {
  check(restored.day === state.day, "存档后天数不一致");
  check(restored.month === state.month, "存档后月份不一致");
  check(restored.shopLevel === state.shopLevel, "存档后等级不一致");
  check(restored.money === state.money, "存档后灵石不一致");
  check(restored.timeLeft === state.timeLeft, "存档后时辰不一致");
  check(restored.queue.length === state.queue.length, "存档应保留当日客流");
}

const savedStaff = Game.newGame(goodsList, shopLevels, 76);
savedStaff.shopLevel = 2;
savedStaff.money = 1000;
Game.hireEmployee(savedStaff, clerkTemplate, shopLevels);
savedStaff.timeLeft = 3;
savedStaff.queue = [{
  uid: "s1", name: "存档客", realm_tier: "qi", budget: 100,
  want_categories: ["pill"], patienceLeft: 2, waitLeft: 2,
}];
const restoredStaff = Game.deserialize(
  JSON.parse(JSON.stringify(Game.serialize(savedStaff))),
  goodsList,
  shopLevels,
);
check(restoredStaff !== null, "v5 雇员存档往返失败");
if (restoredStaff) {
  check(restoredStaff.employees.length === 1, "v18 存档应保留雇员");
  check(restoredStaff.timeLeft === 3, "v18 存档应保留时辰");
  check(restoredStaff.queue[0]?.waitLeft === 2, "v18 存档应保留等待数");
  check(restoredStaff.employees[0].realm_index === clerkTemplate.realm_index, "存档应保留雇员修为");
  check(restoredStaff.employees[0].craft === clerkTemplate.craft, "存档应保留雇员炼制");
  check(restoredStaff.employees[0].sales === clerkTemplate.sales, "存档应保留雇员售卖");
  check(restoredStaff.employees[0].level === 1 && restoredStaff.employees[0].exp === 0, "存档应保留雇员等级经验");
}

const legacyStaff = Game.deserialize({
  version: 13,
  state: {
    day: 3, money: 800, shopLevel: 2,
    employees: [{
      id: "legacy_clerk", name: "旧伙计", role: "clerk",
      level: 2, skill: 3, wage: 50, auto_serve_limit: 1,
    }],
  },
}, goodsList, shopLevels);
check(legacyStaff?.employees?.length === 1, "旧档雇员应能读取");
check(legacyStaff?.employees?.[0]?.realm_index === 4, "旧档雇员修为应按旧等级折算");
check(legacyStaff?.employees?.[0]?.craft === 3 && legacyStaff?.employees?.[0]?.sales === 3, "旧档雇员技能应折算为炼制/售卖");
check(legacyStaff?.employees?.[0]?.traits?.length === 0, "旧档雇员不应凭空获得特性");
check(legacyStaff?.employees?.[0]?.level === 1 && legacyStaff?.employees?.[0]?.exp === 0, "旧档雇员应从 Lv.1 / 0 经验开始");

const v3 = Game.deserialize(
  { version: 3, state: { day: 31, money: 500, shopLevel: 2, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(v3 !== null, "v3 存档应能迁移");
if (v3) {
  check(v3.month === 2, `v3 存档月份应按天数推导，实际 ${v3.month}`);
  check(v3.employees.length === 0, "v3 存档默认没有雇员");
  check(v3.timeLeft === 4, "v3 存档默认 4 个时辰");
}

const legacy = Game.deserialize(
  { version: 1, state: { day: 5, money: 700, cultivation: 50, inventory: { pill_huiling_1: 2 } } },
  goodsList,
  shopLevels,
);
check(legacy !== null && legacy.shopLevel === 1, "v1 存档应迁移为 1 级");

check(Game.deserialize(null, goodsList, shopLevels) === null, "空存档应被拒绝");
check(Game.deserialize({ version: 99, state: {} }, goodsList, shopLevels) === null, "版本不符应被拒绝");
const dirty = Game.deserialize(
  { version: 2, state: { day: -5, money: "abc", shopLevel: 99, inventory: { pill_huiling_1: -3 } } },
  goodsList,
  shopLevels,
);
check(dirty !== null && dirty.day >= 1 && dirty.money >= 0, "脏数据未做兜底");
check(dirty.shopLevel >= 1 && dirty.shopLevel <= 5, "非法等级未夹取");
if (dirty) check(dirty.inventory.pill_huiling_1 === 0, "负库存未归零");

// 9b. 多存档槽 / auto / 旧档迁移
const mem = SaveStore.createMemoryStorage();
const slotState = Game.newGame(goodsList, shopLevels, 4242);
slotState.day = 12;
slotState.money = 3456;
const written = SaveStore.writeSlot("slot_1", slotState, mem);
check(written !== null && written.version === Game.SAVE_VERSION, "写入存档应返回当前版本 payload");
const slotList = SaveStore.listSlots(mem);
const slot1 = slotList.find((item) => item.slot === "slot_1");
check(slot1 && !slot1.empty && slot1.day === 12 && slot1.money === 3456, "槽位列表应读出手动档");
check(slotList.filter((item) => item.empty).length === 3, "未写入的槽位应为空");
const loadedSlot = Game.deserialize(SaveStore.readSlot("slot_1", mem), goodsList, shopLevels);
check(loadedSlot !== null && loadedSlot.day === 12, "槽位存档应能反序列化");
check(loadedSlot.faction?.id === "" && loadedSlot.faction?.chosen === false, "新档 faction 默认应为空");

SaveStore.writeSlot("auto", slotState, mem);
const recent = SaveStore.mostRecentSlot(mem);
check(recent !== null && recent.slot === "auto", "最近存档应识别 auto 槽");
check(SaveStore.hasAnySave(mem), "有存档时 hasAnySave 应为 true");
SaveStore.deleteSlot("slot_1", mem);
check(SaveStore.readSlot("slot_1", mem) === null, "删除槽位后应读不到");

const legacyMem = SaveStore.createMemoryStorage();
const legacyPayload = { version: 9, savedAt: new Date().toISOString(), state: JSON.parse(JSON.stringify(slotState)) };
legacyMem.setItem("tobegod_shop_save_v1", JSON.stringify(legacyPayload));
const migrated = SaveStore.migrateLegacy(legacyMem, goodsList, shopLevels);
check(migrated.migrated === true && migrated.slot === "slot_1", "v9 旧档应迁移到 slot_1");
check(legacyMem.getItem("tobegod_shop_save_v1") === null, "迁移后旧键应删除");
check(SaveStore.readSlot("slot_1", legacyMem)?.version === Game.SAVE_VERSION, "迁移后应为当前版本");

const backupMem = SaveStore.createMemoryStorage();
backupMem.setItem("tobegod_shop_save_v1", JSON.stringify(legacyPayload));
SaveStore.writeSlot("slot_1", slotState, backupMem);
const blocked = SaveStore.migrateLegacy(backupMem, goodsList, shopLevels);
check(blocked.migrated === false && blocked.backup === true, "slot_1 已有档时应备份旧档而不覆盖");
check(backupMem.getItem("tobegod_shop_save_v1_backup") !== null, "旧档应保留为备份");

// 10. 立绘结构（标签配对 + 表情组齐全，避免生成坏 SVG）
const castKeys = ["owner", "owner_immortal", "owner_demon", "owner_ghost", "scattered", "alchemist", "sword", "artificer", "yao"];
const moods = ["happy", "thinking", "angry", "confused", "ashamed"];

for (const key of castKeys) {
  for (const mood of moods) {
    const svg = portraitSvg(key, mood);
    const open = (svg.match(/<g /g) ?? []).length;
    const close = (svg.match(/<\/g>/g) ?? []).length;
    check(svg.startsWith("<svg"), `${key}/${mood} 未返回 svg`);
    check(open === close, `${key}/${mood} g 标签不配对（${open} / ${close}）`);
    check(svg.includes(`data-mood="${mood}"`), `${key}/${mood} 缺少 data-mood`);
    check(svg.includes("eyes-happy") && svg.includes("mouth-ashamed"), `${key}/${mood} 表情组不全`);
  }
}

for (let level = 1; level <= 5; level += 1) {
  const svg = shopSvg(level);
  const open = (svg.match(/<g /g) ?? []).length;
  const close = (svg.match(/<\/g>/g) ?? []).length;
  check(svg.startsWith("<svg") && open === close, `店铺 ${level} 级 svg 结构异常（${open} / ${close}）`);
}

for (const category of ["pill", "talisman", "weapon", "artifact", "beast"]) {
  const svg = goodsIconSvg(category, "rare");
  check(svg.includes("<svg") && svg.includes("</svg>"), `${category} 图标结构异常`);
}

const sample = goodsById.get("pill_huiling_1");
console.log(
  `模拟结果：100 天 · 成交 ${deals} 单 · 走客 ${walked} 人 · 迟到 ${run.leftCount} 人 · 代接 ${run.autoServed} 单 · ` +
    `灵石 ${state.money} · 修为 ${state.cultivation} · 境界 ${Game.realmName(state)} · 铺子 Lv.${state.shopLevel}`,
);
console.log(`样例市价：${sample.name} 第 1 天 = ${Game.marketPrice(sample, 1, 777)} 灵石`);
console.log(`库存上限变化：${Array.from(new Set(capHistory)).join(" -> ")}`);
console.log(
  `库存压力：${totalStock} / 上限 ${stockCeiling} · 备货/成本 ${(state.totals.restock / state.totals.cost).toFixed(2)}`,
);
console.log(`升级节奏：${levelLog.length > 0 ? levelLog.join(" · ") : "100 天内未升级"}`);

if (failures.length > 0) {
  for (const item of failures) console.log(`FAIL ${item}`);
  process.exit(1);
}
console.log("冒烟测试通过");