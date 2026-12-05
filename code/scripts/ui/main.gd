extends Control
## M0 灰盒：单日营业闭环
## 招呼客人 → 挑货上柜 → 报价 / 还价 → 成交 → 日结 → 存档
##
## 本文件只负责表现与交互编排；数值判定在 systems/，状态在 GameState 单例。
## M0 阶段不接美术，全部用色块 + 默认字体占位（GDD §14.4 决策约束 1）。

var C_BG := Color("#1E1A17")
var C_PANEL := Color("#2B2521")
var C_PANEL_2 := Color("#342C27")
var C_LINE := Color("#5A4B3F")
var C_TEXT := Color("#EFE7DA")
var C_MUTED := Color("#9C8F82")
var C_GOLD := Color("#E8B33D")
var C_RED := Color("#C8402F")
var C_JADE := Color("#4FB3A8")

var MOOD_TEXT := {
    "happy": "（眉开眼笑）",
    "thinking": "（眯着眼盘算）",
    "angry": "（脸色发沉）",
    "confused": "（一脸茫然）",
}

# —— 运行时数据 ——
var goods_order: Array = []
var queue: Array = []
var current: Dictionary = {}
var offered_id := ""
var offered_price := 0
var counter_price := 0
var phase := "idle" # idle / serving / counter

# —— 节点引用 ——
var lbl_day: Label
var lbl_tide: Label
var lbl_money: Label
var lbl_cultivation: Label
var lbl_reputation: Label
var queue_box: VBoxContainer
var customer_name: Label
var customer_info: Label
var customer_need: Label
var dialogue: Label
var lbl_hint: Label
var goods_box: VBoxContainer
var goods_buttons: Dictionary = {}
var lbl_price: Label
var btn_next: Button
var btn_minus: Button
var btn_plus: Button
var btn_market: Button
var btn_quote: Button
var btn_accept: Button
var btn_leave: Button
var btn_close: Button
var btn_save: Button
var btn_load: Button


func _ready() -> void:
    _install_font()
    _build_ui()
    goods_order = []
    for goods_id in Data.goods_ids():
        var item: Dictionary = Data.get_goods(goods_id)
        if int(item.get("unlock_level", 1)) <= 1:
            goods_order.append(goods_id)
    if goods_order.is_empty():
        push_error("一级货品为空，检查 code/data/goods.json")
    _start_new_game(false)


# ────────────────────────── 字体与样式 ──────────────────────────

func _install_font() -> void:
    # Godot 默认字体不含中日韩字形，这里挂系统字体作为全局兜底
    var font := SystemFont.new()
    font.font_names = PackedStringArray([
        "Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif",
    ])
    ThemeDB.fallback_font = font
    ThemeDB.fallback_font_size = 16


func _panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(radius)
    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    return style


func _make_panel(bg: Color, border: Color) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", _panel_style(bg, border))
    return panel


func _label(text: String, size: int, color: Color) -> Label:
    var lbl := Label.new()
    lbl.text = text
    lbl.add_theme_font_size_override("font_size", size)
    lbl.add_theme_color_override("font_color", color)
    return lbl


func _button(text: String, color: Color) -> Button:
    var btn := Button.new()
    btn.text = text
    btn.custom_minimum_size = Vector2(0, 40)
    btn.add_theme_font_size_override("font_size", 16)
    btn.add_theme_stylebox_override("normal", _panel_style(color, color.darkened(0.35), 6))
    btn.add_theme_stylebox_override("hover", _panel_style(color.lightened(0.12), color.darkened(0.2), 6))
    btn.add_theme_stylebox_override("pressed", _panel_style(color.darkened(0.15), color.darkened(0.4), 6))
    btn.add_theme_stylebox_override("disabled", _panel_style(color.darkened(0.45), color.darkened(0.6), 6))
    btn.add_theme_color_override("font_color", C_TEXT)
    btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.58, 0.55))
    return btn


func _separator() -> Control:
    var line := HSeparator.new()
    var style := StyleBoxLine.new()
    style.color = C_LINE
    style.thickness = 1
    line.add_theme_stylebox_override("separator", style)
    return line


# ────────────────────────── 界面搭建 ──────────────────────────

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = C_BG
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

    root.add_child(_build_top_bar())

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 10)
    root.add_child(body)
    body.add_child(_build_queue_panel())
    body.add_child(_build_counter_panel())
    body.add_child(_build_shelf_panel())

    root.add_child(_build_bottom_bar())


func _build_top_bar() -> Control:
    var panel := _make_panel(C_PANEL, C_LINE)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 18)
    panel.add_child(row)

    lbl_day = _label("第 1 天 · 待开场", 18, C_TEXT)
    lbl_tide = _label("灵气潮汐：平稳", 15, C_JADE)
    lbl_money = _label("灵石 500", 18, C_GOLD)
    lbl_cultivation = _label("修为 0 / 100 · 练气一层", 15, C_TEXT)
    lbl_reputation = _label("声望 10", 15, C_TEXT)

    row.add_child(lbl_day)
    row.add_child(lbl_tide)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(spacer)
    row.add_child(lbl_money)
    row.add_child(lbl_cultivation)
    row.add_child(lbl_reputation)
    return panel


func _build_queue_panel() -> Control:
    var panel := _make_panel(C_PANEL, C_LINE)
    panel.custom_minimum_size = Vector2(250, 0)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_stretch_ratio = 0.9

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)
    col.add_child(_label("今日客流", 17, C_GOLD))
    col.add_child(_separator())

    queue_box = VBoxContainer.new()
    queue_box.add_theme_constant_override("separation", 6)
    queue_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(queue_box)
    return panel


func _build_counter_panel() -> Control:
    var panel := _make_panel(C_PANEL_2, C_GOLD)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_stretch_ratio = 2.0

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    panel.add_child(col)

    customer_name = _label("铺子静悄悄的", 26, C_TEXT)
    customer_info = _label("", 14, C_MUTED)

    customer_need = _label("", 19, C_GOLD)
    customer_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    dialogue = _label("点下方「下一位客人」开张。", 16, C_TEXT)
    dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
    dialogue.vertical_alignment = VERTICAL_ALIGNMENT_TOP

    lbl_hint = _label("", 14, C_JADE)
    lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    col.add_child(customer_name)
    col.add_child(customer_info)
    col.add_child(_separator())
    col.add_child(customer_need)
    col.add_child(dialogue)
    col.add_child(_separator())
    col.add_child(lbl_hint)
    return panel


func _build_shelf_panel() -> Control:
    var panel := _make_panel(C_PANEL, C_LINE)
    panel.custom_minimum_size = Vector2(320, 0)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_stretch_ratio = 1.3

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)
    col.add_child(_label("货架 · 点一件货上柜", 16, C_GOLD))
    col.add_child(_separator())

    goods_box = VBoxContainer.new()
    goods_box.add_theme_constant_override("separation", 6)
    goods_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(goods_box)
    return panel


func _build_bottom_bar() -> Control:
    var panel := _make_panel(C_PANEL, C_LINE)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    panel.add_child(row)

    btn_next = _button("下一位客人", C_JADE)
    btn_next.pressed.connect(_on_next_customer)
    row.add_child(btn_next)

    btn_minus = _button("-5%", C_PANEL_2)
    btn_minus.pressed.connect(_on_price_step.bind(-0.05))
    row.add_child(btn_minus)

    lbl_price = _label("—", 20, C_GOLD)
    lbl_price.custom_minimum_size = Vector2(120, 0)
    lbl_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    row.add_child(lbl_price)

    btn_plus = _button("+5%", C_PANEL_2)
    btn_plus.pressed.connect(_on_price_step.bind(0.05))
    row.add_child(btn_plus)

    btn_market = _button("按市价", C_PANEL_2)
    btn_market.pressed.connect(_on_market_price)
    row.add_child(btn_market)

    btn_quote = _button("报价", C_GOLD)
    btn_quote.pressed.connect(_on_quote)
    row.add_child(btn_quote)

    btn_accept = _button("接受还价", C_JADE)
    btn_accept.pressed.connect(_on_accept_counter)
    row.add_child(btn_accept)

    btn_leave = _button("送客", C_PANEL_2)
    btn_leave.pressed.connect(_on_customer_leave)
    row.add_child(btn_leave)

    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(spacer)

    btn_close = _button("结账收店", C_RED)
    btn_close.pressed.connect(_on_close_shop)
    row.add_child(btn_close)

    btn_save = _button("存档", C_PANEL_2)
    btn_save.pressed.connect(_on_save)
    row.add_child(btn_save)

    btn_load = _button("读档", C_PANEL_2)
    btn_load.pressed.connect(_on_load)
    row.add_child(btn_load)
    return panel


# ────────────────────────── 流程 ──────────────────────────

func _start_new_game(load_save: bool) -> void:
    if load_save and SaveManager.has_save():
        var data := SaveManager.load_game()
        if GameState.from_dict(data):
            dialogue.text = "读档完成。第 %d 天，接着做生意。" % GameState.day
        else:
            GameState.new_game()
            dialogue.text = "存档读不出来，已开新档。"
    else:
        GameState.new_game()
        dialogue.text = "九洲坊市，落霞街尾。\n万宝阁的门板吱呀一声推开，祖传天机算盘挂在柜台上。\n\n点下方「下一位客人」开张。"

    queue = CustomerAI.build_queue(GameState.day, GameState.rng_seed)
    current = {}
    offered_id = ""
    offered_price = 0
    counter_price = 0
    phase = "idle"
    _rebuild_goods()
    _refresh_all()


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
    dialogue.text = "%s\n%s" % [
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
    offered_price = Economy.market_price(goods_id, GameState.day, GameState.rng_seed)
    counter_price = 0
    phase = "serving"
    var item: Dictionary = Data.get_goods(goods_id)
    dialogue.text = "你把「%s」摆到柜台上。\n%s" % [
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
    offered_price = Economy.market_price(offered_id, GameState.day, GameState.rng_seed)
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
        dialogue.text = "「%s」%s\n「成交！%d 灵石，掌柜爽快。」" % [goods_name, mood_text, price]
        _toast("成交：%s 卖出 %d 灵石" % [goods_name, price])
        return

    if outcome == "counter":
        counter_price = int(result.get("counter", offered_price))
        phase = "counter"
        dialogue.text = "「%s」%s\n「%d 灵石？太贵。%d 灵石我立刻付。」" % [
            goods_name, mood_text, offered_price, counter_price,
        ]
        _refresh_buttons()
        return

    if outcome == "not_needed":
        dialogue.text = "「%s？我要的不是这个。」%s" % [goods_name, mood_text]
    else:
        dialogue.text = "「%d 灵石？你抢钱啊。」%s" % [offered_price, mood_text]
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
        dialogue.text = "%s 摇摇头走了。\n（耐心耗尽，声望 -1）" % who
        current = {}
        offered_id = ""
        offered_price = 0
        counter_price = 0
        phase = "idle"
    else:
        dialogue.text += "\n（对方耐心还剩 %d）" % patience
    _refresh_all()


func _on_accept_counter() -> void:
    if phase != "counter" or current.is_empty():
        return
    var price := counter_price
    _execute_deal(price)
    dialogue.text = "你点了头。\n「%d 灵石，成交。」客人收了货，满意地出门。" % price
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
    dialogue.text = "%s 空着手走了。\n（声望 -1）" % who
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
    queue = CustomerAI.build_queue(GameState.day, GameState.rng_seed)
    dialogue.text = _report_text(report)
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


# ────────────────────────── 刷新 ──────────────────────────

func _rebuild_goods() -> void:
    for child in goods_box.get_children():
        child.queue_free()
    goods_buttons.clear()
    for goods_id in goods_order:
        var btn := _button("", C_PANEL_2)
        btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
        btn.custom_minimum_size = Vector2(0, 46)
        btn.pressed.connect(_on_goods_pressed.bind(goods_id))
        goods_box.add_child(btn)
        goods_buttons[goods_id] = btn


func _refresh_all() -> void:
    lbl_day.text = "第 %d 天 · %s" % [GameState.day, _shop_state_text()]
    lbl_tide.text = "灵气潮汐：%s" % _tide_text(GameState.day)
    lbl_money.text = "灵石 %d" % GameState.money
    lbl_cultivation.text = "修为 %d / %d · %s" % [
        GameState.cultivation, GameState.next_realm_need(), GameState.realm_name(),
    ]
    lbl_reputation.text = "声望 %d" % GameState.reputation
    _refresh_goods()
    _refresh_queue()
    _refresh_customer()
    _refresh_buttons()


func _refresh_goods() -> void:
    for goods_id in goods_order:
        if not goods_buttons.has(goods_id):
            continue
        var btn: Button = goods_buttons[goods_id]
        var item: Dictionary = Data.get_goods(goods_id)
        var stock := GameState.stock_of(goods_id)
        var marker := "▶ " if goods_id == offered_id else "   "
        var market := Economy.market_price(goods_id, GameState.day, GameState.rng_seed)
        btn.text = "%s%s  ×%d   市价 %d" % [
            marker, String(item.get("name", goods_id)), stock, market,
        ]
        btn.disabled = stock <= 0


func _refresh_queue() -> void:
    for child in queue_box.get_children():
        child.queue_free()
    if queue.is_empty():
        queue_box.add_child(_label("门口没人了。", 14, C_MUTED))
        return
    for i in queue.size():
        var guest = queue[i]
        if not (guest is Dictionary):
            continue
        var line := "%d. %s · %s  预算约 %d" % [
            i + 1,
            String(guest.get("name", "客人")),
            String(guest.get("identity", "")),
            int(guest.get("budget", 0)),
        ]
        var color := C_TEXT if i == 0 else C_MUTED
        var lbl := _label(line, 14, color)
        lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        queue_box.add_child(lbl)


func _refresh_customer() -> void:
    if current.is_empty():
        customer_name.text = "铺子静悄悄的"
        customer_info.text = ""
        customer_need.text = ""
        return
    customer_name.text = String(current.get("name", "客人"))
    customer_info.text = "身份：%s  ·  预算约 %d 灵石  ·  耐心 %d" % [
        String(current.get("identity", "")),
        int(current.get("budget", 0)),
        int(current.get("patience_left", 0)),
    ]
    customer_need.text = "「%s」" % String(current.get("want_line", ""))


func _refresh_buttons() -> void:
    var has_customer := not current.is_empty()
    var has_offer := offered_id != ""

    btn_next.disabled = has_customer or queue.is_empty()
    btn_leave.disabled = not has_customer
    btn_minus.disabled = not has_offer
    btn_plus.disabled = not has_offer
    btn_market.disabled = not has_offer
    btn_quote.disabled = not has_offer
    btn_accept.disabled = phase != "counter"
    btn_close.disabled = has_customer or not queue.is_empty()
    btn_load.disabled = not SaveManager.has_save()

    if has_offer:
        lbl_price.text = "%d 灵石" % offered_price
    else:
        lbl_price.text = "—"


func _shop_state_text() -> String:
    if phase == "counter":
        return "议价中"
    if not current.is_empty():
        return "待客中"
    if queue.is_empty():
        return "今日已毕"
    return "待开场"


func _tide_text(day: int) -> String:
    var tide := Economy.tide_factor(day, GameState.rng_seed)
    if tide >= 1.06:
        return "灵潮高涨（客人舍得花）"
    if tide <= 0.94:
        return "灵潮退落（客人捂口袋）"
    return "平稳"


func _report_text(report: Dictionary) -> String:
    return "【第 %d 天 日结】\n营业额 %d  ·  成本 %d  ·  净利 %d\n成交 %d 单  ·  走掉 %d 人\n打坐悟道 +%d 修为\n\n天亮了，第 %d 天开门。" % [
        int(report.get("day", 0)),
        int(report.get("revenue", 0)),
        int(report.get("cost", 0)),
        int(report.get("profit", 0)),
        int(report.get("deals", 0)),
        int(report.get("walked", 0)),
        int(report.get("meditate", 0)),
        GameState.day,
    ]


func _toast(text: String) -> void:
    if lbl_hint == null:
        return
    lbl_hint.text = "· " + text