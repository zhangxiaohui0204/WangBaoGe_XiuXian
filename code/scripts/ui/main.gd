extends Control
## 主界面编排：组装顶栏 / 客流 / 柜台 / 货架 / 底栏，处理营业流程。
## 只做表现与交互；数值判定在 systems/，状态在 GameState 单例。

var MOOD_TEXT := {
    "happy": "（眉开眼笑）",
    "thinking": "（眯着眼盘算）",
    "angry": "（脸色发沉）",
    "confused": "（一脸茫然）",
}

# —— 运行时流程状态 ——
var goods_order: Array = []
var queue: Array = []
var current: Dictionary = {}
var offered_id := ""
var offered_price := 0
var counter_price := 0
var phase := "idle" # idle / serving / counter
var dialogue_text := ""
var hint_text := ""

# —— 面板组件 ——
var top_bar: TopBar
var queue_panel: QueuePanel
var counter_panel: CounterPanel
var shelf_panel: ShelfPanel
var bottom_bar: BottomBar


func _ready() -> void:
    UITheme.install_font()
    _build_ui()
    _start_new_game(false)


# ────────────────────────── 界面搭建 ──────────────────────────

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = UITheme.C_BG
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(bg)

    var root := VBoxContainer.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.offset_left = 14
    root.offset_top = 14
    root.offset_right = -14
    root.offset_bottom = -14
    root.add_theme_constant_override("separation", 10)
    add_child(root)

    top_bar = TopBar.new()
    top_bar.rules_pressed.connect(_on_rules)
    top_bar.upgrade_pressed.connect(_on_upgrade_shop)
    root.add_child(top_bar)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 10)
    root.add_child(body)

    queue_panel = QueuePanel.new()
    body.add_child(queue_panel)

    counter_panel = CounterPanel.new()
    body.add_child(counter_panel)

    shelf_panel = ShelfPanel.new()
    shelf_panel.goods_pressed.connect(_on_goods_pressed)
    body.add_child(shelf_panel)

    bottom_bar = BottomBar.new()
    bottom_bar.next_pressed.connect(_on_next_customer)
    bottom_bar.price_step.connect(_on_price_step)
    bottom_bar.market_pressed.connect(_on_market_price)
    bottom_bar.quote_pressed.connect(_on_quote)
    bottom_bar.accept_pressed.connect(_on_accept_counter)
    bottom_bar.leave_pressed.connect(_on_customer_leave)
    bottom_bar.close_pressed.connect(_on_close_shop)
    bottom_bar.save_pressed.connect(_on_save)
    bottom_bar.load_pressed.connect(_on_load)
    root.add_child(bottom_bar)


# ────────────────────────── 开局 / 存读档 ──────────────────────────

func _start_new_game(load_save: bool) -> void:
    if load_save and SaveManager.has_save():
        if GameState.from_payload(SaveManager.load_game()):
            dialogue_text = "读档完成。第 %d 天，接着做生意。" % GameState.day
        else:
            GameState.new_game()
            dialogue_text = "存档读不出来，已开新档。"
    else:
        GameState.new_game()
        dialogue_text = "九洲坊市，落霞街尾。\n万宝阁的门板吱呀一声推开，祖传天机算盘挂在柜台上。\n\n点下方「下一位客人」开张。"

    _rebuild_goods_order()

    if load_save and not GameState.queue.is_empty():
        queue = GameState.queue.duplicate(true)
    else:
        queue = CustomerAI.build_queue(
            GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
        )
    current = {}
    offered_id = ""
    offered_price = 0
    counter_price = 0
    phase = "idle"
    hint_text = ""
    _refresh_all()


# ────────────────────────── 营业流程 ──────────────────────────

func _on_next_customer() -> void:
    if queue.is_empty():
        _toast("今天没人再上门了，结账收店吧。")
        return
    var next_one = queue.pop_front()
    if not (next_one is Dictionary):
        return
    current = next_one
    phase = "serving"
    offered_id = ""
    offered_price = 0
    counter_price = 0

    var who := String(current.get("name", "客人"))
    EventBus.customer_entered.emit(who)
    dialogue_text = "%s\n%s" % [
        String(current.get("greet_line", "")),
        String(current.get("hint_line", "")),
    ]
    _toast("挑一件货放上柜台，再开价。")
    _refresh_all()


func _on_goods_pressed(goods_id: String) -> void:
    if current.is_empty():
        _toast("先招呼客人，再挑货。")
        return
    if GameState.stock_of(goods_id) <= 0:
        _toast("这件货没库存了。")
        return
    offered_id = goods_id
    offered_price = Economy.market_price(goods_id, GameState.day, GameState.seed_value)
    counter_price = 0
    phase = "serving"
    var item: Dictionary = Data.get_goods(goods_id)
    dialogue_text = "你把「%s」摆到柜台上。\n%s" % [
        String(item.get("name", goods_id)),
        String(item.get("desc", "")),
    ]
    _refresh_all()


func _on_price_step(ratio: float) -> void:
    if offered_id == "":
        return
    var value := int(round(float(offered_price) * (1.0 + ratio)))
    if value < 1:
        value = 1
    offered_price = value
    counter_price = 0
    phase = "serving"
    _refresh_buttons()


func _on_market_price() -> void:
    if offered_id == "":
        return
    offered_price = Economy.market_price(offered_id, GameState.day, GameState.seed_value)
    counter_price = 0
    phase = "serving"
    _refresh_buttons()


func _on_quote() -> void:
    if current.is_empty() or offered_id == "":
        return

    var result := Trade.evaluate(current, offered_id, offered_price, GameState.reputation)
    var item: Dictionary = Data.get_goods(offered_id)
    var goods_name := String(item.get("name", offered_id))
    var mood_text := String(MOOD_TEXT.get(String(result.get("mood", "")), ""))
    var outcome := String(result.get("result", "reject"))

    if outcome == "accept":
        var price := offered_price
        _execute_deal(price)
        dialogue_text = "「%s」%s\n「成交！%d 灵石，掌柜爽快。」" % [goods_name, mood_text, price]
        _toast("成交：%s 卖出 %d 灵石" % [goods_name, price])
        return

    if outcome == "counter":
        counter_price = int(result.get("counter", offered_price))
        phase = "counter"
        dialogue_text = "「%s」%s\n「%d 灵石？太贵。%d 灵石我立刻付。」" % [
            goods_name, mood_text, offered_price, counter_price,
        ]
        _refresh_buttons()
        return

    if outcome == "not_needed":
        dialogue_text = "「%s？我要的不是这个。」%s" % [goods_name, mood_text]
    else:
        dialogue_text = "「%d 灵石？你抢钱啊。」%s" % [offered_price, mood_text]
    _consume_patience()


func _consume_patience() -> void:
    if current.is_empty():
        return
    var patience := int(current.get("patience_left", 1)) - 1
    current["patience_left"] = patience
    current["annoyed"] = int(current.get("annoyed", 0)) + 1

    if patience <= 0:
        var who := String(current.get("name", "客人"))
        GameState.record_walkaway()
        EventBus.customer_left.emit(who, "angry")
        dialogue_text = "%s 摇摇头走了。\n（耐心耗尽，声望 -1）" % who
        current = {}
        offered_id = ""
        offered_price = 0
        counter_price = 0
        phase = "idle"
    else:
        dialogue_text += "\n（对方耐心还剩 %d）" % patience
    _refresh_all()


func _on_accept_counter() -> void:
    if phase != "counter" or current.is_empty():
        return
    var price := counter_price
    _execute_deal(price)
    dialogue_text = "你点了头。\n「%d 灵石，成交。」客人收了货，满意地出门。" % price
    _toast("成交：%d 灵石（让价）" % price)


func _execute_deal(price: int) -> void:
    var who := String(current.get("name", "客人"))
    GameState.record_deal(offered_id, price)
    EventBus.customer_left.emit(who, "happy")
    current = {}
    offered_id = ""
    offered_price = 0
    counter_price = 0
    phase = "idle"
    _refresh_all()


func _on_customer_leave() -> void:
    if current.is_empty():
        return
    var who := String(current.get("name", "客人"))
    GameState.record_walkaway()
    EventBus.customer_left.emit(who, "neutral")
    dialogue_text = "%s 空着手走了。\n（声望 -1）" % who
    current = {}
    offered_id = ""
    offered_price = 0
    counter_price = 0
    phase = "idle"
    _refresh_all()


func _on_close_shop() -> void:
    if not current.is_empty():
        _toast("还有客人在柜台前，先接待完。")
        return
    if not queue.is_empty():
        _toast("门口还有人等着，别关门太早。")
        return

    var report := GameState.end_day()
    SaveManager.save_game(GameState.to_dict())
    _rebuild_goods_order()
    queue = CustomerAI.build_queue(
        GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
    )
    dialogue_text = _report_text(report)
    _toast("日结完成，已自动存档。")
    _refresh_all()


func _on_save() -> void:
    if SaveManager.save_game(GameState.to_dict()):
        _toast("已存档：第 %d 天。" % GameState.day)
    else:
        _toast("存档失败，看看控制台报错。")
    _refresh_buttons()


func _on_load() -> void:
    if not SaveManager.has_save():
        _toast("还没有存档。")
        return
    _start_new_game(true)
    _toast("读档完成：第 %d 天。" % GameState.day)


func _on_rules() -> void:
    _toast("流程：下一位客人 → 挑货上柜 → 报价 / 接受还价 → 成交；结账收店自动补货并存档。升级需灵石与修为。")


func _on_upgrade_shop() -> void:
    var result := Economy.upgrade_shop(GameState, Data.goods.values(), Data.shop_levels)
    if bool(result.get("ok", false)):
        var level_info: Dictionary = result.get("level", {})
        _rebuild_goods_order()
        dialogue_text = "铺子升到 Lv.%d %s。\n自动补货花了 %d 灵石。" % [
            GameState.shop_level, String(level_info.get("name", "")), int(result.get("spent", 0)),
        ]
        _toast("升级成功：Lv.%d" % GameState.shop_level)
    else:
        _toast("升级失败：" + String(result.get("reason", "")))
    _refresh_all()


func _rebuild_goods_order() -> void:
    goods_order = []
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        var item: Dictionary = Data.get_goods(key)
        if Economy.is_unlocked(item, GameState.shop_level):
            goods_order.append(key)
    shelf_panel.setup(goods_order)


# ────────────────────────── 刷新 ──────────────────────────

func _refresh_all() -> void:
    top_bar.refresh(_shop_state_text())
    queue_panel.refresh(queue)
    counter_panel.refresh_customer(current)
    counter_panel.set_dialogue(dialogue_text)
    counter_panel.set_hint(hint_text)
    shelf_panel.refresh(offered_id)
    _refresh_buttons()


func _refresh_buttons() -> void:
    var has_customer := not current.is_empty()
    var has_offer := offered_id != ""
    var can_close := not has_customer and queue.is_empty()
    bottom_bar.set_state(
        has_customer, has_offer, phase, not queue.is_empty(), can_close, SaveManager.has_save(),
    )
    bottom_bar.set_price(offered_price, has_offer)


func _shop_state_text() -> String:
    if phase == "counter":
        return "议价中"
    if not current.is_empty():
        return "待客中"
    if queue.is_empty():
        return "今日已毕"
    return "待开场"


func _report_text(report: Dictionary) -> String:
    return "【第 %d 天 日结】\n营业额 %d  ·  成本 %d  ·  净利 %d  ·  补货 %d\n成交 %d 单  ·  走掉 %d 人\n打坐悟道 +%d 修为\n\n天亮了，第 %d 天开门，铺子 Lv.%d。" % [
        int(report.get("day", 0)),
        int(report.get("revenue", 0)),
        int(report.get("cost", 0)),
        int(report.get("profit", 0)),
        int(report.get("restock", 0)),
        int(report.get("deals", 0)),
        int(report.get("walked", 0)),
        int(report.get("meditate", 0)),
        GameState.day,
        GameState.shop_level,
    ]


func _toast(text: String) -> void:
    hint_text = "· " + text
    if counter_panel != null:
        counter_panel.set_hint(hint_text)


func _set_dialogue(text: String) -> void:
    dialogue_text = text
    if counter_panel != null:
        counter_panel.set_dialogue(dialogue_text)