/**
 * 万宝阁 Web 验证版 · 表现层
 * 只做 DOM 渲染与交互编排，规则全部来自 game.mjs，立绘全部来自 art.mjs。
 * 文本一律用 textContent 写入，避免 innerHTML 拼接带来的注入风险。
 */

import * as Game from "./game.mjs";
import { shopSvg, portraitSvg, goodsIconSvg } from "./art.mjs";

const MOOD_TEXT = {
  happy: "（眉开眼笑）",
  thinking: "（眯着眼盘算）",
  angry: "（脸色发沉）",
  confused: "（一脸茫然）",
  ashamed: "（摸了摸钱袋，脸有点红）",
};

const SAVE_KEY = "tobegod_shop_save_v1";

const dom = {
  topbar: document.getElementById("topbar"),
  queue: document.getElementById("queue"),
  shopScene: document.getElementById("shop-scene"),
  guestArt: document.getElementById("guest-art"),
  ownerArt: document.getElementById("owner-art"),
  customerName: document.getElementById("customer-name"),
  customerInfo: document.getElementById("customer-info"),
  customerNeed: document.getElementById("customer-need"),
  dialogue: document.getElementById("dialogue"),
  hint: document.getElementById("hint"),
  shelf: document.getElementById("shelf"),
  lockedShelf: document.getElementById("locked-shelf"),
  bottombar: document.getElementById("bottombar"),
};

let goodsList = [];
let goodsById = new Map();
let customers = [];
let shopLevels = [];

let state = null;
let queue = [];
let current = null;
let guestMood = "happy";
let offeredId = "";
let offeredPrice = 0;
let counterPrice = 0;
let phase = "idle";
let dialogueText = "载入中……";
let hintText = "";

// 立绘缓存，避免每次操作都重建同一张 SVG
let lastShopLevel = -1;
let lastGuestKey = "";
let lastGuestMood = "";

// ────────────────────────── 启动 ──────────────────────────

async function boot() {
  try {
    const [goodsResponse, customersResponse, levelsResponse] = await Promise.all([
      fetch("/data/goods.json", { cache: "no-store" }),
      fetch("/data/customers.json", { cache: "no-store" }),
      fetch("/data/shop_levels.json", { cache: "no-store" }),
    ]);
    if (!goodsResponse.ok || !customersResponse.ok || !levelsResponse.ok) {
      throw new Error(`数据表请求失败（${goodsResponse.status} / ${customersResponse.status} / ${levelsResponse.status}）`);
    }
    const goodsJson = await goodsResponse.json();
    customers = await customersResponse.json();
    shopLevels = await levelsResponse.json();
    goodsList = Object.values(goodsJson);
    goodsById = new Map(goodsList.map((goods) => [goods.id, goods]));
    startNewGame();
  } catch (error) {
    dialogueText = `加载失败：${error.message}\n请确认已启动服务： node code/tools/serve.mjs`;
    render();
  }
}

function startNewGame() {
  state = Game.newGame(goodsList, shopLevels);
  queue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);
  state.queue = queue;
  resetCounter();
  guestMood = "happy";
  dialogueText =
    "九洲坊市，落霞街尾。\n万宝阁的门板吱呀一声推开，祖传天机算盘挂在柜台上。\n\n点「下一位客人」开张。";
  hintText = "M1 验证版：等级、货品解锁与立绘都在这里试。";
  render();
}

// ────────────────────────── 交互 ──────────────────────────

function nextCustomer() {
  if (current || queue.length === 0) return;
  current = queue.shift();
  phase = "serving";
  guestMood = "happy";
  offeredId = "";
  offeredPrice = 0;
  counterPrice = 0;
  dialogueText = `${current.greet_line ?? ""}\n${current.hint_line ?? ""}`;
  hintText = "挑一件货放上柜台，再开价。";
  render();
}

function selectGoods(goodsId) {
  if (!current) return;
  const goods = goodsById.get(goodsId);
  if (!goods) return;
  if (!Game.isUnlocked(goods, state.shopLevel)) {
    hintText = `「${goods.name}」要 ${goods.unlock_level} 级铺子才进得到货。`;
    render();
    return;
  }
  if (Game.stockOf(state, goodsId) <= 0) {
    hintText = "这件货没库存了，明天的备货看看能不能补上。";
    render();
    return;
  }
  offeredId = goodsId;
  offeredPrice = Game.marketPrice(goods, state.day, state.seed);
  counterPrice = 0;
  phase = "serving";
  dialogueText = `你把「${goods.name}」摆到柜台上。\n${goods.desc ?? ""}`;
  hintText = "报高了会被还价，报低了亏本。";
  render();
}

function stepPrice(ratio) {
  if (!offeredId) return;
  offeredPrice = Math.max(1, Math.round(offeredPrice * (1 + ratio)));
  counterPrice = 0;
  phase = "serving";
  render();
}

function setMarketPrice() {
  if (!offeredId) return;
  const goods = goodsById.get(offeredId);
  offeredPrice = Game.marketPrice(goods, state.day, state.seed);
  counterPrice = 0;
  phase = "serving";
  render();
}

function quote() {
  if (!current || !offeredId) return;
  const goods = goodsById.get(offeredId);
  const result = Game.evaluate(current, goods, offeredPrice, state.reputation);
  const mood = MOOD_TEXT[result.mood] ?? "";
  guestMood = result.mood;

  if (result.outcome === "accept") {
    const price = offeredPrice;
    settle(price, goods);
    dialogueText = `「${goods.name}」${mood}\n「成交！${price} 灵石，掌柜爽快。」`;
    hintText = `成交：${goods.name} ${price} 灵石`;
    render();
    return;
  }

  if (result.outcome === "counter") {
    counterPrice = result.counter;
    phase = "counter";
    dialogueText = `「${goods.name}」${mood}\n「${offeredPrice} 灵石？太贵。${counterPrice} 灵石我立刻付。」`;
    hintText = `他心里价约 ${Math.round(result.value)} 灵石——注意，这是推算，不是保证。`;
    render();
    return;
  }

  if (result.outcome === "cannot_afford") {
    dialogueText = `「${goods.name}」${mood}\n「这价……我买不起。」`;
    hintText = "他预算不够。换件便宜的，或者请他走。";
    resetCounter();
    render();
    return;
  }

  if (result.outcome === "not_needed") {
    dialogueText = `「${goods.name}？我要的不是这个。」${mood}`;
  } else {
    dialogueText = `「${offeredPrice} 灵石？你抢钱啊。」${mood}`;
  }
  consumePatience();
  render();
}

function acceptCounter() {
  if (phase !== "counter" || !current || !offeredId) return;
  const price = counterPrice;
  const goods = goodsById.get(offeredId);
  settle(price, goods);
  dialogueText = `你点了头。\n「${price} 灵石，成交。」客人收了货，满意地出门。`;
  hintText = `成交（让价）：${goods.name} ${price} 灵石`;
  render();
}

function leaveCustomer() {
  if (!current) return;
  const who = current.name;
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
  hintText = `升级花了 ${result.level.cost} 灵石，备货再花 ${result.spent} 灵石。`;
  render();
}

function closeShop() {
  if (current) {
    hintText = "还有客人在柜台前，先接待完。";
    render();
    return;
  }
  if (queue.length > 0) {
    hintText = "门口还有人等着，别关门太早。";
    render();
    return;
  }
  const report = Game.endDay(state, goodsList, shopLevels);
  queue = Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);
  state.queue = queue;
  dialogueText = reportText(report);
  hintText = "日结完成，已自动存档（浏览器本地）。";
  saveSilently();
  render();
}

function resetGame() {
  if (!window.confirm("重开会清掉当前进度，确定吗？")) return;
  startNewGame();
}

// ────────────────────────── 内部 ──────────────────────────

function settle(price, goods) {
  Game.recordDeal(state, goods, price);
  resetCounter();
}

function resetCounter() {
  current = null;
  offeredId = "";
  offeredPrice = 0;
  counterPrice = 0;
  phase = "idle";
  guestMood = "happy";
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

function saveSilently() {
  try {
    localStorage.setItem(SAVE_KEY, JSON.stringify(Game.serialize(state)));
    return true;
  } catch {
    return false;
  }
}

function saveGame() {
  if (saveSilently()) {
    hintText = `已存档：第 ${state.day} 天（浏览器本地存储）。`;
  } else {
    hintText = "存档失败：浏览器本地存储不可用。";
  }
  render();
}

function loadGame() {
  let payload = null;
  try {
    payload = JSON.parse(localStorage.getItem(SAVE_KEY) ?? "null");
  } catch {
    payload = null;
  }
  const loaded = Game.deserialize(payload, goodsList, shopLevels);
  if (!loaded) {
    hintText = "没有可用存档，或存档格式不兼容。";
    render();
    return;
  }
  state = loaded;
  queue = loaded.queue.length > 0 ? loaded.queue : Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);
  state.queue = queue;
  resetCounter();
  dialogueText = `读档完成：第 ${state.day} 天，Lv.${state.shopLevel}，接着做生意。`;
  hintText = "存档来自浏览器本地存储，与 Godot 存档不互通。";
  render();
}

function shopStateText() {
  if (phase === "counter") return "议价中";
  if (current) return "待客中";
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
  return [
    `【第 ${report.day} 天 日结】`,
    `营业额 ${report.revenue}  ·  成本 ${report.cost}  ·  净利 ${report.profit}`,
    `成交 ${report.deals} 单  ·  走掉 ${report.walked} 人`,
    `打坐悟道 +${report.meditate} 修为`,
    `明日备货支出 ${report.restock} 灵石`,
    "",
    `天亮了，第 ${state.day} 天开门，当前 Lv.${state.shopLevel}。`,
  ].join("\n");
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

function svgNode(markup, extraClass) {
  const holder = el("div", `svg-holder ${extraClass}`.trim());
  holder.innerHTML = markup;
  return holder;
}

function render() {
  if (!state) {
    dom.dialogue.textContent = dialogueText;
    return;
  }
  renderTop();
  renderQueueList();
  renderStage();
  renderCounterInfo();
  renderShelf();
  renderActions();
}

function renderTop() {
  dom.topbar.replaceChildren();

  const info = Game.levelInfo(state, shopLevels);
  const next = Game.nextLevelInfo(state, shopLevels);

  const left = el("div", "row");
  left.append(
    el("span", "brand", "万宝阁"),
    el("span", "level-badge", `Lv.${info.level} ${info.name}`),
    el("span", "stat", `第 ${state.day} 天 · ${shopStateText()}`),
    el("span", "stat jade", `灵气潮汐 ${tideText()}`),
  );

  const right = el("div", "row");
  right.append(
    el("span", "stat gold", `${state.money} 灵石`),
    el("span", "stat", `修为 ${state.cultivation} / ${Game.nextRealmNeed(state)} · ${Game.realmName(state)}`),
    el("span", "stat", `声望 ${state.reputation}`),
  );

  if (next) {
    const ready = state.cultivation >= Number(next.cultivation) && state.money >= Number(next.cost);
    const upgradeButton = mkButton(
      ready ? `升级到 Lv.${next.level}` : `升级需 ${next.cost} 灵石 / 修为 ${next.cultivation}`,
      ready ? "gold" : "",
      upgradeShop,
    );
    upgradeButton.classList.add("upgrade");
    upgradeButton.disabled = !ready;
    right.append(upgradeButton);
  } else {
    right.append(el("span", "stat muted", "已是最高等级"));
  }

  dom.topbar.append(left, el("span", "spacer"), right);
}

function renderQueueList() {
  dom.queue.replaceChildren();

  if (queue.length === 0) {
    dom.queue.append(el("p", "stat muted", "门口没人了，结账收店吧。"));
    return;
  }

  queue.forEach((guest, index) => {
    const item = el("div", index === 0 ? "queue-item next" : "queue-item");
    item.append(svgNode(portraitSvg(guest.identity_key, "happy"), "queue-avatar"));

    const body = el("div", "queue-body");
    body.append(
      el("span", "queue-name", guest.name ?? "客人"),
      el("span", "queue-meta", `${guest.realm ?? ""} · ${guest.identity ?? ""}`),
      el("span", "queue-meta", `预算约 ${guest.budget ?? 0}`),
    );
    item.append(body);
    dom.queue.append(item);
  });
}

function renderStage() {
  if (lastShopLevel !== state.shopLevel) {
    dom.shopScene.replaceChildren(svgNode(shopSvg(state.shopLevel), "stage-shop-art"));
    lastShopLevel = state.shopLevel;
  }

  const guestKey = current ? current.identity_key : "";
  if (lastGuestKey !== guestKey || lastGuestMood !== guestMood) {
    dom.guestArt.replaceChildren();
    if (current) {
      dom.guestArt.append(svgNode(portraitSvg(guestKey, guestMood)));
    }
    lastGuestKey = guestKey;
    lastGuestMood = guestMood;
  }

  if (dom.ownerArt.childElementCount === 0) {
    dom.ownerArt.append(svgNode(portraitSvg("owner", "happy")));
  }
}

function renderCounterInfo() {
  if (!current) {
    dom.customerName.textContent = "铺子静悄悄的";
    dom.customerInfo.textContent = "";
    dom.customerNeed.textContent = "";
  } else {
    dom.customerName.textContent = current.name ?? "客人";
    dom.customerInfo.textContent =
      `${current.realm ?? "练气"} · ${current.identity ?? ""}　预算约 ${current.budget ?? 0} 灵石　耐心 ${current.patienceLeft ?? 0}`;
    dom.customerNeed.textContent = `「${current.want_line ?? ""}」`;
  }
  dom.dialogue.textContent = dialogueText;
  dom.hint.textContent = hintText ? `· ${hintText}` : "";
}

function renderShelf() {
  dom.shelf.replaceChildren();

  for (const goods of goodsList) {
    const unlocked = Game.isUnlocked(goods, state.shopLevel);
    if (!unlocked) continue;

    const stock = Game.stockOf(state, goods.id);
    const button = el("button", goods.id === offeredId ? "goods selected" : "goods");
    button.type = "button";
    button.append(svgNode(goodsIconSvg(goods.category, goods.rarity), "goods-icon"));

    const main = el("div", "goods-main");
    main.append(
      el("span", "goods-name", goods.name ?? goods.id),
      el("span", "goods-meta", `×${stock}　市价 ${Game.marketPrice(goods, state.day, state.seed)}`),
    );
    button.append(main);
    button.disabled = stock <= 0 || !current;
    button.addEventListener("click", () => selectGoods(goods.id));
    dom.shelf.append(button);
  }

  dom.lockedShelf.replaceChildren();
  const nextTier = state.shopLevel + 1;
  const locked = goodsList.filter((goods) => Number(goods.unlock_level) === nextTier);

  if (locked.length === 0) {
    dom.lockedShelf.append(el("p", "stat muted", "已无更高阶货品。"));
    return;
  }

  for (const goods of locked) {
    const card = el("div", "goods locked");
    card.append(svgNode(goodsIconSvg(goods.category, goods.rarity), "goods-icon locked-icon"));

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

function renderActions() {
  dom.bottombar.replaceChildren();

  const hasCustomer = Boolean(current);
  const hasOffer = Boolean(offeredId);

  const next = mkButton("下一位客人", "jade", nextCustomer);
  next.disabled = hasCustomer || queue.length === 0;

  const minus = mkButton("-5%", "", () => stepPrice(-0.05));
  minus.disabled = !hasOffer;

  const plus = mkButton("+5%", "", () => stepPrice(0.05));
  plus.disabled = !hasOffer;

  const market = mkButton("按市价", "", setMarketPrice);
  market.disabled = !hasOffer;

  const price = el("span", "price", hasOffer ? `${offeredPrice} 灵石` : "—");

  const quoteButton = mkButton("报价", "gold", quote);
  quoteButton.disabled = !hasOffer;

  const acceptButton = mkButton("接受还价", "jade", acceptCounter);
  acceptButton.disabled = phase !== "counter";

  const leaveButton = mkButton("送客", "", leaveCustomer);
  leaveButton.disabled = !hasCustomer;

  const closeButton = mkButton("结账收店", "red", closeShop);
  closeButton.disabled = hasCustomer || queue.length > 0;

  const saveButton = mkButton("存档", "", saveGame);
  const loadButton = mkButton("读档", "", loadGame);
  const resetButton = mkButton("重开", "", resetGame);

  dom.bottombar.append(
    next,
    minus,
    price,
    plus,
    market,
    quoteButton,
    acceptButton,
    leaveButton,
    el("span", "spacer"),
    closeButton,
    saveButton,
    loadButton,
    resetButton,
  );
}

boot();