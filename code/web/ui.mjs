/**
 * 万宝阁 Web 验证版 · 表现层（M3）
 *
 * 规则来自 game.mjs，立绘来自 art.mjs。本文件只做 DOM 与交互编排。
 * 立绘节点按身份缓存、只切 dataset.mood，保证 CSS 动画不被重建打断；
 * 玩家可见文本一律 textContent，只有自产 SVG 标记用 innerHTML。
 */

import * as Game from "./game.mjs";
import * as Story from "./story.mjs";
import * as Market from "./market.mjs";
import * as Endings from "./endings.mjs";
import * as Achievements from "./achievements.mjs";
import * as Daily from "./daily.mjs";
import * as Decorations from "./decorations.mjs";
import * as SaveStore from "./save_store.mjs";
import { shopSceneSvg, portraitSvg, goodsIconSvg, shopPng, portraitPng, goodsIconPng } from "./art.mjs";

const MOOD_TEXT = {
  happy: "（眉开眼笑）",
  thinking: "（眯着眼盘算）",
  angry: "（脸色发沉）",
  confused: "（一脸茫然）",
  ashamed: "（摸了摸钱袋，脸有点红）",
};

function factionInfo(id) {
  return factions.find((item) => item.id === id) ?? null;
}

function factionName(id) {
  const info = factionInfo(id);
  if (info) return info.name;
  return id ? id : "未择道途";
}

function ownerCastFor(state) {
  return factionInfo(state?.faction?.id)?.owner_cast ?? "owner";
}

// 店铺 PNG（1440×600）空白牌匾的中心坐标，与 Godot counter_panel.gd 的 SIGN_ANCHORS 一致。
const SHOP_SIGN_ANCHORS = {
  1: [857, 128],
  2: [967, 95],
  3: [862, 98],
  4: [852, 162],
  5: [897, 102],
};
const SHOP_IMG_SIZE = [1440, 600];

const dom = {
  topbar: document.getElementById("topbar"),
  queue: document.getElementById("queue"),
  stage: document.getElementById("stage"),
  shopScene: document.getElementById("shop-scene"),
  guestArt: document.getElementById("guest-art"),
  ownerArt: document.getElementById("owner-art"),
  customerName: document.getElementById("customer-name"),
  customerInfo: document.getElementById("customer-info"),
  customerNeed: document.getElementById("customer-need"),
  basket: document.getElementById("basket"),
  dialogue: document.getElementById("dialogue"),
  hint: document.getElementById("hint"),
  shelf: document.getElementById("shelf"),
  lockedShelf: document.getElementById("locked-shelf"),
  bottombar: document.getElementById("bottombar"),
  rules: document.getElementById("rules"),
  shopPanel: document.getElementById("shop-panel"),
  tabShelf: document.getElementById("tab-shelf"),
  tabRestock: document.getElementById("tab-restock"),
  shelfView: document.getElementById("shelf-view"),
  restockView: document.getElementById("restock-view"),
  restockBody: document.getElementById("restock-body"),
  restockFoot: document.getElementById("restock-foot"),
  modalLayer: document.getElementById("modal-layer"),
};

let goodsList = [];
let goodsById = new Map();
let customers = [];
let shopLevels = [];
let peddlers = [];
let employeeTemplates = [];
let employeeTraits = [];
let employeeLevels = [];
let buildings = [];
let recipes = [];
let sects = [];
let eventTemplates = [];
let auctionPool = [];
let commissionTemplates = [];
let regions = [];
let factions = [];
let storyData = [];
let marketData = [];
let endingData = [];
let achievementData = [];
let achievementMilestoneData = [];
let dailyTaskData = [];
let decorationData = [];

let state = null;
let queue = [];
let current = null;
let basket = [];
let guestMood = "happy";
let offeredPrice = 0;
let counterPrice = 0;
let phase = "idle";
let dialogueText = "载入中……";
let hintText = "";

let tab = "shelf";
let panelTab = "employees";
let restockPlan = {};
// 默认全部收起，只展开当前顾客想买的品类，27 件货才塞得下一屏
let collapsed = new Set(["pill", "talisman", "weapon", "artifact", "manual", "puppet", "herb", "material", "beast"]);
let appraised = new Set();

let guestNode = null;
let guestKey = "";
let guestRenderedMood = "";
let ownerNode = null;
let ownerFaction = "";
let lastShopLevel = -1;
let lastDecorKey = "";
let lastDialogue = "";
let autoSaveTimer = null;
let lastSavedAt = "";

// ────────────────────────── 启动 ──────────────────────────

async function boot() {
  try {
    const responses = await Promise.all([
      fetch("/data/goods.json", { cache: "no-store" }),
      fetch("/data/customers.json", { cache: "no-store" }),
      fetch("/data/shop_levels.json", { cache: "no-store" }),
      fetch("/data/peddlers.json", { cache: "no-store" }),
      fetch("/data/employees.json", { cache: "no-store" }),
      fetch("/data/employee_traits.json", { cache: "no-store" }),
      fetch("/data/employee_levels.json", { cache: "no-store" }),
      fetch("/data/buildings.json", { cache: "no-store" }),
      fetch("/data/recipes.json", { cache: "no-store" }),
      fetch("/data/sects.json", { cache: "no-store" }),
      fetch("/data/events.json", { cache: "no-store" }),
      fetch("/data/auctions.json", { cache: "no-store" }),
      fetch("/data/commissions.json", { cache: "no-store" }),
      fetch("/data/regions.json", { cache: "no-store" }),
      fetch("/data/factions.json", { cache: "no-store" }),
      fetch("/data/faction_goods.json", { cache: "no-store" }),
      fetch("/data/story.json", { cache: "no-store" }),
      fetch("/data/rivals.json", { cache: "no-store" }),
      fetch("/data/endings.json", { cache: "no-store" }),
      fetch("/data/achievements.json", { cache: "no-store" }),
      fetch("/data/achievement_milestones.json", { cache: "no-store" }),
      fetch("/data/daily_tasks.json", { cache: "no-store" }),
      fetch("/data/decorations.json", { cache: "no-store" }),
    ]);
    const [
      goodsResponse, customersResponse, levelsResponse, peddlersResponse,
      employeesResponse, employeeTraitsResponse, employeeLevelsResponse, buildingsResponse, recipesResponse, sectsResponse,
      eventsResponse, auctionsResponse, commissionsResponse, regionsResponse,
      factionsResponse, factionGoodsResponse, storyResponse, rivalsResponse,
      endingsResponse, achievementsResponse, achievementMilestonesResponse, dailyTasksResponse,
      decorationsResponse,
    ] = responses;
    if (responses.some((item) => !item.ok)) {
      throw new Error(`数据表请求失败（${responses.map((item) => item.status).join(" / ")}）`);
    }
    goodsList = [
      ...Object.values(await goodsResponse.json()),
      ...Object.values(await factionGoodsResponse.json()),
    ];
    customers = await customersResponse.json();
    shopLevels = await levelsResponse.json();
    peddlers = await peddlersResponse.json();
    employeeTemplates = await employeesResponse.json();
    employeeTraits = await employeeTraitsResponse.json();
    employeeLevels = await employeeLevelsResponse.json();
    buildings = await buildingsResponse.json();
    recipes = await recipesResponse.json();
    sects = await sectsResponse.json();
    eventTemplates = await eventsResponse.json();
    auctionPool = await auctionsResponse.json();
    commissionTemplates = await commissionsResponse.json();
    regions = await regionsResponse.json();
    factions = await factionsResponse.json();
    storyData = await storyResponse.json();
    marketData = await rivalsResponse.json();
    endingData = await endingsResponse.json();
    achievementData = await achievementsResponse.json();
    achievementMilestoneData = await achievementMilestonesResponse.json();
    dailyTaskData = await dailyTasksResponse.json();
    decorationData = await decorationsResponse.json();
    goodsById = new Map(goodsList.map((goods) => [goods.id, goods]));
    renderRules();
    const migration = SaveStore.migrateLegacy(undefined, goodsList, shopLevels);
    showStartScreen(migration);
  } catch (error) {
    dialogueText = `加载失败：${error.message}\n请确认已启动服务： node code/tools/serve.mjs`;
    render();
  }
}

function startNewGame(factionId = "", legacy = null) {
  state = Game.newGame(goodsList, shopLevels, Date.now(), factionId, Boolean(factionId), legacy);
  queue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels, Game.queueWaitBonus(state) + Decorations.decorationWaitBonus(state, decorationData), state.region, Game.salesBudgetBonus(state) + Decorations.decorationBudgetBonus(state, decorationData), Decorations.decorationCustomerBonus(state, decorationData));
  state.queue = queue;
  state.peddler = Game.rollPeddler(state, peddlers, goodsList, shopLevels);
  resetCounter();
  guestMood = "happy";
  restockPlan = {};
  lastSavedAt = "";
  lastShopLevel = -1;
  ownerFaction = "";
  dialogueText = factionId
    ? `你以${factionName(factionId)}弟子的身份盘下这间铺子。\n九洲坊市，落霞街尾。\n\n点「下一位客人」开张。`
    : "九洲坊市，落霞街尾。\n万宝阁的门板吱呀一声推开，祖传天机算盘挂在柜台上。\n\n点「下一位客人」开张。";
  hintText = "M4 验证版：时辰接待、雇员代接、按昨日销量补货、行商易物。";
  closeModal();
  startAutoSave();
  render();
}

// ────────────────────────── 交易交互 ──────────────────────────

function nextCustomer() {
  if (current || queue.length === 0) return;
  if (Number(state.timeLeft ?? 0) <= 0) {
    hintText = "今日时辰用尽，先结账收店；伙计会在收店时代接部分客人。";
    render();
    return;
  }
  current = queue.shift();
  state.queue = queue;
  const time = Game.advanceTime(state, queue, goodsList);
  queue = time.queue;
  state.queue = queue;
  phase = "serving";
  guestMood = "happy";
  basket = [];
  offeredPrice = 0;
  counterPrice = 0;
  appraised = new Set();
  dialogueText = `${current.greet_line ?? ""}\n${current.hint_line ?? ""}`;
  const notes = [];
  if (time.served > 0) notes.push(`伙计代接 ${time.served} 位`);
  if (time.left > 0) notes.push(`${time.left} 位等不及走了`);
  hintText = `这一单他最多要 ${current.wantCount ?? 1} 件，可以多选。${notes.length ? `；${notes.join("，")}` : ""}`;
  render();
}

function callPeddler() {
  if (!state.peddler || current) return;
  if (Number(state.timeLeft ?? 0) <= 0) {
    hintText = "今日时辰用尽，行商明天再来。";
    render();
    return;
  }
  const time = Game.advanceTime(state, queue, goodsList);
  queue = time.queue;
  state.queue = queue;
  const offer = state.peddler;
  current = {
    kind: "peddler",
    uid: offer.uid,
    name: offer.name,
    identity: "行商",
    identity_key: "scattered",
    realm: "来历不明",
    realm_tier: "qi",
    budget: 0,
    wantCount: 1,
    patienceLeft: 1,
    greet_line: offer.greet,
    hint_line: offer.hint,
  };
  phase = "peddler";
  basket = [];
  offeredPrice = 0;
  counterPrice = 0;
  appraised = new Set();
  dialogueText = `${offer.greet}\n${offer.hint}`;
  const notes = [];
  if (time.served > 0) notes.push(`伙计代接 ${time.served} 位`);
  if (time.left > 0) notes.push(`${time.left} 位等不及走了`);
  hintText = `他是来卖货的。可以买、可以砍价，也可以拿自己的货换。${notes.length ? `；${notes.join("，")}` : ""}`;
  render();
}

function peddlerAppraise(index) {
  const item = state.peddler?.items?.[index];
  if (!item) return;
  appraised.add(index);
  if (item.authenticity === "fake") {
    hintText = "算盘一响：这件的灵气是空的——赝品。";
  } else if (item.authenticity === "stolen") {
    hintText = "看不出问题，但来路……总觉得不对劲。";
  } else {
    hintText = "货是真的，成色也对得住这个价。";
  }
  render();
}

function peddlerBuyAt(index) {
  const result = Game.peddlerBuy(state, state.peddler, index, goodsList);
  if (!result.ok) {
    hintText = result.reason;
    render();
    return;
  }
  hintText = result.authenticity === "fake" ? `花了 ${result.price} 灵石——可这手感有点轻。` : `成交，${result.price} 灵石。`;
  if (state.peddler.items.length === 0) {
    dialogueText = "他把空袖子一翻，拱手走了。";
    state.peddler = null;
    resetCounter();
  }
  render();
}

function peddlerHaggleAt(index) {
  const result = Game.peddlerHaggle(state, state.peddler, index);
  if (!result.ok) {
    hintText = result.refused ? "他摇头：这价我不亏死？" : result.reason;
    render();
    return;
  }
  hintText = `砍到 ${result.price} 灵石成交。`;
  if (state.peddler.items.length === 0) {
    dialogueText = "他把空袖子一翻，拱手走了。";
    state.peddler = null;
    resetCounter();
  }
  render();
}

function doBarter(playerGoodsId) {
  if (!state.peddler || state.peddler.items.length === 0) return;
  const result = Game.applyBarter(state, state.peddler, 0, playerGoodsId, goodsList);
  if (!result.ok) {
    hintText = result.reason;
    render();
    return;
  }
  hintText = result.needMoney > 0 ? `换了，另补 ${result.needMoney} 灵石。` : "换成了，谁也不吃亏。";
  if (state.peddler.items.length === 0) {
    dialogueText = "他把空袖子一翻，拱手走了。";
    state.peddler = null;
    resetCounter();
  }
  render();
}

function addToBasket(goodsId) {
  if (phase === "peddler") {
    hintText = "行商只卖不买，先送客再接客。";
    render();
    return;
  }
  if (!current) {
    hintText = "先招呼客人，再挑货。";
    render();
    return;
  }
  const goods = goodsById.get(goodsId);
  if (!goods) return;

  if (!Game.isAvailable(state, goods)) {
    hintText = Game.factionAllows(goods, state.faction?.id ?? "")
      ? `「${goods.name}」要 Lv.${goods.unlock_level} 才进得到货。`
      : `「${goods.name}」是其他道途的专属货。`;
    render();
    return;
  }
  if (!Game.wants(current, goods)) {
    hintText = `${current.name} 不要这个品类。`;
    render();
    return;
  }
  const limit = Number(current.wantCount ?? 1);
  if (basket.length >= limit) {
    hintText = `这单最多 ${limit} 件，先报价或者拿掉一件。`;
    render();
    return;
  }
  if (basket.filter((id) => id === goodsId).length >= Game.stockOf(state, goodsId)) {
    hintText = "库存不够了。";
    render();
    return;
  }

  basket.push(goodsId);
  offeredPrice = Game.basketTotalAtMarket(state, basketItems());
  counterPrice = 0;
  phase = "serving";
  hintText = `已选 ${basket.length} 件，报个整单价。`;
  render();
}

function removeFromBasket(index) {
  if (index < 0 || index >= basket.length) return;
  basket.splice(index, 1);
  offeredPrice = basket.length > 0 ? Game.basketTotalAtMarket(state, basketItems()) : 0;
  counterPrice = 0;
  phase = "serving";
  render();
}

function clearBasket() {
  basket = [];
  offeredPrice = 0;
  counterPrice = 0;
  phase = current ? "serving" : "idle";
  hintText = "篮子清空了。";
  render();
}

function stepPrice(ratio) {
  if (!offeredPrice) return;
  offeredPrice = Math.max(1, Math.round(offeredPrice * (1 + ratio)));
  counterPrice = 0;
  phase = "serving";
  render();
}

function setMarketPrice() {
  if (basket.length === 0) return;
  offeredPrice = Game.basketTotalAtMarket(state, basketItems());
  counterPrice = 0;
  phase = "serving";
  render();
}

function quote() {
  if (!current || basket.length === 0) return;

  const items = basketItems();

  // 赝品可能被当场识破
  for (const item of items) {
    const exposure = Game.exposureCheck(state, item.goods);
    if (exposure.exposed) {
      dialogueText = `「这${item.goods.name}……不对，是拿赝品糊弄我？」\n客人拂袖而去。（声望 -8）`;
      hintText = "赝品被识破了，这一单黄了。";
      resetCounter();
      render();
      return;
    }
  }

  const result = Game.evaluateBasket(current, items, offeredPrice, state.reputation);
  guestMood = result.mood ?? "confused";
  const mood = MOOD_TEXT[guestMood] ?? "";

  if (result.outcome === "accept") {
    const price = offeredPrice;
    const names = items.map((item) => item.goods.name).join("、");
    settleBasket(price);
    dialogueText = `${mood}\n「${names}，${price} 灵石，成交！」`;
    hintText = `成交：${items.length} 件，共 ${price} 灵石。`;
    burstCoins();
    bumpStage();
    render();
    return;
  }

  if (result.outcome === "counter") {
    counterPrice = result.counter;
    phase = "counter";
    dialogueText = `${mood}\n「${offeredPrice} 灵石？太贵。${counterPrice} 灵石，这一篮我都要了。」`;
    hintText = `他整单心理价约 ${Math.round(result.value)} 灵石。`;
    render();
    return;
  }

  if (result.outcome === "cannot_afford") {
    dialogueText = `${mood}\n「这一篮……我可买不起。」`;
    hintText = "买家底子不够，换便宜些的组合。";
    basket = [];
    offeredPrice = 0;
    resetCounter();
    render();
    return;
  }

  if (result.outcome === "not_needed") {
    dialogueText = `「这些我要不着。」${mood}`;
  } else {
    dialogueText = `「${offeredPrice} 灵石？你抢钱啊。」${mood}`;
  }
  consumePatience();
  render();
}

function acceptCounter() {
  if (phase !== "counter" || !current || basket.length === 0) return;
  const price = counterPrice;
  const count = basket.length;
  settleBasket(price);
  dialogueText = `你点了头。\n「${price} 灵石，成交。」客人把 ${count} 件货一件件收进袖里。`;
  hintText = `成交（让价）：${count} 件，共 ${price} 灵石。`;
  burstCoins();
  bumpStage();
  render();
}

function leaveCustomer() {
  if (!current) return;
  const who = current.name;

  if (phase === "peddler") {
    state.peddler = null;
    dialogueText = `${who} 把袖子一收，转身走了。`;
    hintText = "没做成这笔。";
    resetCounter();
    render();
    return;
  }

  Game.recordWalkaway(state);
  dialogueText = `${who} 空着手走了。\n（声望 -1）`;
  hintText = "送客会掉声望，慎用。";
  resetCounter();
  render();
}

function upgradeShop() {
  const result = Game.upgradeShop(state, goodsList, shopLevels);
  if (!result.ok) {
    hintText = `升级失败：${result.reason}`;
    render();
    return;
  }
  dialogueText =
    `匾额换了新的，「万宝阁」三个字被重新描了金。\n` +
    `铺子升到 Lv.${result.level.level}「${result.level.name}」，货架也宽了一圈。`;
  hintText = `升级 ${result.level.cost} 灵石，自动补货 ${result.spent} 灵石。`;
  bumpStage();
  render();
}

function doBreakthrough() {
  const result = Game.breakthrough(state);
  hintText = result.ok
    ? `突破到 ${result.realm.name}，花 ${result.cost} 灵石。`
    : `突破失败：${result.reason}`;
  render();
}

function closeShop() {
  if (current) {
    hintText = "还有客人在柜台前，先接待完。";
    render();
    return;
  }
  if ((state.events?.pending?.length ?? 0) > 0) {
    hintText = "门外的事还没处理完，先解决再收店。";
    render();
    return;
  }
  if (queue.length > 0) {
    const sure = window.confirm(`还有 ${queue.length} 位客人没接待，他们会离开去别家，确定收店吗？`);
    if (!sure) return;
  }
  state.queue = queue;
  const report = Game.endDay(state, goodsList, shopLevels, recipes, buildings, sects, storyData, marketData, endingData, employeeLevels, achievementData, achievementMilestoneData, dailyTaskData);
  queue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels, Game.queueWaitBonus(state) + Decorations.decorationWaitBonus(state, decorationData), state.region, Game.salesBudgetBonus(state) + Decorations.decorationBudgetBonus(state, decorationData), Decorations.decorationCustomerBonus(state, decorationData));
  state.queue = queue;
  state.peddler = Game.rollPeddler(state, peddlers, goodsList, shopLevels);
  state.events.pending = Game.rollDailyEvents(state, eventTemplates, shopLevels, sects);
  Game.refreshAuctions(state, auctionPool, goodsList, shopLevels);
  Game.refreshCommissions(state, commissionTemplates, shopLevels);
  dialogueText = reportText(report);
  const autoSaved = saveAuto() !== null;
  hintText = state.events.pending.length > 0
    ? `门外来了 ${state.events.pending.length} 件事，先处理再开门。${autoSaved ? "（已自动存档）" : ""}`
    : autoSaved
      ? "日结完成，已自动存档（自动槽）。"
      : "日结完成；自动存档失败，检查浏览器本地存储。";
  render();
}

function resetGame() {
  if (!window.confirm("重开会清掉当前进度，确定吗？")) return;
  openFactionPicker(false);
}

function toggleRules() {
  dom.rules.classList.toggle("hidden");
}

// ────────────────────────── 店铺管理面板 ──────────────────────────

const PANEL_LABEL = {
  employees: "雇员",
  faction: "势力",
  sect: "宗门",
  alchemy: "炼丹房",
  forge: "炼器房",
  auction: "拍卖",
  map: "地图",
  achievements: "成就",
  daily: "任务",
  decor: "装修",
};

const PANEL_PHASE = {};

function toggleShopPanel() {
  dom.shopPanel.classList.toggle("hidden");
  renderShopPanel();
}

function switchPanelTab(next) {
  panelTab = next;
  renderShopPanel();
}

function renderShopPanel() {
  if (dom.shopPanel.classList.contains("hidden")) return;
  dom.shopPanel.replaceChildren();

  const head = el("div", "panel-head");
  head.append(el("h3", "", "店铺管理"), miniButton("关闭", "", toggleShopPanel));
  dom.shopPanel.append(head);

  const tabs = el("div", "tabs panel-tabs");
  for (const [key, label] of Object.entries(PANEL_LABEL)) {
    const button = el("button", `tab${panelTab === key ? " active" : ""}`, label);
    button.type = "button";
    button.addEventListener("click", () => switchPanelTab(key));
    tabs.append(button);
  }
  dom.shopPanel.append(tabs);

  if (panelTab === "alchemy" || panelTab === "forge") {
    renderBuildingTab(panelTab);
    return;
  }

  if (panelTab === "faction") {
    renderFactionTab();
    return;
  }

  if (panelTab === "sect") {
    renderSectTab();
    return;
  }

  if (panelTab === "auction") {
    renderAuctionTab();
    return;
  }

  if (panelTab === "map") {
    renderMapTab();
    return;
  }

  if (panelTab === "achievements") {
    renderAchievementTab();
    return;
  }

  if (panelTab === "daily") {
    renderDailyTab();
    return;
  }

  if (panelTab === "decor") {
    renderDecorTab();
    return;
  }

  if (panelTab !== "employees") {
    dom.shopPanel.append(
      el("p", "stat muted", `${PANEL_LABEL[panelTab]}将在 ${PANEL_PHASE[panelTab] ?? "后续阶段"} 开放，当前只做入口占位。`),
    );
    return;
  }

  renderEmployeeTab();
}

function roleLabel(role) {
  if (role === "guard") return "护卫";
  if (role === "alchemist") return "炼丹师";
  if (role === "forge") return "炼器师";
  return "伙计";
}

function traitLabel(traits) {
  const names = [];
  for (const trait of Array.isArray(traits) ? traits : []) {
    if (typeof trait === "string") {
      const found = employeeTraits.find((item) => item.id === trait);
      names.push(found?.name ?? trait);
    } else if (trait && typeof trait === "object") {
      names.push(String(trait.name ?? trait.id ?? ""));
    }
  }
  return names.filter(Boolean).join("、");
}

function traitTitle(traits) {
  const lines = [];
  for (const trait of Array.isArray(traits) ? traits : []) {
    if (trait && typeof trait === "object" && trait.desc) lines.push(`${trait.name}：${trait.desc}`);
  }
  return lines.join("\n");
}

function renderEmployeeTab() {
  const hired = Array.isArray(state.employees) ? state.employees : [];
  const slots = Game.employeeSlots(state, shopLevels);
  const wage = Game.employeeWageTotal(state);

  const summary = el("div", "emp-summary");
  const realmCap = Game.employeeRealmCap(state, shopLevels);
  summary.append(
    el("span", "stat", `雇员 ${hired.length}/${slots}`),
    el("span", "stat muted", `可招修为 ≤ ${Game.realmName({ realmIndex: realmCap })}`),
    el("span", "stat muted", `日薪合计 ${wage}`),
    el("span", "stat jade", `时辰 ${state.timeLeft ?? 0}/${Game.timeSlotsFor(state, shopLevels)}`),
  );
  dom.shopPanel.append(summary);

  const decorationBonus = Decorations.decorationSummary(state, decorationData);
  if (decorationBonus.ownedCount > 0) {
    dom.shopPanel.append(el("p", "stat jade",
      `装修 ${decorationBonus.ownedCount}/${decorationBonus.list.length} · 预算 +${Math.round(decorationBonus.budgetBonus * 100)}% · ` +
      `客流 +${decorationBonus.customerBonus} · 耐心 +${decorationBonus.waitBonus} · 声望 +${decorationBonus.reputationBonus}`));
  }

  const brief = el("div", "emp-summary");
  brief.append(
    el("span", "stat muted", `客群 练气${mix.qi}% 筑基${mix.foundation}% 金丹${mix.golden}%`),
    el("span", "stat muted", `日租 ${state.region?.rent ?? 0} · 风险 ×${state.region?.risk ?? 1}`),
  );
  dom.shopPanel.append(brief);

  if (hired.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", "还没有雇员。伙计每天多 1 个时辰，收店时还能代接低阶客。"));
  }

  for (const employee of hired) {
    const card = el("div", "emp-card");
    const main = el("div", "emp-main");
    const traitNames = traitLabel(employee.traits);
    const traitHelp = traitTitle(employee.traits);
    const levelInfo = Game.employeeLevelInfo(employee, employeeLevels);
    const expText = levelInfo.nextExp === null
      ? `Lv.${levelInfo.level} 满级`
      : `Lv.${levelInfo.level} ${levelInfo.exp}/${levelInfo.nextExp}`;
    const meta = el("span", "emp-meta",
      `${expText} · ${Game.employeeRealmName(employee)} · 炼制 ${employee.craft ?? 0} · 售卖 ${employee.sales ?? 0} · ` +
      `日薪 ${employee.wage ?? 0}` +
      (employee.role === "clerk"
        ? ` · 今日代接 ${employee.servedToday ?? 0}/${employee.auto_serve_limit ?? 0}`
        : ` · 驻店${roleLabel(employee.role)}`) +
      (traitNames ? ` · ${traitNames}` : ""));
    if (traitHelp) meta.title = traitHelp;
    main.append(
      el("span", "emp-name", `${employee.name ?? "雇员"} · ${roleLabel(employee.role)}`),
      meta,
    );
    card.append(main);
    const trainCost = Game.employeeTrainCost(employee, employeeLevels);
    const trainStat = Game.employeeTrainStat(employee);
    const atCap = Boolean(trainStat) && Number(employee[trainStat] ?? 0) >= levelInfo.attrCap;
    const train = miniButton(
      trainStat ? `培养 ${trainCost}` : `操练 ${trainCost}`,
      "jade",
      () => doTrainEmployee(employee.id),
    );
    train.disabled = employee.trainedToday || atCap || state.money < trainCost;
    train.title = employee.trainedToday ? "今天已经培养过了"
      : atCap ? `当前等级最多练到 ${levelInfo.attrCap}`
      : state.money < trainCost ? "灵石不足" : "培养：+1 主属性 / +10 经验";
    card.append(train);
    const fire = miniButton(`解雇（补偿 ${employee.wage ?? 0}）`, "", () => doFireEmployee(employee.id));
    fire.disabled = state.money < Number(employee.wage ?? 0);
    fire.title = fire.disabled ? "灵石不足，付不起解雇补偿" : "解雇后次日少一个时辰";
    card.append(fire);
    dom.shopPanel.append(card);
  }

  dom.shopPanel.append(el("h4", "panel-subtitle", "可招聘"));
  const candidates = employeeTemplates.filter(
    (template) => !hired.some((employee) => employee.id === template.id),
  );
  if (candidates.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", "暂无可招聘人选，提升店铺等级后再看。"));
    return;
  }

  for (const template of candidates) {
    const card = el("div", "emp-card");
    const main = el("div", "emp-main");
    const unlock = Number(template.unlock_shop_level ?? 1);
    const templateTraits = (Array.isArray(template.traits) ? template.traits : [])
      .map((id) => employeeTraits.find((trait) => trait.id === id))
      .filter(Boolean);
    const traitNames = templateTraits.map((trait) => trait.name).filter(Boolean).join("、");
    const meta = el("span", "emp-meta",
      `Lv.${unlock} 解锁 · ${Game.realmName({ realmIndex: Number(template.realm_index ?? 0) })} · ` +
      `炼制 ${template.craft ?? 0} · 售卖 ${template.sales ?? 0} · 日薪 ${template.wage ?? 0}` +
      (template.role === "clerk"
        ? ` · 每天代接 ${template.auto_serve_limit ?? 1}`
        : template.role === "guard" ? " · 护店" : " · 驻店生产") +
      (traitNames ? ` · ${traitNames}` : ""));
    const traitHelp = templateTraits
      .filter((trait) => trait.desc)
      .map((trait) => `${trait.name}：${trait.desc}`)
      .join("\n");
    if (traitHelp) meta.title = traitHelp;
    main.append(
      el("span", "emp-name", `${template.name ?? "雇员"} · ${roleLabel(template.role)}`),
      meta,
    );
    card.append(main);

    const hire = miniButton(`雇佣 ${template.hire_cost ?? 0}`, "gold", () => doHireEmployee(template));
    const levelOk = Number(state.shopLevel) >= unlock;
    const realmOk = Number(template.realm_index ?? 0) <= realmCap;
    const slotOk = hired.length < slots;
    const moneyOk = state.money >= Number(template.hire_cost ?? 0);
    hire.disabled = !levelOk || !realmOk || !slotOk || !moneyOk;
    hire.title = !levelOk ? `需铺子 Lv.${unlock}`
      : !realmOk ? `当前铺子最多招${Game.realmName({ realmIndex: realmCap })}`
      : !slotOk ? "雇员槽已满"
      : !moneyOk ? "灵石不足" : "招聘";
    card.append(hire);
    dom.shopPanel.append(card);
  }
}

function doHireEmployee(template) {
  const result = Game.hireEmployee(state, template, shopLevels, employeeTraits);
  hintText = result.ok
    ? `${result.employee.name} 入职，招聘费 ${result.cost} 灵石；伙计每天多 1 个时辰。`
    : `招聘失败：${result.reason}`;
  render();
}

function doTrainEmployee(employeeId) {
  const result = Game.trainEmployee(state, employeeId, employeeLevels);
  hintText = result.ok
    ? `${result.employee.name} 完成培养，花费 ${result.cost} 灵石${result.promotions?.length ? `；升到 Lv.${result.promotions[result.promotions.length - 1].level}` : ""}。`
    : `培养失败：${result.reason}`;
  render();
}

function doFireEmployee(employeeId) {
  const result = Game.fireEmployee(state, employeeId);
  hintText = result.ok
    ? `${result.name} 结清 ${result.severance} 灵石走了，明天起少一个时辰。`
    : `解雇失败：${result.reason}`;
  render();
}

// ────────────────────────── 炼丹 / 炼器面板 ──────────────────────────

function renderBuildingTab(buildingId) {
  const def = Game.buildingDef(buildings, buildingId);
  const prod = state.production?.[buildingId] ?? { level: 0, queue: [], employeeId: null };
  const name = def?.name ?? buildingId;

  dom.shopPanel.append(el("h4", "panel-subtitle", `${name} · Lv.${prod.level ?? 0}`));

  const next = Game.nextBuildingLevel(state, buildingId, buildings);
  if (next) {
    const levelOk = Number(state.shopLevel) >= Number(next.shop_level ?? 1);
    const moneyOk = state.money >= Number(next.cost ?? 0);
    const button = miniButton(
      `${prod.level > 0 ? "升级" : "建造"}到 Lv.${next.level}（${next.cost}）`,
      levelOk && moneyOk ? "gold" : "",
      () => doBuildBuilding(buildingId),
    );
    button.disabled = !levelOk || !moneyOk;
    button.title = !levelOk ? `需铺子 Lv.${next.shop_level}` : !moneyOk ? "灵石不足" : "建造/升级";
    dom.shopPanel.append(button);

    const unlockNames = recipes
      .filter((item) => item.building === buildingId && Number(item.level) === Number(next.level))
      .map((item) => item.name);
    const hint = !levelOk
      ? `需铺子 Lv.${next.shop_level}`
      : !moneyOk
        ? `灵石不足：需 ${next.cost}，现有 ${state.money}`
        : unlockNames.length > 0
          ? `下一级解锁：${unlockNames.join("、")}`
          : "下一级：+1 生产槽";
    dom.shopPanel.append(el("p", "stat muted", hint));
  } else if (prod.level > 0) {
    dom.shopPanel.append(el("span", "stat muted", "已是最高等级"));
  }

  const assigned = Game.craftEmployee(state, buildingId);
  const assignBox = el("div", "craft-assign");
  assignBox.append(el("span", "stat",
    `驻店${roleLabel(def?.role)}：${assigned?.name ?? "无"}${assigned ? `（炼制 ${assigned.craft ?? 0}）` : ""}`));
  if (assigned) assignBox.append(miniButton("撤下", "", () => doUnassign(buildingId)));
  dom.shopPanel.append(assignBox);

  const specialists = (state.employees ?? []).filter((employee) => employee.role === def?.role);
  for (const employee of specialists) {
    if (employee.id === assigned?.id) continue;
    assignBox.append(miniButton(`安排 ${employee.name}`, "", () => doAssign(employee.id, buildingId)));
  }
  if (specialists.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", `还没有${roleLabel(def?.role)}，先到「雇员」页招聘。`));
  }

  if (prod.level > 0) {
    dom.shopPanel.append(el("h4", "panel-subtitle",
      `生产槽 ${prod.queue.length}/${Game.buildingSlots(state, buildingId, buildings)}`));
    if (prod.queue.length === 0) {
      dom.shopPanel.append(el("p", "stat muted", "生产槽空着。"));
    }
    for (const job of prod.queue) {
      const recipe = recipes.find((item) => item.id === job.recipeId);
      const employee = (state.employees ?? []).find((item) => item.id === job.employeeId);
      const row = el("div", "emp-card");
      row.append(
        el("span", "emp-name", recipe?.name ?? job.recipeId),
        el("span", "emp-meta", `还需 ${job.daysLeft} 次日结 · ${employee?.name ?? "无人监工"}`),
      );
      dom.shopPanel.append(row);
    }
  }

  dom.shopPanel.append(el("h4", "panel-subtitle", "配方"));
  for (const recipe of recipes.filter((item) => item.building === buildingId)) {
    const levelOk = Number(prod.level ?? 0) >= Number(recipe.level ?? 1);
    const inputText = Object.entries(recipe.inputs ?? {})
      .map(([goodsId, count]) => `${goodsById.get(goodsId)?.name ?? goodsId}×${count}`)
      .join(" + ");
    const output = goodsById.get(recipe.output);
    const chance = Math.round(Game.craftSuccessChance(recipe, assigned, buildingId) * 100);
    const extraChance = Math.round(Game.craftExtraOutputChance(assigned) * 100);
    const check = Game.canStartRecipe(state, recipe, goodsList, buildings);

    const card = el("div", "recipe-card");
    const main = el("div", "emp-main");
    main.append(
      el("span", "emp-name", `${recipe.name} ×${recipe.output_count}`),
      el("span", "emp-meta", `需 ${name} Lv.${recipe.level} · ${inputText} → ${output?.name ?? recipe.output}`),
      el("span", "emp-meta", `成功率 ${chance}%${extraChance > 0 ? ` · 额外产出 ${extraChance}%` : ""} · ${recipe.days} 天 · 工资 ${recipe.wage}`),
    );
    card.append(main);

    const start = miniButton("开工", "jade", () => doStartRecipe(recipe.id));
    start.disabled = !levelOk || !check.ok;
    start.title = !levelOk ? `需${name} Lv.${recipe.level}` : check.reason ?? "开工";
    card.append(start);
    dom.shopPanel.append(card);
  }
}

function doBuildBuilding(buildingId) {
  const result = Game.buildCrafting(state, buildingId, buildings);
  const name = Game.buildingDef(buildings, buildingId)?.name ?? buildingId;
  hintText = result.ok
    ? `${name} 升到 Lv.${result.level.level}，花费 ${result.cost} 灵石。`
    : `建造失败：${result.reason}`;
  render();
}

function doAssign(employeeId, buildingId) {
  const result = Game.assignEmployee(state, employeeId, buildingId, buildings);
  hintText = result.ok
    ? `${result.employee.name} 已驻店。`
    : `分配失败：${result.reason}`;
  render();
}

function doUnassign(buildingId) {
  const result = Game.unassignEmployee(state, buildingId);
  hintText = result.ok ? "已撤下驻店雇员。" : `撤下失败：${result.reason}`;
  render();
}

function doStartRecipe(recipeId) {
  const recipe = recipes.find((item) => item.id === recipeId);
  if (!recipe) return;
  const result = Game.startRecipe(state, recipe, goodsList, buildings);
  hintText = result.ok
    ? `${recipe.name} 开工，扣工资 ${result.wage} 灵石；`
      + (result.job.daysLeft <= 1 ? "本次日结出炉。" : `${result.job.daysLeft} 次日结后出炉。`)
    : `开工失败：${result.reason}`;
  render();
}

// ────────────────────────── 宗门面板 ──────────────────────────

function realmNameByIndex(index) {
  const safe = Math.max(0, Math.min(Game.REALMS.length - 1, Math.floor(Number(index) || 0)));
  return Game.REALMS[safe]?.name ?? "—";
}

function renderFactionTab() {
  const info = factionInfo(state.faction?.id);
  if (!info) {
    dom.shopPanel.append(el("p", "stat muted", "还没有选择道途；选择后店主形象与专属货品才会生效。"));
    dom.shopPanel.append(mkButton("选择道途", "gold", () => openFactionPicker(true)));
    return;
  }

  const card = el("div", "faction-info");
  card.append(artBox(portraitPng(info.owner_cast, "happy"), portraitSvg(info.owner_cast, "happy"), "faction-art"));
  const body = el("div", "faction-body");
  body.append(el("h4", "panel-subtitle", info.name), el("p", "stat muted", info.desc ?? ""));
  card.append(body);
  dom.shopPanel.append(card);
  dom.shopPanel.append(el("p", "stat muted", "道途决定店主形象与专属货品；当前版本选择后不可更改。"));

  dom.shopPanel.append(el("h4", "panel-subtitle", "专属货品"));
  const exclusive = goodsList.filter((goods) => (goods.factions ?? []).includes(info.id));
  if (exclusive.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", "暂无专属货品。"));
    return;
  }
  for (const goods of exclusive) {
    const row = el("div", "faction-goods-row");
    row.append(artBox(goodsIconPng(goods.category, goods.rarity), goodsIconSvg(goods.category, goods.rarity), "goods-icon"));
    row.append(el("span", "goods-name", goods.name));
    row.append(el("span", "goods-meta", `Lv.${goods.unlock_level} · 约 ${goods.base_price} 灵石`));
    dom.shopPanel.append(row);
  }
}

function renderSectTab() {
  const info = Game.sectInfo(state, sects);
  const preview = Game.sectTaxPreview(state, sects);
  const sect = state.sect ?? {};

  dom.shopPanel.append(el("h4", "panel-subtitle", `宗门 · ${info.name}`));
  const summary = el("div", "emp-summary");
  summary.append(
    el("span", "stat", `好感 ${sect.favor ?? 0}/100`),
    el("span", "stat jade", `${preview.daysLeft} 天后缴税`),
    el("span", "stat muted", `本月营收 ${preview.revenue}`),
    el("span", "stat", preview.exempt ? "修为豁免" : `预计税 ${preview.due}`),
  );
  dom.shopPanel.append(summary);
  if (info.desc) dom.shopPanel.append(el("p", "stat muted", info.desc));

  const ruleRow = el("div", "emp-card");
  ruleRow.append(el("span", "emp-meta",
    `税率 ${Math.round(Number(info.tax_rate ?? 0) * 100)}% · 底额 ${info.base_tax} + 店级×100 · ` +
    `豁免 ${realmNameByIndex(info.exempt_realm_index)} · 支持 ${realmNameByIndex(info.support_realm_index)}`));
  dom.shopPanel.append(ruleRow);

  if (preview.debt > 0) {
    const debtRow = el("div", "emp-card");
    debtRow.append(
      el("span", "emp-name", `欠税 ${preview.debt}`),
      el("span", "emp-meta", `连续欠税 ${sect.debtMonths ?? 0}/2 月`),
    );
    const pay = miniButton(`补缴 ${Math.min(state.money, preview.debt)}`, "gold", doPayDebt);
    pay.disabled = state.money <= 0;
    debtRow.append(pay);
    dom.shopPanel.append(debtRow);
  }
  if (preview.supportLocked) {
    dom.shopPanel.append(el("p", "stat muted", "欠税两月，宗门支持已停；补清欠税后恢复。"));
  }

  dom.shopPanel.append(el("h4", "panel-subtitle", "宗门供货"));
  const offer = sect.supportOffer;
  if (!offer) {
    dom.shopPanel.append(el("p", "stat muted",
      Number(state.realmIndex ?? 0) >= Number(info.support_realm_index ?? 99)
        ? "本次供货已购或待下次缴税刷新。"
        : `修为到 ${realmNameByIndex(info.support_realm_index)} 后，每次缴税刷新一件七折货。`));
  } else {
    const goods = goodsById.get(offer.goodsId);
    const cap = Game.capFor(state, shopLevels);
    const stock = goods ? Game.stockOf(state, offer.goodsId) : 0;
    const card = el("div", "recipe-card");
    const main = el("div", "emp-main");
    main.append(
      el("span", "emp-name", `${goods?.name ?? offer.goodsId} · 七折`),
      el("span", "emp-meta", `价格 ${offer.price} · 库存 ${stock}/${cap}`),
    );
    card.append(main);
    const buy = miniButton(`购入 ${offer.price}`, "gold", doBuySupport);
    buy.disabled = preview.supportLocked || state.money < offer.price || stock >= cap;
    buy.title = preview.supportLocked ? "欠税未清" : state.money < offer.price ? "灵石不足" : stock >= cap ? "库存已满" : "购入";
    card.append(buy);
    dom.shopPanel.append(card);
  }

  dom.shopPanel.append(el("h4", "panel-subtitle", "改投宗门"));
  for (const target of sects) {
    if (target.id === info.id) continue;
    const card = el("div", "emp-card");
    const main = el("div", "emp-main");
    main.append(
      el("span", "emp-name", target.name),
      el("span", "emp-meta",
        `税率 ${Math.round(Number(target.tax_rate ?? 0) * 100)}% · 底额 ${target.base_tax} · ${target.desc ?? ""}`),
    );
    card.append(main);
    const canSwitch = !sect.switched && Number(state.shopLevel) >= 2 && state.money >= Game.RULES.sectSwitchCost;
    const button = miniButton(`改投 ${Game.RULES.sectSwitchCost}`, "", () => doSwitchSect(target.id));
    button.disabled = !canSwitch;
    button.title = sect.switched ? "只能改投一次" : Number(state.shopLevel) < 2 ? "需铺子 Lv.2" : state.money < Game.RULES.sectSwitchCost ? "灵石不足" : "改投";
    card.append(button);
    dom.shopPanel.append(card);
  }
  if (sect.switched) dom.shopPanel.append(el("p", "stat muted", "已经改投过一次，不能再换。"));
}

function doSwitchSect(sectId) {
  const result = Game.switchSect(state, sectId, sects);
  hintText = result.ok
    ? `改投 ${result.sect.name}，花费 ${result.cost} 灵石；税期从今天重新计算。`
    : `改投失败：${result.reason}`;
  render();
}

function doBuySupport() {
  const result = Game.buySectSupport(state, goodsList, shopLevels, sects);
  hintText = result.ok
    ? `${result.goods.name} 七折购入，花 ${result.price} 灵石。`
    : `购入失败：${result.reason}`;
  render();
}

function doPayDebt() {
  const result = Game.paySectDebt(state);
  hintText = result.ok
    ? `补缴 ${result.paid} 灵石，剩余欠税 ${result.debt}。`
    : `补缴失败：${result.reason}`;
  render();
}

// ────────────────────────── 拍卖 / 委托 / 寄卖面板 ──────────────────────────

function needText(need) {
  return Object.entries(need ?? {})
    .map(([goodsId, count]) => `${goodsById.get(goodsId)?.name ?? goodsId}×${count}`)
    .join(" + ");
}

function renderAuctionTab() {
  const level = Number(state.shopLevel);
  const auction = state.auction ?? { lots: [], nextDay: 30 };
  const commissions = state.commissions ?? { available: [], active: [], nextDay: 30 };
  const consignments = state.consignments ?? [];

  dom.shopPanel.append(el("h4", "panel-subtitle", "拍卖行"));
  if (level < Game.RULES.auctionUnlockLevel) {
    dom.shopPanel.append(el("p", "stat muted", `需铺子 Lv.${Game.RULES.auctionUnlockLevel} 解锁拍卖与委托。`));
  } else if (auction.lots.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", `下次拍卖在 ${Math.max(0, auction.nextDay - state.day)} 天后。`));
  } else {
    auction.lots.forEach((lot, index) => {
      const goods = goodsById.get(lot.goodsId);
      const card = el("div", "recipe-card");
      const main = el("div", "emp-main");
      const nextBid = Math.max(Number(lot.currentBid) + 1, Math.round(Number(lot.currentBid) * (1 + Game.RULES.auctionBidStep)));
      const nextTotal = Math.round(nextBid * (1 + Game.RULES.auctionBuyerPremium));
      main.append(
        el("span", "emp-name", goods?.name ?? lot.goodsId),
        el("span", "emp-meta", `起拍 ${lot.startPrice} · 当前 ${lot.currentBid} · 剩余 ${lot.roundsLeft} 轮`),
        el("span", "emp-meta",
          lot.status === "won" ? `已拍下，成交 ${lot.total}` :
          lot.status === "lost" ? "被对手拍走" :
          `下次出价 ${nextBid}，含佣共 ${nextTotal}`),
      );
      card.append(main);
      if (lot.status === "open") {
        const cap = Game.capFor(state, shopLevels);
        const bid = miniButton(`出价 ${nextBid}`, "gold", () => doAuctionBid(index));
        bid.disabled = state.money < nextTotal || Game.stockOf(state, lot.goodsId) >= cap;
        bid.title = state.money < nextTotal ? "灵石不足" : Game.stockOf(state, lot.goodsId) >= cap ? "库存已满" : "出价";
        card.append(bid);
      }
      dom.shopPanel.append(card);
    });
  }

  dom.shopPanel.append(el("h4", "panel-subtitle", "宗门委托"));
  if (commissions.available.length === 0 && commissions.active.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", `下次委托在 ${Math.max(0, commissions.nextDay - state.day)} 天后刷新。`));
  }
  for (const offer of commissions.available) {
    const card = el("div", "recipe-card");
    const main = el("div", "emp-main");
    main.append(
      el("span", "emp-name", offer.title),
      el("span", "emp-meta", `需要 ${needText(offer.need)} · ${offer.daysLeft} 天内`),
      el("span", "emp-meta", `报酬 ${offer.reward} 灵石 · 好感 +${offer.favor}`),
    );
    card.append(main);
    card.append(miniButton("接下", "gold", () => doAcceptCommission(offer.uid)));
    dom.shopPanel.append(card);
  }
  for (const active of commissions.active) {
    const card = el("div", "recipe-card");
    const main = el("div", "emp-main");
    const ready = Object.entries(active.need ?? {}).every(
      ([goodsId, count]) => Game.stockOf(state, goodsId) >= Number(count),
    );
    main.append(
      el("span", "emp-name", active.title),
      el("span", "emp-meta", `需要 ${needText(active.need)} · 剩 ${active.daysLeft} 天`),
      el("span", "emp-meta", `报酬 ${active.reward} · 好感 +${active.favor}`),
    );
    card.append(main);
    const deliver = miniButton("交付", "jade", () => doDeliverCommission(active.uid));
    deliver.disabled = !ready;
    deliver.title = ready ? "交付" : "货物不足";
    card.append(deliver);
    dom.shopPanel.append(card);
  }

  dom.shopPanel.append(el("h4", "panel-subtitle", "寄卖"));
  if (consignments.length >= Game.RULES.consignmentMax) {
    dom.shopPanel.append(el("p", "stat muted", `寄卖位已满（${Game.RULES.consignmentMax} 个）。`));
  } else {
    const stockGoods = goodsList.filter((goods) => Game.stockOf(state, goods.id) > 0);
    if (stockGoods.length === 0) {
      dom.shopPanel.append(el("p", "stat muted", "仓库里没有可寄卖的货。"));
    } else {
      const select = document.createElement("select");
      select.className = "select";
      for (const goods of stockGoods) {
        const option = document.createElement("option");
        option.value = goods.id;
        option.textContent = `${goods.name}（存 ${Game.stockOf(state, goods.id)}）`;
        select.append(option);
      }
      const priceSelect = document.createElement("select");
      priceSelect.className = "select";
      for (const [value, label] of [["0.9", "九折"], ["1", "市价"], ["1.1", "加价一成"]]) {
        const option = document.createElement("option");
        option.value = value;
        option.textContent = label;
        priceSelect.append(option);
      }
      priceSelect.value = "1";
      const row = el("div", "craft-assign");
      row.append(select, priceSelect, miniButton("寄卖", "gold", () => doConsign(select.value, Number(priceSelect.value))));
      dom.shopPanel.append(row);
    }
  }

  for (const entry of consignments) {
    const goods = goodsById.get(entry.goodsId);
    const card = el("div", "recipe-card");
    const main = el("div", "emp-main");
    main.append(
      el("span", "emp-name", goods?.name ?? entry.goodsId),
      el("span", "emp-meta", `标价 ${entry.price} · 剩 ${entry.daysLeft} 天 · 成交抽佣 15%`),
    );
    card.append(main);
    card.append(miniButton("撤回", "", () => doWithdrawConsignment(entry.uid)));
    dom.shopPanel.append(card);
  }
}

function doAuctionBid(index) {
  const result = Game.auctionBid(state, index, goodsList, shopLevels);
  if (!result.ok) {
    hintText = `出价失败：${result.reason}`;
  } else if (result.won) {
    hintText = `拍下！成交 ${result.total} 灵石（含 10% 佣金）。`;
  } else if (result.roundsLeft > 0) {
    hintText = `对手跟上，还剩 ${result.roundsLeft} 轮。`;
  } else {
    hintText = "对手最后一轮压过你，拍品被买走。";
  }
  render();
}

function doAcceptCommission(uid) {
  const result = Game.acceptCommission(state, uid);
  hintText = result.ok ? `接下委托：${result.commission.title}。` : `接取失败：${result.reason}`;
  render();
}

function doDeliverCommission(uid) {
  const result = Game.deliverCommission(state, uid, goodsList, sects);
  hintText = result.ok
    ? `交付 ${result.commission.title}，得 ${result.commission.reward} 灵石、好感 +${result.commission.favor}。`
    : `交付失败：${result.reason}`;
  render();
}

function doConsign(goodsId, priceFactor) {
  const result = Game.listConsignment(state, goodsId, priceFactor, goodsList);
  hintText = result.ok
    ? `已寄卖，标价 ${result.consignment.price}，7 天后未售退回。`
    : `寄卖失败：${result.reason}`;
  render();
}

function doWithdrawConsignment(uid) {
  const result = Game.withdrawConsignment(state, uid, goodsList, shopLevels);
  hintText = result.ok ? "已撤回寄卖。" : `撤回失败：${result.reason}`;
  render();
}

// ────────────────────────── 地图 / 迁店 ──────────────────────────

function renderMapTab() {
  const currentRegion = Game.regionInfo(state, regions);
  const regionState = state.region ?? {};

  dom.shopPanel.append(el("h4", "panel-subtitle", `当前：${currentRegion.name}`));
  dom.shopPanel.append(el("p", "stat muted", currentRegion.desc ?? ""));
  const summary = el("div", "emp-summary");
  summary.append(
    el("span", "stat", `日租 ${regionState.rent ?? 0}`),
    el("span", "stat muted", `税 ×${regionState.taxModifier ?? 1}`),
    el("span", "stat muted", `风险 ×${regionState.risk ?? 1}`),
    el("span", "stat muted", `客流 ×${regionState.customerModifier ?? 1}`),
    el("span", "stat muted", `预算 ×${regionState.budgetModifier ?? 1}`),
  );
  dom.shopPanel.append(summary);

  dom.shopPanel.append(el("h4", "panel-subtitle", "可去地区"));
  const busy = Boolean(current) || queue.length > 0 || (state.events?.pending?.length ?? 0) > 0;
  for (const region of regions) {
    const card = el("div", "recipe-card");
    const main = el("div", "emp-main");
    const lock = Game.regionLockReason(state, region);
    main.append(
      el("span", "emp-name", `${region.name}${region.id === regionState.current ? "（当前）" : ""}`),
      el("span", "emp-meta", region.desc ?? ""),
      el("span", "emp-meta",
        `租 ${region.rent} · 税×${region.tax_modifier} · 风险×${region.risk} · ` +
        `客流×${region.customer_modifier} · 预算×${region.budget_modifier}`),
    );
    if (lock) main.append(el("span", "emp-meta queue-wait-low", lock));
    card.append(main);

    const isCurrent = region.id === regionState.current;
    const button = miniButton(isCurrent ? "当前经营地" : `迁店 ${region.travel_cost}`, "gold", () => doTravel(region.id));
    button.disabled = isCurrent || Boolean(lock) || state.money < Number(region.travel_cost ?? 0) || busy;
    button.title = isCurrent ? "已经在本地区" : lock ? lock : state.money < Number(region.travel_cost ?? 0) ? "灵石不足" : busy ? "先接待完客人/处理事件" : "迁店";
    card.append(button);
    dom.shopPanel.append(card);
  }
}

function renderAchievementTab() {
  const status = Achievements.achievementStatus(state, achievementData);
  const summary = el("div", "emp-summary");
  summary.append(
    el("span", "stat", `成就 ${status.unlockedCount}/${status.total}`),
    el("span", "stat muted", `分类 ${status.categories.length}`),
  );
  dom.shopPanel.append(summary);
  const milestones = Achievements.achievementMilestoneStatus(state, achievementMilestoneData);
  dom.shopPanel.append(el("p", "stat muted",
    `阶段奖励：${milestones.map((item) => `${item.count} 项 ${item.claimed ? "已领" : item.reached ? "可领" : "未达"} +${item.money}`).join(" · ")}`));
  for (const category of status.categories) {
    dom.shopPanel.append(el("h4", "panel-subtitle", category));
    for (const item of status.list.filter((entry) => entry.category === category)) {
      const card = el("div", `ach-card${item.unlocked ? " unlocked" : ""}`);
      const main = el("div", "emp-main");
      const title = item.hidden && !item.unlocked ? "？？？" : item.name;
      const desc = item.hidden && !item.unlocked ? "达成后揭晓" : item.desc;
      main.append(
        el("span", "emp-name", title),
        el("span", "emp-meta", desc),
        el("span", "emp-meta", `${Math.min(item.current, item.target)} / ${item.target}`),
      );
      card.append(main);
      if (item.unlocked) {
        card.append(el("span", "ach-badge", `已解锁 · 第 ${item.day} 天`));
      }
      const bar = el("div", "ach-bar");
      const fill = el("div", "ach-fill");
      fill.style.width = `${item.unlocked ? 100 : item.percent}%`;
      bar.append(fill);
      card.append(bar);
      dom.shopPanel.append(card);
    }
  }
}

function renderDailyTab() {
  const status = Daily.dailyStatus(state, dailyTaskData);
  const summary = el("div", "emp-summary");
  summary.append(
    el("span", "stat", `第 ${status.day} 天任务`),
    el("span", "stat muted", `已领取 ${status.claimedCount}/${status.tasks.length}`),
  );
  dom.shopPanel.append(summary);
  if (status.tasks.length === 0) {
    dom.shopPanel.append(el("p", "stat muted", "今天没有可接的任务。"));
    return;
  }
  for (const task of status.tasks) {
    const card = el("div", `ach-card${task.claimed ? " unlocked" : ""}`);
    const main = el("div", "emp-main");
    main.append(
      el("span", "emp-name", task.name),
      el("span", "emp-meta", task.desc),
      el("span", "emp-meta",
        `${Math.min(task.current, task.target)} / ${task.target} · 奖励 ${task.reward} 灵石`),
    );
    card.append(main);
    const btn = miniButton(task.claimed ? "已领取" : `领取 ${task.reward}`, "gold", () => doClaimDaily(task.id));
    btn.disabled = task.claimed || task.current < task.target;
    btn.title = task.claimed ? "今天已经领过"
      : task.current < task.target ? "任务尚未完成" : "领取奖励";
    card.append(btn);
    if (task.claimed) card.append(el("span", "ach-badge", "已领取"));
    const bar = el("div", "ach-bar");
    const fill = el("div", "ach-fill");
    fill.style.width = `${task.claimed ? 100 : task.percent}%`;
    bar.append(fill);
    card.append(bar);
    dom.shopPanel.append(card);
  }
}

function doClaimDaily(taskId) {
  const result = Daily.claimDailyTask(state, taskId, dailyTaskData);
  hintText = result.ok
    ? `任务完成：${result.task.name} · ${result.reward} 灵石。`
    : `领取失败：${result.reason}`;
  render();
}

function renderDecorTab() {
  const summary = Decorations.decorationSummary(state, decorationData);
  const info = el("div", "emp-summary");
  info.append(
    el("span", "stat", `装修 ${summary.ownedCount}/${summary.list.length}`),
    el("span", "stat muted", `预算 +${Math.round(summary.budgetBonus * 100)}%`),
    el("span", "stat muted", `客流 +${summary.customerBonus}`),
    el("span", "stat muted", `耐心 +${summary.waitBonus}`),
    el("span", "stat muted", `声望 +${summary.reputationBonus}`),
  );
  dom.shopPanel.append(info);
  const styleRow = el("div", "emp-summary");
  for (const style of Decorations.STYLES) {
    const btn = miniButton(style.name, summary.style === style.id ? "gold" : "", () => {
      Decorations.setDecorationStyle(state, style.id);
      render();
    });
    btn.title = style.desc;
    styleRow.append(btn);
  }
  dom.shopPanel.append(styleRow);

  dom.shopPanel.append(el("h4", "panel-subtitle", "可装修项目"));
  for (const item of summary.list) {
    const card = el("div", `ach-card${item.owned ? " unlocked" : ""}`);
    const main = el("div", "emp-main");
    const effects = [];
    if (Number(item.effects.budget_bonus ?? 0) > 0) effects.push(`预算 +${Math.round(Number(item.effects.budget_bonus) * 100)}%`);
    if (Number(item.effects.customer_bonus ?? 0) > 0) effects.push(`客流 +${Number(item.effects.customer_bonus)}`);
    if (Number(item.effects.wait_bonus ?? 0) > 0) effects.push(`耐心 +${Number(item.effects.wait_bonus)}`);
    if (Number(item.effects.reputation ?? 0) > 0) effects.push(`声望 +${Number(item.effects.reputation)}`);
    main.append(
      el("span", "emp-name", `${item.name} · ${item.category}`),
      el("span", "emp-meta", item.desc),
      el("span", "emp-meta", `${effects.join(" · ")} · 需 Lv.${item.requiredLevel} · ${item.cost} 灵石`),
    );
    card.append(main);
    if (item.owned) {
      card.append(el("span", "ach-badge", "已购置"));
    } else {
      const levelOk = Number(state.shopLevel) >= item.requiredLevel;
      const moneyOk = state.money >= item.cost;
      const buy = miniButton(`购置 ${item.cost}`, "gold", () => doBuyDecoration(item.id));
      buy.disabled = !levelOk || !moneyOk;
      buy.title = !levelOk ? `需铺子 Lv.${item.requiredLevel}`
        : !moneyOk ? "灵石不足" : "购置后永久生效";
      card.append(buy);
    }
    dom.shopPanel.append(card);
  }
}

function doBuyDecoration(decorationId) {
  const result = Decorations.buyDecoration(state, decorationId, decorationData);
  hintText = result.ok
    ? `已购置「${result.decoration.name}」，花费 ${result.cost} 灵石。`
    : `购置失败：${result.reason}`;
  render();
}

function doTravel(regionId) {
  if (current || queue.length > 0) {
    hintText = "先把门口的客人接待完，再谈迁店。";
    render();
    return;
  }
  if ((state.events?.pending?.length ?? 0) > 0) {
    hintText = "先处理门外的事，再谈迁店。";
    render();
    return;
  }
  const result = Game.travelToRegion(state, regionId, regions, shopLevels);
  if (!result.ok) {
    hintText = `迁店失败：${result.reason}`;
    render();
    return;
  }
  queue = [];
  state.queue = [];
  state.peddler = null;
  resetCounter();
  hintText = `搬到 ${result.region.name}，花 ${result.cost} 灵石；今天歇业，结账收店后明日在新区开门。`;
  render();
}

// ────────────────────────── 进货面板 ──────────────────────────

function switchTab(next) {
  tab = next;
  render();
}

function changePlan(goodsId, delta) {
  const goods = goodsById.get(goodsId);
  if (!goods) return;
  const cap = Game.capFor(state, shopLevels);
  const room = Math.max(0, cap - Game.stockOf(state, goodsId));
  const value = Math.min(room, Math.max(0, (restockPlan[goodsId] ?? 0) + delta));
  if (value <= 0) delete restockPlan[goodsId];
  else restockPlan[goodsId] = value;
  render();
}

function fillPlan() {
  // 全补满：补到当前等级库存上限，成本最高
  restockPlan = Game.planRestock(state, goodsList, shopLevels).plan;
  hintText = "已按库存上限填满计划，确认前还能改。";
  render();
}

function fillPlanByDemand() {
  // 与每日自动补货同一套规则：昨日各品类销量 + 2，每种至少 1 件
  restockPlan = Game.planAutoRestock(state, goodsList, shopLevels).plan;
  hintText = "已按昨日各品类销量 + 2 填好计划，确认前还能改。";
  render();
}

function confirmRestock() {
  const spent = Game.restockManual(state, restockPlan, goodsList, shopLevels);
  restockPlan = {};
  dialogueText = `伙计把货一件件搬上架（支出 ${spent} 灵石）。`;
  hintText = spent > 0 ? `进货花了 ${spent} 灵石。` : "这些货已经满了，没花钱。";
  render();
}

function toggleGroup(category) {
  if (collapsed.has(category)) collapsed.delete(category);
  else collapsed.add(category);
  render();
}

// ────────────────────────── 内部 ──────────────────────────

function basketItems() {
  return basket.map((id) => ({ goods: goodsById.get(id) })).filter((item) => item.goods);
}

function basketCount(goodsId) {
  return basket.filter((id) => id === goodsId).length;
}

function settleBasket(price) {
  const items = basketItems();
  Game.recordBasketDeal(state, items, price);
  resetCounter();
}

function resetCounter() {
  current = null;
  basket = [];
  offeredPrice = 0;
  counterPrice = 0;
  phase = "idle";
  guestMood = "happy";
  appraised = new Set();
}

function consumePatience() {
  current.patienceLeft = Math.max(0, Number(current.patienceLeft ?? 1) - 1);
  current.annoyed = Number(current.annoyed ?? 0) + 1;

  if (current.patienceLeft <= 0) {
    const who = current.name;
    Game.recordWalkaway(state);
    dialogueText += `\n\n${who} 摇摇头走了。\n（耐心耗尽，声望 -1）`;
    resetCounter();
  } else {
    dialogueText += `\n（对方耐心还剩 ${current.patienceLeft}）`;
  }
}

function formatSavedAt(value) {
  if (!value) return "";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return "";
  return date.toLocaleString("zh-CN", {
    month: "2-digit",
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function saveStatusText() {
  return lastSavedAt ? `上次存档 ${formatSavedAt(lastSavedAt)}` : "未存档";
}

function updateSaveStatus() {
  const node = dom.bottombar.querySelector(".save-status");
  if (node) node.textContent = saveStatusText();
}

function canSaveNow() {
  return Boolean(state) && !current && phase === "idle";
}

function saveAuto() {
  if (!canSaveNow()) return null;
  const payload = SaveStore.writeSlot(SaveStore.AUTO_SLOT, state);
  if (!payload) return null;
  lastSavedAt = payload.savedAt;
  updateSaveStatus();
  return payload;
}

function startAutoSave() {
  if (autoSaveTimer) window.clearInterval(autoSaveTimer);
  autoSaveTimer = window.setInterval(() => {
    if (canSaveNow()) saveAuto();
  }, 5 * 60 * 1000);
}

function openModal(panel) {
  dom.modalLayer.replaceChildren(panel);
  dom.modalLayer.classList.remove("hidden");
}

function closeModal() {
  if (!dom.modalLayer) return;
  dom.modalLayer.classList.add("hidden");
  dom.modalLayer.replaceChildren();
}

function slotSummary(item) {
  if (item.empty) return "空槽位";
  if (item.corrupt) return "存档损坏";
  const realm = Game.REALMS[item.realmIndex]?.name ?? "";
  return `第 ${item.day} 天 · Lv.${item.shopLevel}${realm ? ` · ${realm}` : ""}`;
}

function slotTime(item) {
  const parts = [`${item.money} 灵石`];
  const time = formatSavedAt(item.savedAt);
  if (time) parts.push(time);
  return parts.join(" · ");
}

function slotCard(item, mode, fromTitle) {
  const card = el("div", "slot-card");
  const head = el("div", "slot-head");
  head.append(el("span", "slot-name", item.label));
  head.append(el("span", "slot-meta", slotSummary(item)));
  card.append(head);

  if (!item.empty && !item.corrupt) {
    card.append(el("p", "slot-meta", slotTime(item)));
  }

  const actions = el("div", "slot-actions");
  if (mode === "save") {
    if (item.kind === "manual") {
      const save = mkButton(item.empty ? "保存" : "覆盖", item.empty ? "gold" : "", () => {
        if (!item.empty && !window.confirm(`覆盖「${item.label}」吗？`)) return;
        saveToSlot(item.slot);
      });
      save.disabled = !canSaveNow();
      actions.append(save);
    } else {
      actions.append(el("span", "slot-meta", "自动写入，不可手动保存"));
    }
  } else {
    const load = mkButton("读取", "gold", () => loadFromSlot(item.slot));
    load.disabled = item.empty || item.corrupt;
    actions.append(load);
  }

  if (!item.empty) {
    const remove = miniButton("删除", "", () => {
      if (!window.confirm(`删除「${item.label}」吗？`)) return;
      SaveStore.deleteSlot(item.slot);
      openSlotPanel(mode, fromTitle);
    });
    actions.append(remove);
  }

  card.append(actions);
  return card;
}

function openSlotPanel(mode, fromTitle = false) {
  const panel = el("div", "modal slot-modal");
  const head = el("div", "modal-head");
  head.append(el("h2", "modal-title", mode === "save" ? "存档" : "读档"));
  head.append(
    miniButton("关闭", "", () => {
      if (fromTitle) showStartScreen();
      else closeModal();
    }),
  );
  panel.append(head);

  panel.append(
    el(
      "p",
      "modal-sub",
      mode === "save"
        ? "选择要写入的槽位；自动槽只读。"
        : "选择一个存档读取；读取会丢弃当前未保存的接待进度。",
    ),
  );

  if (mode === "save" && !canSaveNow()) {
    panel.append(
      el("p", "modal-note", "当前正在接待，先送客或收店后再存档；自动存档也会跳过接待中的时段。"),
    );
  }

  const list = el("div", "slot-list");
  for (const item of SaveStore.listSlots()) list.append(slotCard(item, mode, fromTitle));
  panel.append(list);
  openModal(panel);
}

function openSavePanel() {
  openSlotPanel("save");
}

function openLoadPanel() {
  openSlotPanel("load", !state);
}

function saveToSlot(slot) {
  if (!canSaveNow()) {
    hintText = "接待中不能存档；先送客或收店。";
    render();
    return;
  }
  const payload = SaveStore.writeSlot(slot, state);
  if (!payload) {
    hintText = "存档失败：浏览器本地存储不可用。";
    render();
    return;
  }
  lastSavedAt = payload.savedAt;
  hintText = `已保存到「${SaveStore.slotLabel(slot)}」：第 ${state.day} 天。`;
  closeModal();
  render();
}

function applyLoadedState(loaded, savedAt) {
  state = loaded;
  queue = loaded.queue.length > 0
    ? loaded.queue
    : Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels, Game.queueWaitBonus(state) + Decorations.decorationWaitBonus(state, decorationData), state.region, Game.salesBudgetBonus(state) + Decorations.decorationBudgetBonus(state, decorationData), Decorations.decorationCustomerBonus(state, decorationData));
  state.queue = queue;
  state.peddler = Game.rollPeddler(state, peddlers, goodsList, shopLevels);
  Game.refreshAuctions(state, auctionPool, goodsList, shopLevels);
  Game.refreshCommissions(state, commissionTemplates, shopLevels);
  resetCounter();
  appraised = new Set();
  restockPlan = {};
  guestMood = "happy";
  lastSavedAt = savedAt ?? "";
  lastShopLevel = -1;
  guestNode = null;
  guestKey = "";
  guestRenderedMood = "";
  ownerNode = null;
  ownerFaction = "";
  startAutoSave();
}

function loadFromSlot(slot) {
  const payload = SaveStore.readSlot(slot);
  const loaded = Game.deserialize(payload, goodsList, shopLevels);
  if (!loaded) {
    hintText = "存档损坏或版本不兼容。";
    render();
    return;
  }
  if (current || basket.length > 0) {
    if (!window.confirm("当前接待进度未保存，确定读取吗？")) return;
  }
  loaded.legacy = Endings.mergeLegacy(loaded.legacy, SaveStore.readLegacy());
  SaveStore.writeLegacy(loaded.legacy);
  applyLoadedState(loaded, payload?.savedAt);
  dialogueText = `读档完成：第 ${state.day} 天，Lv.${state.shopLevel}。`;
  hintText = `已读取「${SaveStore.slotLabel(slot)}」：第 ${state.day} 天。`;
  closeModal();
  render();
  if (!state.faction?.chosen) openFactionPicker(true);
}

function factionCard(info, forCurrentState, legacy = null) {
  const card = el("div", "faction-card");
  card.append(
    artBox(portraitPng(info.owner_cast, "happy"), portraitSvg(info.owner_cast, "happy"), "faction-art"),
  );
  const body = el("div", "faction-body");
  body.append(el("h3", "faction-name", info.name), el("p", "faction-desc", info.desc ?? ""));
  const exclusive = goodsList.filter((goods) => (goods.factions ?? []).includes(info.id));
  body.append(
    el("p", "faction-goods", `专属货品：${exclusive.map((goods) => goods.name).join("、") || "暂无"}`),
  );
  card.append(body);
  card.append(
    mkButton("选择此道", "gold", () => {
      if (forCurrentState) assignFaction(info.id);
      else startNewGame(info.id, legacy);
    }),
  );
  return card;
}

function openFactionPicker(forCurrentState = false, legacy = null) {
  const panel = el("div", "modal faction-modal");
  const head = el("div", "modal-head");
  head.append(el("h2", "modal-title", forCurrentState ? "补选道途" : "选择道途"));
  head.append(
    miniButton(forCurrentState || state ? "稍后" : "取消", "", () => {
      if (state) {
        closeModal();
        render();
      } else {
        showStartScreen();
      }
    }),
  );
  panel.append(head);
  panel.append(
    el(
      "p",
      "modal-sub",
      forCurrentState
        ? "旧存档还没有道途；选择后店主形象与货架会更新。"
        : "道途决定店主形象与专属货品；当前版本选择后不可更改。",
    ),
  );
  const list = el("div", "faction-list");
  for (const info of factions) list.append(factionCard(info, forCurrentState, legacy));
  panel.append(list);
  openModal(panel);
}

function assignFaction(factionId) {
  if (!state) return;
  state.faction = { id: factionId, chosen: true };
  ownerFaction = "";
  lastShopLevel = -1;
  restockPlan = {};
  closeModal();
  if (canSaveNow()) saveAuto();
  render();
}

function openStoryModal() {
  const status = Story.storyStatus(state, storyData, endingData);
  const panel = el("div", "modal story-modal");
  const head = el("div", "modal-head");
  head.append(
    el("h1", "modal-title", status.finished ? "主线 · 已通" : `第 ${status.chapter} 章 · ${status.chapter_title}`),
    miniButton("关闭", "", closeModal),
  );
  panel.append(head);
  panel.append(el("p", "modal-sub", `主线进度 ${status.completed}/${status.total} · 旗标 ${status.flags.length}`));

  if (status.finished) {
    panel.append(el("p", "story-step-title", "当前主线已全部完成"));
    panel.append(el("p", "modal-sub", "第四~五章已走完，接下来是选择终局。"));
    panel.append(mkButton("查看结局", "gold", openEndingModal));
  } else {
    panel.append(el("p", "story-step-title", status.title));
    panel.append(el("p", "modal-sub", status.desc));
    const list = el("div", "story-objectives");
    for (const objective of status.objectives) {
      const row = el("div", `story-objective${objective.done ? " done" : ""}`);
      row.append(
        el("span", "story-objective-label", `${objective.done ? "✓ " : ""}${objective.label}`),
        el("span", "story-objective-value", `${Math.min(objective.current, objective.target)} / ${objective.target}`),
      );
      list.append(row);
    }
    panel.append(list);
    if (status.reward?.text || Number(status.reward?.money ?? 0) > 0) {
      const parts = [];
      if (status.reward?.text) parts.push(status.reward.text);
      if (Number(status.reward?.money ?? 0) > 0) parts.push(`灵石 +${Number(status.reward.money)}`);
      panel.append(el("p", "story-reward", `奖励：${parts.join(" · ")}`));
    }
  }

  const market = Market.marketSummary(state, marketData);
  if (market.days > 0 || status.step >= 6) {
    const box = el("div", "market-box");
    box.append(el("h2", "story-done-title", `${market.name} · 坊市份额`));
    box.append(el("p", "modal-sub",
      market.days > 0
        ? `近 ${market.days} 日流水：万宝阁 ${market.player7} 灵石 · ${market.name} ${market.rival7} 灵石`
        : "收店后开始按日记账，每 7 天滚动计算份额。"));
    const bar = el("div", "market-bar");
    const fill = el("div", "market-fill");
    fill.style.width = `${Math.min(100, market.share)}%`;
    bar.append(fill);
    for (const milestone of market.milestones) {
      const tick = el("span", "market-tick");
      tick.style.left = `${milestone}%`;
      tick.title = `${milestone}% 里程碑`;
      bar.append(tick);
    }
    box.append(bar);
    box.append(el("p", "market-line", `当前份额 ${market.share}% · 历史最高 ${market.best}%`));
    box.append(el("p", "modal-note",
      `里程碑 ${market.milestones.join(" / ")}%；份额只影响主线与称号，不扣灵石、不锁玩法。`));
    panel.append(box);
  }

  const doneSteps = storyData.slice(0, status.completed);
  if (doneSteps.length > 0) {
    panel.append(el("h2", "story-done-title", "已完成"));
    const doneList = el("div", "story-done-list");
    for (const step of doneSteps) {
      doneList.append(el("div", "story-done-item", `第 ${step.chapter} 章 · ${step.title}${step.reward?.title ? ` · ${step.reward.title}` : ""}`));
    }
    panel.append(doneList);
  }
  openModal(panel);
}

function openEndingModal() {
  const status = Endings.endingStatus(state, endingData);
  const panel = el("div", "modal ending-modal");
  const head = el("div", "modal-head");
  head.append(
    el("h1", "modal-title", status.chosenEnding ? `终局 · ${status.chosenEnding.name}` : "择道 · 三结局"),
    miniButton("关闭", "", closeModal),
  );
  panel.append(head);
  panel.append(el("p", "modal-sub", status.chosenEnding
    ? `第 ${status.day} 天择道 · 已见结局 ${status.seenCount}/${status.endings.length} · 二周目 ${status.legacy.runs} 次`
    : `任一套条件达成即可选择 · 已解锁 ${status.unlockedCount}/${status.endings.length}`));

  const list = el("div", "ending-list");
  for (const ending of status.endings) {
    const card = el("div",
      `ending-card${ending.unlocked ? " unlocked" : ""}${status.chosen === ending.id ? " chosen" : ""}`);
    card.append(
      el("h2", "ending-name", ending.name),
      el("p", "ending-title", ending.title),
      el("p", "ending-desc", ending.desc),
    );
    const reqs = el("div", "ending-reqs");
    for (const requirement of ending.requirements) {
      reqs.append(el("div", `ending-req${requirement.done ? " done" : ""}`,
        `${requirement.done ? "✓ " : "· "}${requirement.label} ${Math.min(requirement.current, requirement.target)} / ${requirement.target}`));
    }
    card.append(reqs);
    card.append(el("p", "ending-gallery",
      status.legacy.endings.includes(ending.id) ? "图鉴：已见" : "图鉴：未收录"));

    if (status.chosen === ending.id) {
      card.append(el("p", "ending-chosen", "本局已择此道"));
    } else if (status.chosen) {
      card.append(el("p", "modal-note", "本局已择道，无法更改"));
    } else if (ending.unlocked) {
      card.append(mkButton("选择此结局", "gold", () => {
        const result = Endings.chooseEnding(state, ending.id, endingData);
        if (!result.ok) return;
        SaveStore.recordLegacy(state.legacy);
        if (canSaveNow()) saveAuto();
        render();
        openEndingModal();
      }));
    } else {
      card.append(el("p", "modal-note", "条件未达成"));
    }
    list.append(card);
  }
  panel.append(list);

  if (status.chosenEnding) {
    panel.append(el("p", "modal-note",
      `继承记录：已见 ${status.seenCount}/${status.endings.length} 个结局；二周目开局声望 +5，不继承灵石、铺子与库存。`));
    panel.append(mkButton("开始二周目", "jade", () => {
      if (!window.confirm("开始二周目？本局进度会结束，仅保留结局记录。")) return;
      const legacy = Endings.newGamePlusLegacy(state);
      startNewGame(state.faction?.id ?? "", legacy);
    }));
  } else if (status.unlockedCount > 0) {
    panel.append(el("p", "modal-note", "选择后本局结束，可在结局页开启二周目。"));
  }

  openModal(panel);
}

function showStartScreen(migration = null) {
  const recent = SaveStore.mostRecentSlot();
  const panel = el("div", "modal start-modal");
  panel.append(el("h1", "modal-title", "万宝阁"));
  panel.append(el("p", "modal-sub", "修仙售货铺 · 存档选择"));

  const actions = el("div", "modal-actions");
  if (recent) {
    actions.append(mkButton("继续上次", "gold", () => loadFromSlot(recent.slot)));
    panel.append(
      el("p", "modal-note", `最近存档：${recent.label} · ${slotSummary(recent)} · ${formatSavedAt(recent.savedAt)}`),
    );
  }
  actions.append(mkButton("选择存档", "", () => openSlotPanel("load", true)));
  const legacy = SaveStore.readLegacy();
  if (legacy.runs > 0) {
    actions.append(
      mkButton("二周目", "jade", () => {
        if (!window.confirm("开始二周目？只继承结局图鉴与开局声望 +5，不继承灵石、铺子与库存。")) return;
        openFactionPicker(false, legacy);
      }),
    );
  }
  actions.append(
    mkButton("新游戏", "jade", () => {
      if (SaveStore.hasAnySave() && !window.confirm("已有存档。新游戏会在第一次自动存档时覆盖自动槽，手动槽不受影响。继续？")) {
        return;
      }
      openFactionPicker(false);
    }),
  );
  panel.append(actions);
  if (legacy.runs > 0) {
    panel.append(el("p", "modal-note",
      `继承记录：已见结局 ${legacy.endings.length}/3 · 二周目 ${legacy.runs} 次 · 新周目开局声望 +5。`));
  }

  if (migration?.migrated) panel.append(el("p", "modal-note", "旧版单槽存档已迁移到「存档 1」。"));
  if (migration?.backup) panel.append(el("p", "modal-note", "「存档 1」已有新档，旧档已保留为备份。"));
  if (!SaveStore.hasStorage()) panel.append(el("p", "modal-note", "浏览器本地存储不可用，本次游戏无法存档。"));

  openModal(panel);
}

function shopStateText() {
  if (phase === "peddler") return "行商上门";
  if (phase === "counter") return "议价中";
  if (current) return "待客中";
  if ((state.events?.pending?.length ?? 0) > 0) return "门外有事";
  if (Number(state.timeLeft ?? 0) <= 0 && queue.length > 0) return "时辰用尽";
  if (queue.length === 0) return "今日已毕";
  return "待开场";
}

function tideText() {
  const tide = Game.tideFactor(state.day, state.seed);
  if (tide >= 1.06) return "灵潮高涨";
  if (tide <= 0.94) return "灵潮退落";
  return "平稳";
}

function reportText(report) {
  const lines = [
    `【第 ${report.day} 天 日结】`,
    `营业额 ${report.revenue}  ·  成本 ${report.cost}  ·  净利 ${report.profit}`,
    `成交 ${report.deals} 件  ·  走掉 ${report.walked} 人`,
    `打坐悟道 +${report.meditate} 修为`,
  ];
  if (report.autoServed > 0) lines.push(`伙计代接 ${report.autoServed} 单`);
  if (report.leftUnserved > 0) lines.push(`${report.leftUnserved} 位客人没等到接待，去了别家`);
  if (report.rent > 0) lines.push(`铺面租金 ${report.rent} 灵石`);
  if (report.wages > 0) lines.push(`雇员工资 ${report.wages} 灵石`);
  if (report.wageShortfall > 0) lines.push(`工资缺口 ${report.wageShortfall} 灵石（连续 3 天会离职）`);
  if (Array.isArray(report.quit) && report.quit.length > 0) lines.push(`${report.quit.join("、")} 离职了`);
  for (const item of Array.isArray(report.employeePromotions) ? report.employeePromotions : []) {
    lines.push(`${item.name} 升到 Lv.${item.level}`);
  }
  for (const item of Array.isArray(report.achievements) ? report.achievements : []) {
    lines.push(`成就解锁：${item.name}`);
  }
  for (const item of Array.isArray(report.achievementMilestones) ? report.achievementMilestones : []) {
    lines.push(`成就阶段奖励：${item.count} 项 · ${item.money} 灵石`);
  }
  for (const item of Array.isArray(report.crafted) ? report.crafted : []) {
    lines.push(
      item.ok
        ? `${item.building}：${item.name} ×${item.count} 出炉${item.overflow > 0 ? `（仓满溢出 ${item.overflow}）` : ""}`
        : `${item.building}：${item.name} 失败，${item.reason}`,
    );
  }
  for (const item of Array.isArray(report.consignments) ? report.consignments : []) {
    lines.push(
      item.ok
        ? `寄卖售出：${item.name}，实收 ${item.net} 灵石`
        : `寄卖到期：${item.name} 退回仓库`,
    );
  }
  for (const item of Array.isArray(report.commissions) ? report.commissions : []) {
    lines.push(`委托逾期：${item.title}（好感 -${item.penaltyFavor}，声望 -${item.penaltyRep}）`);
  }
  if (report.taxExempt) {
    lines.push("修为达标，宗门豁免本月税赋");
  } else if (report.tax > 0) {
    lines.push(`宗门税 ${report.taxPaid} / ${report.tax}${report.taxDebt > 0 ? `（欠 ${report.taxDebt}）` : ""}`);
  }
  if (report.supportOffer) lines.push("宗门七折供货已刷新");
  if (report.restock > 0) lines.push(`明日备货支出 ${report.restock} 灵石`);
  if (report.stolenPenalty > 0) lines.push(`赃物被查，罚没 ${report.stolenPenalty} 灵石（声望 -8）`);
  lines.push("", `天亮了，第 ${state.day} 天开门，当前 Lv.${state.shopLevel}。`);
  return lines.join("\n");
}

// ────────────────────────── 立绘 ──────────────────────────

function ensureOwnerNode() {
  const cast = ownerCastFor(state);
  if (ownerNode && ownerNode.isConnected && ownerFaction === cast) return;
  dom.ownerArt.replaceChildren(
    artBox(portraitPng(cast, "happy"), portraitSvg(cast, "happy"), "actor-art"),
  );
  ownerNode = dom.ownerArt.querySelector("svg, img");
  ownerFaction = cast;
}

function ensureGuestNode() {
  if (!current) {
    if (guestNode) {
      guestNode.remove();
      guestNode = null;
      guestKey = "";
      guestRenderedMood = "";
    }
    return;
  }
  const key = current.identity_key ?? "scattered";
  if (guestKey !== key || guestRenderedMood !== guestMood || !guestNode || !guestNode.isConnected) {
    dom.guestArt.replaceChildren(
      artBox(portraitPng(key, guestMood), portraitSvg(key, guestMood), "actor-art"),
    );
    guestNode = dom.guestArt.querySelector("svg, img");
    guestKey = key;
    guestRenderedMood = guestMood;
  }
  if (guestNode) guestNode.dataset.mood = guestMood;
}

function pulse(node, className, ms) {
  if (!node || !node.isConnected) return;
  node.classList.remove(className);
  void node.getBoundingClientRect();
  node.classList.add(className);
  window.setTimeout(() => {
    if (node && node.isConnected) node.classList.remove(className);
  }, ms);
}

function bumpStage() {
  dom.stage.classList.remove("bump");
  void dom.stage.getBoundingClientRect();
  dom.stage.classList.add("bump");
  window.setTimeout(() => dom.stage.classList.remove("bump"), 700);
}

function burstCoins() {
  for (let i = 0; i < 6; i += 1) {
    const coin = document.createElement("span");
    coin.className = "coin";
    coin.style.left = `${46 + i * 2.6}%`;
    coin.style.top = "58%";
    coin.style.setProperty("--dx", `${(i - 2.5) * 30}px`);
    coin.style.setProperty("--dy", `${-46 - i * 7}px`);
    dom.stage.append(coin);
    window.setTimeout(() => coin.remove(), 950);
  }
}

// ────────────────────────── 渲染 ──────────────────────────

function el(tag, className, text) {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
}

function mkButton(label, variant, onClick) {
  const button = el("button", `btn ${variant}`.trim(), label);
  button.type = "button";
  button.addEventListener("click", onClick);
  return button;
}

function miniButton(label, variant, onClick) {
  const button = mkButton(label, variant, onClick);
  button.classList.add("mini");
  return button;
}

function svgBox(markup, extraClass) {
  const holder = el("div", `svg-holder ${extraClass}`.trim());
  holder.innerHTML = markup;
  return holder;
}

function artBox(src, fallbackMarkup, extraClass, onError) {
  if (!src) return svgBox(fallbackMarkup, extraClass);
  const holder = el("div", `svg-holder ${extraClass}`.trim());
  const img = document.createElement("img");
  img.className = "art art-img";
  img.alt = "";
  img.decoding = "async";
  img.addEventListener(
    "error",
    () => {
      img.remove();
      holder.innerHTML = fallbackMarkup;
      if (onError) onError();
    },
    { once: true },
  );
  img.src = src;
  holder.append(img);
  return holder;
}

function positionShopSign() {
  const sign = dom.shopScene.querySelector(".shop-sign");
  if (!sign) return;
  const width = dom.shopScene.clientWidth;
  const height = dom.shopScene.clientHeight;
  if (!width || !height) return;
  const anchor = SHOP_SIGN_ANCHORS[state.shopLevel] ?? SHOP_SIGN_ANCHORS[1];
  const [imageWidth, imageHeight] = SHOP_IMG_SIZE;
  const scale = Math.max(width / imageWidth, height / imageHeight);
  const offsetX = (imageWidth * scale - width) / 2;
  const offsetY = (imageHeight * scale - height) / 2;
  sign.style.left = `${anchor[0] * scale - offsetX}px`;
  sign.style.top = `${anchor[1] * scale - offsetY}px`;
}

function render() {
  if (!state) {
    dom.dialogue.textContent = dialogueText;
    return;
  }
  const storyResult = Story.syncStory(state, storyData, endingData);
  if (storyResult.advanced.length > 0) {
    const last = storyResult.advanced[storyResult.advanced.length - 1];
    hintText = `主线推进：${last.title}${last.reward?.title ? ` · 获得「${last.reward.title}」` : ""}。`;
  }
  const unlockedAchievements = Achievements.syncAchievements(state, achievementData);
  if (unlockedAchievements.length > 0) {
    hintText = `成就解锁：${unlockedAchievements.map((item) => item.name).join("、")}。`;
  }
  const grantedMilestones = Achievements.grantAchievementMilestones(state, achievementMilestoneData);
  if (grantedMilestones.length > 0) {
    hintText = `成就阶段奖励：${grantedMilestones.map((item) => `${item.count} 项 · ${item.money} 灵石`).join("、")}。`;
  }
  Daily.ensureDaily(state, dailyTaskData);
  renderTop();
  renderQueueList();
  renderStage();
  renderCounterInfo();
  renderBasketArea();
  renderTabs();
  renderActions();
  renderShopPanel();

  if (dialogueText !== lastDialogue) {
    lastDialogue = dialogueText;
    pulse(guestNode, "talking", 540);
    pulse(ownerNode, "talking", 540);
  }
}

function renderTop() {
  dom.topbar.replaceChildren();
  const info = Game.levelInfo(state, shopLevels);
  const next = Game.nextLevelInfo(state, shopLevels);
  const mix = Game.crowdMix(customers, state.shopLevel);

  const left = el("div", "row");
  left.append(
    el("span", "brand", "万宝阁"),
    el("span", "level-badge", `Lv.${info.level} ${info.name}`),
    el("span", "stat gold", factionName(state.faction?.id)),
    el("span", "stat", `第 ${state.day} 天 · 第 ${state.month ?? 1} 月 · ${shopStateText()}`),
    el("span", "stat jade", `时辰 ${state.timeLeft ?? 0}/${Game.timeSlotsFor(state, shopLevels)}`),
    el("span", "stat muted",
      `${Game.regionInfo(state, regions).name} · ${Game.sectInfo(state, sects).name} · 税 ${Game.sectTaxPreview(state, sects).daysLeft} 天`),
    el("span", "stat muted", `灵潮 ${tideText()}`),
    el("span", "stat muted", `客群 练气${mix.qi}% 筑基${mix.foundation}% 金丹${mix.golden}%`),
  );
  const story = Story.storyStatus(state, storyData, endingData);
  const storyChip = miniButton(
    story.finished ? "主线已通" : `第 ${story.chapter} 章 · ${story.title} ${story.doneCount}/${story.objectiveCount}`,
    story.finished ? "" : "jade",
    openStoryModal,
  );
  storyChip.classList.add("story-chip");
  left.append(storyChip);

  const market = Market.marketSummary(state, marketData);
  if (market.days > 0 || story.step >= 6) {
    const shareChip = miniButton(
      market.days > 0 ? `${market.name} · 份额 ${market.share}%` : `${market.name} · 记账中`,
      "",
      openStoryModal,
    );
    shareChip.classList.add("story-chip", "share-chip");
    shareChip.title = `近 ${market.days} 日：万宝阁 ${market.player7} / ${market.name} ${market.rival7}`;
    left.append(shareChip);
  }

  const ending = Endings.endingStatus(state, endingData);
  if (story.finished || ending.chosen || ending.unlockedCount > 0) {
    const endingChip = miniButton(
      ending.chosenEnding ? `已择道 · ${ending.chosenEnding.name}` : `结局 ${ending.unlockedCount}/${ending.endings.length}`,
      ending.chosen ? "" : "gold",
      openEndingModal,
    );
    endingChip.classList.add("story-chip", "ending-chip");
    endingChip.title = `已见结局 ${ending.seenCount}/${ending.endings.length} · 二周目 ${ending.legacy.runs} 次`;
    left.append(endingChip);
  }

  const right = el("div", "row");
  right.append(
    el("span", "stat gold", `${state.money} 灵石`),
    el("span", "stat", `修为 ${state.cultivation} / ${Game.nextRealmNeed(state)} · ${Game.realmName(state)}`),
    el("span", "stat", `声望 ${state.reputation}`),
    el("span", "stat muted", `伙计 ${Game.clerkCount(state)} · 护卫 ${Game.guardCount(state)}`),
  );

  const nextRealm = Game.nextRealmInfo(state);
  if (nextRealm) {
    const check = Game.canBreakthrough(state);
    const breakButton = miniButton(
      check.ok ? `突破（${check.cost}）` : `突破需 ${check.cost} / 修为 ${nextRealm.need}`,
      check.ok ? "gold" : "",
      doBreakthrough,
    );
    breakButton.disabled = !check.ok;
    breakButton.title = check.ok ? "消耗灵石突破" : check.reason;
    right.append(breakButton);
  }

  if (next) {
    const ready = state.cultivation >= Number(next.cultivation) && state.money >= Number(next.cost);
    const upgradeButton = mkButton(
      ready ? `升级到 Lv.${next.level}（${next.cost}）` : `升级需 ${next.cost} 灵石 / 修为 ${next.cultivation}`,
      ready ? "gold" : "",
      upgradeShop,
    );
    upgradeButton.classList.add("upgrade");
    upgradeButton.disabled = !ready;
    right.append(upgradeButton);
  } else {
    right.append(el("span", "stat muted", "已是最高等级"));
  }

  right.append(miniButton("规则", "", toggleRules));
  dom.topbar.append(left, el("span", "spacer"), right);
}

function renderQueueList() {
  dom.queue.replaceChildren();
  const pendingEvents = state.events?.pending ?? [];

  for (const event of pendingEvents) {
    const card = el("div", "queue-item event-card");
    const body = el("div", "queue-body");
    body.append(
      el("span", "queue-name", event.title),
      el("span", "queue-meta", event.desc),
      el("span", "queue-meta queue-wait-low", `严重度 ${event.severity} · 防御 ${Game.defenseScore(state, sects)}`),
    );
    card.append(body);

    const actions = el("div", "event-actions");
    const payCost = Game.eventPayCost(state, event);
    const pay = miniButton(`破财 ${payCost}`, "gold", () => resolveHarassment(event.uid, "pay"));
    pay.disabled = state.money < payCost;
    pay.title = pay.disabled ? "灵石不足" : "花钱消灾";
    const stand = miniButton("据理力争", "", () => resolveHarassment(event.uid, "stand"));
    const guard = miniButton("让护卫处理", "", () => resolveHarassment(event.uid, "guard"));
    guard.disabled = Game.guardCount(state) <= 0;
    guard.title = guard.disabled ? "没有护卫" : "护卫出手";
    const sectButton = miniButton(
      `请宗门出面（好感 ${Game.RULES.eventSectFavorCost}）`,
      "jade",
      () => resolveHarassment(event.uid, "sect"),
    );
    const sect = state.sect ?? {};
    sectButton.disabled = Number(sect.favor ?? 0) < Game.RULES.eventSectFavorCost || Game.sectSupportLocked(state);
    sectButton.title = sectButton.disabled ? "好感不足或宗门支持已停" : "请宗门出面";
    actions.append(pay, stand, guard, sectButton);
    card.append(actions);
    dom.queue.append(card);
  }

  if (state.peddler && !current) {
    const peddlerCard = el("div", "queue-item peddler");
    peddlerCard.append(artBox(portraitPng("scattered", "thinking"), portraitSvg("scattered", "thinking"), "queue-avatar"));
    const body = el("div", "queue-body");
    body.append(
      el("span", "queue-name", `行商 · ${state.peddler.name}`),
      el("span", "queue-meta", "背包客 · 不是来买东西的"),
    );
    peddlerCard.append(body);
    peddlerCard.append(miniButton("接待", "gold", callPeddler));
    dom.queue.append(peddlerCard);
  }

  if (queue.length === 0) {
    if (pendingEvents.length > 0) {
      dom.queue.append(el("p", "stat muted", "门外的事处理完，才有人敢进来。"));
    } else if (!state.peddler) {
      dom.queue.append(el("p", "stat muted", "门口没人了，结账收店吧。"));
    }
    return;
  }

  queue.forEach((guest, index) => {
    const item = el("div", index === 0 ? "queue-item next" : "queue-item");
    item.append(artBox(portraitPng(guest.identity_key, "happy"), portraitSvg(guest.identity_key, "happy"), "queue-avatar"));

    const body = el("div", "queue-body");
    const name = el("span", "queue-name", guest.name ?? "客人");
    name.style.color = Game.REALM_COLOR[guest.realm_tier] ?? Game.REALM_COLOR.qi;
    const wait = Number(guest.waitLeft ?? 0);
    body.append(
      name,
      el("span", "queue-meta", `${guest.realm ?? ""} · ${guest.identity ?? ""}`),
      el("span", `queue-meta${wait <= 1 ? " queue-wait-low" : ""}`,
        `预算约 ${guest.budget ?? 0} · 要 ${guest.wantCount ?? 1} 件 · 等 ${wait} 时辰`),
    );
    item.append(body);
    dom.queue.append(item);
  });
}

function resolveHarassment(eventUid, choice) {
  const result = Game.resolveEvent(state, eventUid, choice, sects, shopLevels);
  if (!result.ok) {
    hintText = `处理失败：${result.reason}`;
    render();
    return;
  }

  const event = result.event;
  let message = "";
  if (result.outcome === "paid") {
    message = `破财 ${result.detail.moneyPaid} 灵石，${event.title}平息了。`;
  } else if (result.outcome === "sect") {
    message = `宗门出面，花了 ${result.detail.favorCost} 好感，事平了。`;
  } else if (result.outcome === "stood" || result.outcome === "guarded") {
    message = `对方退了（防御 ${result.detail.score} / 难度 ${result.detail.difficulty}）。`;
  } else {
    const parts = [];
    if (result.detail.moneyLoss) parts.push(`损失 ${result.detail.moneyLoss} 灵石`);
    if (result.detail.repLoss) parts.push(`声望 -${result.detail.repLoss}`);
    if (result.detail.employeeLeft) parts.push(`${result.detail.employeeLeft} 被挖走了`);
    message = `没扛住：${parts.join("，") || "吃了暗亏"}。`;
  }

  const left = state.events?.pending?.length ?? 0;
  hintText = left > 0 ? `${message} 门外还剩 ${left} 件。` : message;
  dialogueText = `【${event.title}】${message}`;
  render();
}

function renderStage() {
  const ownedDecor = state.decorations?.owned ?? [];
  const decorStyle = String(state.decorations?.style ?? "classic");
  const decorKey = `${ownedDecor.join(",")}|${decorStyle}`;
  if (lastShopLevel !== state.shopLevel || lastDecorKey !== decorKey) {
    const shopSrc = shopPng(state.shopLevel);
    dom.shopScene.replaceChildren(
      artBox(shopSrc, shopSceneSvg(state.shopLevel, ownedDecor, decorStyle), "stage-shop-art", () => {
        const sign = dom.shopScene.querySelector(".shop-sign");
        if (sign) sign.remove();
      }),
    );
    if (shopSrc) dom.shopScene.append(el("span", "shop-sign", "万宝阁"));
    lastShopLevel = state.shopLevel;
    lastDecorKey = decorKey;
  }
  ensureOwnerNode();
  ensureGuestNode();
  positionShopSign();
}

function renderCounterInfo() {
  if (!current) {
    dom.customerName.textContent = "铺子静悄悄的";
    dom.customerName.style.color = "";
    dom.customerInfo.textContent = "";
    dom.customerNeed.textContent = "";
  } else if (phase === "peddler") {
    dom.customerName.style.color = "";
    dom.customerName.textContent = `行商 · ${current.name}`;
    dom.customerInfo.textContent = "来历不明 · 只卖不买";
    dom.customerNeed.textContent = `「${current.hint_line ?? ""}」`;
  } else {
    dom.customerName.textContent = current.name ?? "客人";
    dom.customerName.style.color = Game.REALM_COLOR[current.realm_tier] ?? Game.REALM_COLOR.qi;
    dom.customerInfo.textContent =
      `${current.realm ?? "练气"} · ${current.identity ?? ""}　预算约 ${current.budget ?? 0} 灵石　要 ${current.wantCount ?? 1} 件　耐心 ${current.patienceLeft ?? 0}`;
    dom.customerNeed.textContent = `「${current.want_line ?? ""}」`;
  }
  dom.dialogue.textContent = dialogueText;
  dom.hint.textContent = hintText ? `· ${hintText}` : "";
}

function renderBasketArea() {
  if (phase === "peddler") {
    renderPeddlerPanel();
    return;
  }

  dom.basket.replaceChildren();
  dom.basket.classList.toggle("empty", basket.length === 0);

  if (basket.length === 0) {
    dom.basket.append(el("span", "basket-title", "柜台篮子：空 —— 点右侧货品加进来"));
    return;
  }

  const limit = current ? Number(current.wantCount ?? 1) : 1;
  dom.basket.append(el("span", "basket-title", `柜台篮子 · ${basket.length} / ${limit} 件`));

  basket.forEach((goodsId, index) => {
    const goods = goodsById.get(goodsId);
    if (!goods) return;
    const row = el("div", "basket-item");
    row.append(el("span", "name", goods.name ?? goodsId));
    row.append(el("span", "price", String(Game.marketPrice(goods, state.day, state.seed))));

    const remove = el("button", "basket-remove", "×");
    remove.type = "button";
    remove.title = "从篮子里拿掉";
    remove.addEventListener("click", () => removeFromBasket(index));
    row.append(remove);
    dom.basket.append(row);
  });

  const total = el("div", "basket-total");
  total.append(el("span", "", "整单报价"), el("span", "", `${offeredPrice} 灵石`));
  dom.basket.append(total);
}

function renderPeddlerPanel() {
  dom.basket.replaceChildren();
  dom.basket.classList.remove("empty");

  if (!state.peddler || state.peddler.items.length === 0) {
    dom.basket.append(el("span", "basket-title", "他袖子里空了。"));
    return;
  }

  dom.basket.append(el("span", "basket-title", `行商的货 · ${state.peddler.name}`));

  state.peddler.items.forEach((item, index) => {
    const goods = goodsById.get(item.goodsId);
    if (!goods) return;

    const row = el("div", "peddler-item");
    row.append(artBox(goodsIconPng(goods.category, goods.rarity), goodsIconSvg(goods.category, goods.rarity), "goods-icon"));

    const main = el("div", "goods-main");
    const name = el("span", "goods-name", goods.name ?? goods.id);
    main.append(name, el("span", "goods-meta", `要价 ${item.price} 灵石`));
    if (appraised.has(index)) {
      main.append(el("span", "goods-meta warn",
        item.authenticity === "fake" ? "鉴真：赝品" : item.authenticity === "stolen" ? "鉴真：看不出问题" : "鉴真：真品"));
    }
    row.append(main);

    const actions = el("div", "row");
    const haggleButton = miniButton("砍价", "", () => peddlerHaggleAt(index));
    haggleButton.disabled = Boolean(item.haggleTried);

    actions.append(
      miniButton("鉴真", "jade", () => peddlerAppraise(index)),
      haggleButton,
      miniButton(`买下 ${item.price}`, "gold", () => peddlerBuyAt(index)),
    );
    row.append(actions);
    dom.basket.append(row);
  });

  if (state.peddler.barter) {
    const barter = el("div", "barter-box");
    barter.append(el("span", "basket-title", "以物易物：拿自己的一件去换"));
    const select = document.createElement("select");
    select.className = "select";
    const stockOptions = goodsList.filter((goods) => Game.stockOf(state, goods.id) > 0);
    if (stockOptions.length === 0) {
      barter.append(el("span", "stat muted", "仓库里没货可换。"));
    } else {
      for (const goods of stockOptions) {
        const option = document.createElement("option");
        option.value = goods.id;
        option.textContent = `${goods.name}（存 ${Game.stockOf(state, goods.id)}）`;
        select.append(option);
      }
      barter.append(select, miniButton("换", "jade", () => doBarter(select.value)));
    }
    dom.basket.append(barter);
  }
}

function renderTabs() {
  dom.tabShelf.classList.toggle("active", tab === "shelf");
  dom.tabRestock.classList.toggle("active", tab === "restock");
  dom.shelfView.classList.toggle("hidden", tab !== "shelf");
  dom.restockView.classList.toggle("hidden", tab !== "restock");

  if (tab === "shelf") renderShelf();
  else renderRestock();
}

function renderShelf() {
  dom.shelf.replaceChildren();
  const shortage = Game.shortageIds(state, goodsList, shopLevels);

  const groups = new Map();
  for (const goods of goodsList) {
    if (!Game.isAvailable(state, goods)) continue;
    if (!groups.has(goods.category)) groups.set(goods.category, []);
    groups.get(goods.category).push(goods);
  }

  for (const [category, list] of groups) {
    const wanted = Boolean(current && current.want_categories && current.want_categories.includes(category));
    const isCollapsed = collapsed.has(category) && !wanted;
    const label = Game.CATEGORY_LABEL[category] ?? category;

    const header = el("button", "shelf-group", `${label} · ${list.length} 种 ${isCollapsed ? "›" : "⌄"}`);
    header.type = "button";
    header.addEventListener("click", () => toggleGroup(category));
    dom.shelf.append(header);

    if (isCollapsed) continue;

    for (const goods of list) {
      const stock = Game.stockOf(state, goods.id);
      const picked = basketCount(goods.id);
      const button = el("button", picked > 0 ? "goods picked" : "goods");
      button.type = "button";
      button.append(artBox(goodsIconPng(goods.category, goods.rarity), goodsIconSvg(goods.category, goods.rarity), "goods-icon"));

      const main = el("div", "goods-main");
      const meta = el("span", "goods-meta", `×${stock}　市价 ${Game.marketPrice(goods, state.day, state.seed)}`);
      if (stock <= 0 && shortage.has(goods.id)) {
        meta.textContent += "　缺货";
        meta.classList.add("warn");
      } else if (picked > 0) {
        meta.textContent += `　已选 ${picked}`;
      }
      main.append(el("span", "goods-name", goods.name ?? goods.id), meta);
      button.append(main);
      button.disabled = stock <= 0;
      button.addEventListener("click", () => addToBasket(goods.id));
      dom.shelf.append(button);
    }
  }

  dom.lockedShelf.replaceChildren();
  const nextTier = state.shopLevel + 1;
  const locked = goodsList.filter(
    (goods) => Game.factionAllows(goods, state.faction?.id ?? "") && Number(goods.unlock_level) === nextTier,
  );
  if (locked.length === 0) {
    dom.lockedShelf.append(el("p", "stat muted", "已无更高阶货品。"));
    return;
  }
  for (const goods of locked) {
    const card = el("div", "goods locked");
    card.append(artBox(goodsIconPng(goods.category, goods.rarity), goodsIconSvg(goods.category, goods.rarity), "goods-icon locked-icon"));
    const main = el("div", "goods-main");
    main.append(
      el("span", "goods-name", goods.name ?? goods.id),
      el("span", "goods-meta", `Lv.${goods.unlock_level} 解锁 · 约 ${goods.base_price} 灵石`),
    );
    card.append(main);
    card.title = goods.desc ?? "";
    dom.lockedShelf.append(card);
  }
}

function renderRestock() {
  dom.restockBody.replaceChildren();
  const cap = Game.capFor(state, shopLevels);
  const lastSales = state.lastSales ?? {};

  for (const goods of goodsList) {
    if (!Game.isAvailable(state, goods)) continue;

    const stock = Game.stockOf(state, goods.id);
    const row = el("div", "restock-row");
    row.append(artBox(goodsIconPng(goods.category, goods.rarity), goodsIconSvg(goods.category, goods.rarity), "goods-icon"));

    const main = el("div", "goods-main");
    const sold = Number(lastSales[goods.category] ?? 0);
    main.append(
      el("span", "goods-name", goods.name ?? goods.id),
      el("span", "goods-meta", `成本 ${goods.cost} · ${stock}/${cap}${sold > 0 ? ` · 昨售 ${sold}` : ""}`),
    );
    row.append(main);

    const stepper = el("div", "stepper");
    const planCount = restockPlan[goods.id] ?? 0;
    stepper.append(
      miniButton("−", "", () => changePlan(goods.id, -1)),
      el("span", "stepper-value", String(planCount)),
      miniButton("+", "", () => changePlan(goods.id, 1)),
    );
    row.append(stepper);
    dom.restockBody.append(row);
  }

  const planCost = Object.entries(restockPlan).reduce(
    (sum, [goodsId, count]) => sum + count * Number(goodsById.get(goodsId)?.cost ?? 0),
    0,
  );

  dom.restockFoot.replaceChildren();
  dom.restockFoot.append(el("span", "stat", `计划 ${planCost} / 现有 ${state.money}`));

  const demandButton = miniButton("按昨日需求", "", fillPlanByDemand);
  const allButton = miniButton("全补满", "", fillPlan);
  const clearButton = miniButton("清空", "", () => { restockPlan = {}; render(); });
  const confirmButton = mkButton("确认进货", "gold", confirmRestock);
  confirmButton.disabled = planCost <= 0 || planCost > state.money;
  dom.restockFoot.append(demandButton, allButton, clearButton, confirmButton);
}

function renderActions() {
  dom.bottombar.replaceChildren();

  if (phase === "peddler") {
    dom.bottombar.append(
      mkButton("送客", "", leaveCustomer),
      el("span", "spacer"),
      el("span", "save-status", saveStatusText()),
      mkButton("店铺", "", toggleShopPanel),
      mkButton("存档", "", openSavePanel),
      mkButton("读档", "", openLoadPanel),
    );
    return;
  }

  const hasCustomer = Boolean(current);
  const hasBasket = basket.length > 0;

  const next = mkButton("下一位客人", "jade", nextCustomer);
  next.disabled = hasCustomer || queue.length === 0 || Number(state.timeLeft ?? 0) <= 0;

  const minus = mkButton("-5%", "", () => stepPrice(-0.05));
  minus.disabled = !hasBasket;
  const plus = mkButton("+5%", "", () => stepPrice(0.05));
  plus.disabled = !hasBasket;
  const market = mkButton("按市价", "", setMarketPrice);
  market.disabled = !hasBasket;

  const price = el("span", "price", hasBasket ? `${offeredPrice} 灵石` : "—");

  const quoteButton = mkButton("报价整单", "gold", quote);
  quoteButton.disabled = !hasBasket;

  const acceptButton = mkButton("接受还价", "jade", acceptCounter);
  acceptButton.disabled = phase !== "counter";

  const clearButton = mkButton("清空篮子", "", clearBasket);
  clearButton.disabled = !hasBasket;

  const leaveButton = mkButton("送客", "", leaveCustomer);
  leaveButton.disabled = !hasCustomer;

  const closeButton = mkButton("结账收店", "red", closeShop);
  closeButton.disabled = hasCustomer;

  dom.bottombar.append(
    next,
    minus,
    price,
    plus,
    market,
    quoteButton,
    acceptButton,
    clearButton,
    leaveButton,
    el("span", "spacer"),
    el("span", "save-status", saveStatusText()),
    closeButton,
    mkButton("店铺", "", toggleShopPanel),
    mkButton("存档", "", openSavePanel),
    mkButton("读档", "", openLoadPanel),
    mkButton("重开", "", resetGame),
  );
}

function renderRules() {
  dom.rules.replaceChildren();
  dom.rules.append(el("h3", "", "进货与交易规则"));

  const list = el("ol");
  [
    "一天 4 个时辰；每次「下一位客人」或接待行商消耗 1 个时辰。",
    "等待中的客人每过 1 个时辰耐心 -1，归零会离开去别家（不扣声望）。",
    "修为满后需在顶栏消耗灵石「突破」；筑基中期之后每次突破费用递增。",
    "Lv.2 起可在「店铺 → 雇员」雇伙计：每天 +1 个时辰，收店时还能代接低阶客。",
    "雇员日薪在日结扣除；连续 3 天付不起工资，雇员会离职。",
    "Lv.2 起可在「店铺 → 炼丹房/炼器房」建造；开工扣材料与工资，日结出炉，失败损失材料。",
    "炼丹师/炼器师驻店可提高成功率，并有机会多产一件。",
    "每 30 天按本月营收缴宗门税；修为到筑基后期豁免，金丹初期起每次缴税刷新一件七折供货。",
    "欠税会掉好感与声望；连续两月欠税停止宗门支持，补缴后恢复。",
    "Lv.2 起可改投一次宗门，花费 500 灵石。",
    "每天开门可能遇到 0~2 件骚扰事件；没处理完不能收店。",
    "可破财消灾、据理力争、让护卫处理或请宗门出面；修为、护卫与宗门保护都会提高防御。",
    "Lv.4 解锁拍卖；每月一次，出价成交含 10% 买家佣金。",
    "宗门委托每月刷新，按期交付得灵石与好感，逾期扣好感/声望。",
    "寄卖最多 3 件，7 天未售退回，成交抽佣 15%。",
    "店铺管理 → 地图可迁店：云海渡需 Lv.3/筑基，赤砂城需 Lv.4/金丹。",
    "迁店扣灵石并歇业一天；不同地区影响日租、税、风险、客流与预算。",
    "每天开门自动补货：按昨日各品类销量 + 2 进货，每种货至少 1 件（可在「进货」页关闭）。",
    "灵石不够时按比例少进，优先保证便宜货。",
    "也可以自己决定进什么：右栏「进货」页逐件加减，「按昨日需求」与「全补满」是两种快捷填法。",
    "库存上限随店铺等级提高：3 / 5 / 8 / 12 / 16。",
    "一次可以卖多件：点货品加进篮子，最后报整单价。",
    "行商不定期上门，带的是来路不明的货——鉴真能辨赝品，辨不出赃物。",
    "新游戏先选道途（玄清/血河/幽都）：决定店主形象与 3 件专属货；当前版本不可改投。",
  ].forEach((text) => list.append(el("li", "", text)));
  dom.rules.append(list);
  dom.rules.append(mkButton("知道了", "", toggleRules));
}

// 标签页切换：此前只写了 switchTab 却没绑定，导致点「进货」无反应
dom.tabShelf.addEventListener("click", () => switchTab("shelf"));
dom.tabRestock.addEventListener("click", () => switchTab("restock"));
window.addEventListener("resize", () => {
  if (state) positionShopSign();
});
window.addEventListener("beforeunload", () => {
  if (canSaveNow()) saveAuto();
});

boot();