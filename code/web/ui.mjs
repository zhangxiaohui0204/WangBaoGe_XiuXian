/**
 * 万宝阁 Web 验证版 · 表现层
 *
 * 规则来自 game.mjs，立绘来自 art.mjs。本文件只做 DOM 与交互编排。
 *
 * 立绘节点只创建一次（按身份 key 缓存），之后仅切 dataset.mood 与 CSS 类，
 * 这样呼吸/眨眼/点头动画才不会被重建打断。
 * 立绘标记由 art.mjs 生成（可信常量），因此使用 innerHTML 注入；
 * 玩家可见文本一律走 textContent。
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
};

let goodsList = [];
let goodsById = new Map();
let customers = [];
let shopLevels = [];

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

let guestNode = null;
let guestKey = "";
let ownerNode = null;
let lastShopLevel = -1;
let lastDialogue = "";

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
    goodsList = Object.values(await goodsResponse.json());
    customers = await customersResponse.json();
    shopLevels = await levelsResponse.json();
    goodsById = new Map(goodsList.map((goods) => [goods.id, goods]));
    renderRules();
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
  hintText = "M2 验证版：多件交易、进货规则、Q 版立绘与动效。";
  render();
}

// ────────────────────────── 交互 ──────────────────────────

function nextCustomer() {
  if (current || queue.length === 0) return;
  current = queue.shift();
  phase = "serving";
  guestMood = "happy";
  basket = [];
  offeredPrice = 0;
  counterPrice = 0;
  dialogueText = `${current.greet_line ?? ""}\n${current.hint_line ?? ""}`;
  hintText = `这一单他最多要 ${current.wantCount ?? 1} 件，可以多选。`;
  render();
}

function addToBasket(goodsId) {
  if (!current) {
    hintText = "先招呼客人，再挑货。";
    render();
    return;
  }
  const goods = goodsById.get(goodsId);
  if (!goods) return;

  if (!Game.isUnlocked(goods, state.shopLevel)) {
    hintText = `「${goods.name}」要 Lv.${goods.unlock_level} 才进得到货。`;
    render();
    return;
  }
  if (!Game.wants(current, goods)) {
    hintText = `${current.name} 不要${goods.category === "pill" ? "丹药以外的" : ""}这个品类。`;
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
  hintText = `升级 ${result.level.cost} 灵石，补货 ${result.spent} 灵石；新货空着就点「立即进货」。`;
  bumpStage();
  render();
}

function restockNow() {
  const forecast = Game.restockQuote(state, goodsList, shopLevels);
  if (forecast.gapCount === 0) {
    hintText = "货架已经满了。";
    render();
    return;
  }
  if (forecast.cost <= 0) {
    hintText = "灵石不够，一件都进不了。";
    render();
    return;
  }
  const spent = Game.restock(state, goodsList, shopLevels);
  dialogueText = `伙计把货一件件搬上架（支出 ${spent} 灵石）。`;
  hintText = forecast.affordable
    ? `进货花了 ${spent} 灵石，货架已补满。`
    : `进货花了 ${spent} 灵石，灵石不够没补满。`;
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

function toggleRules() {
  dom.rules.classList.toggle("hidden");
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
  hintText = saveSilently()
    ? `已存档：第 ${state.day} 天（浏览器本地存储）。`
    : "存档失败：浏览器本地存储不可用。";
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
  queue = loaded.queue.length > 0
    ? loaded.queue
    : Game.buildQueue(customers, state.day, state.seed, state.shopLevel, shopLevels);
  state.queue = queue;
  resetCounter();
  dialogueText = `读档完成：第 ${state.day} 天，Lv.${state.shopLevel}。`;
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
    `成交 ${report.deals} 件  ·  走掉 ${report.walked} 人`,
    `打坐悟道 +${report.meditate} 修为`,
    `明日备货支出 ${report.restock} 灵石`,
    "",
    `天亮了，第 ${state.day} 天开门，当前 Lv.${state.shopLevel}。`,
  ].join("\n");
}

// ────────────────────────── 立绘 ──────────────────────────

function ensureOwnerNode() {
  if (ownerNode && ownerNode.isConnected) return;
  dom.ownerArt.innerHTML = portraitSvg("owner", "happy");
  ownerNode = dom.ownerArt.querySelector("svg");
}

function ensureGuestNode() {
  if (!current) {
    if (guestNode) {
      guestNode.remove();
      guestNode = null;
      guestKey = "";
    }
    return;
  }
  if (guestKey !== current.identity_key || !guestNode || !guestNode.isConnected) {
    dom.guestArt.innerHTML = portraitSvg(current.identity_key, guestMood);
    guestNode = dom.guestArt.querySelector("svg");
    guestKey = current.identity_key;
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

function svgBox(markup, extraClass) {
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
  renderBasket();
  renderShelf();
  renderLocked();
  renderActions();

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

  const left = el("div", "row");
  left.append(
    el("span", "brand", "万宝阁"),
    el("span", "level-badge", `Lv.${info.level} ${info.name}`),
    el("span", "stat", `第 ${state.day} 天 · ${shopStateText()}`),
    el("span", "stat jade", `灵潮 ${tideText()}`),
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

  const rulesButton = mkButton("规则", "", toggleRules);
  rulesButton.classList.add("upgrade");
  right.append(rulesButton);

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
    item.append(svgBox(portraitSvg(guest.identity_key, "happy"), "queue-avatar"));

    const body = el("div", "queue-body");
    body.append(
      el("span", "queue-name", guest.name ?? "客人"),
      el("span", "queue-meta", `${guest.realm ?? ""} · ${guest.identity ?? ""}`),
      el("span", "queue-meta", `预算约 ${guest.budget ?? 0} · 要 ${guest.wantCount ?? 1} 件`),
    );
    item.append(body);
    dom.queue.append(item);
  });
}

function renderStage() {
  if (lastShopLevel !== state.shopLevel) {
    dom.shopScene.replaceChildren(svgBox(shopSvg(state.shopLevel), "stage-shop-art"));
    lastShopLevel = state.shopLevel;
  }
  ensureOwnerNode();
  ensureGuestNode();
}

function renderCounterInfo() {
  if (!current) {
    dom.customerName.textContent = "铺子静悄悄的";
    dom.customerInfo.textContent = "";
    dom.customerNeed.textContent = "";
  } else {
    dom.customerName.textContent = current.name ?? "客人";
    dom.customerInfo.textContent =
      `${current.realm ?? "练气"} · ${current.identity ?? ""}　预算约 ${current.budget ?? 0} 灵石　要 ${current.wantCount ?? 1} 件　耐心 ${current.patienceLeft ?? 0}`;
    dom.customerNeed.textContent = `「${current.want_line ?? ""}」`;
  }
  dom.dialogue.textContent = dialogueText;
  dom.hint.textContent = hintText ? `· ${hintText}` : "";
}

function renderBasket() {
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

function renderShelf() {
  dom.shelf.replaceChildren();
  const shortage = Game.shortageIds(state, goodsList, shopLevels);

  for (const goods of goodsList) {
    if (!Game.isUnlocked(goods, state.shopLevel)) continue;

    const stock = Game.stockOf(state, goods.id);
    const picked = basketCount(goods.id);
    const button = el("button", picked > 0 ? "goods picked" : "goods");
    button.type = "button";
    button.append(svgBox(goodsIconSvg(goods.category, goods.rarity), "goods-icon"));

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

function renderLocked() {
  dom.lockedShelf.replaceChildren();
  const nextTier = state.shopLevel + 1;
  const locked = goodsList.filter((goods) => Number(goods.unlock_level) === nextTier);

  if (locked.length === 0) {
    dom.lockedShelf.append(el("p", "stat muted", "已无更高阶货品。"));
    return;
  }

  for (const goods of locked) {
    const card = el("div", "goods locked");
    card.append(svgBox(goodsIconSvg(goods.category, goods.rarity), "goods-icon locked-icon"));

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
  const hasBasket = basket.length > 0;

  const next = mkButton("下一位客人", "jade", nextCustomer);
  next.disabled = hasCustomer || queue.length === 0;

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

  const forecast = Game.restockQuote(state, goodsList, shopLevels);
  const restockButton = mkButton(
    forecast.gapCount > 0 ? `立即进货（${forecast.cost}）` : "货架已满",
    "",
    restockNow,
  );
  restockButton.disabled = forecast.gapCount === 0 || forecast.cost <= 0;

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
    clearButton,
    leaveButton,
    el("span", "spacer"),
    restockButton,
    closeButton,
    saveButton,
    loadButton,
    resetButton,
  );
}

function renderRules() {
  dom.rules.replaceChildren();
  dom.rules.append(el("h3", "", "进货与交易规则"));

  const list = el("ol");
  [
    "每天开门自动补货，补到当前等级的库存上限。",
    "按成本价扣灵石；灵石不够时按比例少进，每种货都能补一点。",
    "库存上限随店铺等级提高：3 / 5 / 8 / 12 / 16。",
    "新解锁的货品不会自己来，点「立即进货」即可上架。",
    "一次可以卖多件：点货品加进篮子，最后报整单价。",
  ].forEach((text) => list.append(el("li", "", text)));
  dom.rules.append(list);
  dom.rules.append(mkButton("知道了", "", toggleRules));
}

boot();