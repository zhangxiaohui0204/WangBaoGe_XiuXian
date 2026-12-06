class_name CounterPanel
extends PanelContainer
## 中栏柜台：当前客人、需求、对话、柜台篮子与提示。

signal remove_basket(index: int)
signal peddler_buy(index: int)
signal peddler_haggle(index: int)
signal peddler_appraise(index: int)
signal barter_requested(goods_id: String)

var customer_name: Label
var customer_info: Label
var customer_need: Label
var dialogue: Label
var hint: Label
var basket_title: Label
var _basket_list: VBoxContainer
var basket_total: Label
var peddler_title: Label
var _peddler_list: VBoxContainer
var _barter_row: HBoxContainer
var _barter_select: OptionButton
var _barter_ids: Array = []


func _init() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_stretch_ratio = 2.0
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL_2, UITheme.C_GOLD))

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    add_child(col)

    customer_name = UITheme.label("铺子静悄悄的", 26, UITheme.C_TEXT)
    customer_info = UITheme.label("", 14, UITheme.C_MUTED)
    customer_need = UITheme.label("", 19, UITheme.C_GOLD)
    customer_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    dialogue = UITheme.label("点下方「下一位客人」开张。", 16, UITheme.C_TEXT)
    dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
    dialogue.vertical_alignment = VERTICAL_ALIGNMENT_TOP

    peddler_title = UITheme.label("", 15, UITheme.C_GOLD)
    peddler_title.visible = false
    _peddler_list = VBoxContainer.new()
    _peddler_list.add_theme_constant_override("separation", 4)
    _barter_row = HBoxContainer.new()
    _barter_row.add_theme_constant_override("separation", 6)
    _barter_row.visible = false
    _barter_select = OptionButton.new()
    _barter_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _barter_row.add_child(_barter_select)
    var barter_btn := UITheme.button("拿库存换", UITheme.C_PANEL_2)
    barter_btn.custom_minimum_size = Vector2(0, 32)
    barter_btn.pressed.connect(_on_barter_pressed)
    _barter_row.add_child(barter_btn)

    basket_title = UITheme.label("柜台篮子：空 —— 点右侧货品加进来", 14, UITheme.C_JADE)
    _basket_list = VBoxContainer.new()
    _basket_list.add_theme_constant_override("separation", 4)
    basket_total = UITheme.label("", 14, UITheme.C_GOLD)

    hint = UITheme.label("", 14, UITheme.C_JADE)
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    col.add_child(customer_name)
    col.add_child(customer_info)
    col.add_child(UITheme.separator())
    col.add_child(customer_need)
    col.add_child(peddler_title)
    col.add_child(_peddler_list)
    col.add_child(_barter_row)
    col.add_child(basket_title)
    col.add_child(_basket_list)
    col.add_child(basket_total)
    col.add_child(UITheme.separator())
    col.add_child(dialogue)
    col.add_child(UITheme.separator())
    col.add_child(hint)


func refresh_customer(customer: Dictionary) -> void:
    if customer.is_empty():
        customer_name.text = "铺子静悄悄的"
        customer_info.text = ""
        customer_need.text = ""
        return
    customer_name.text = String(customer.get("name", "客人"))
    customer_info.text = "身份：%s  ·  预算约 %d 灵石  ·  耐心 %d  ·  需求 %d 件" % [
        String(customer.get("identity", "")),
        int(customer.get("budget", 0)),
        int(customer.get("patience_left", 0)),
        int(customer.get("want_count", 1)),
    ]
    customer_need.text = "「%s」" % String(customer.get("want_line", ""))


func refresh_basket(items: Array, limit: int) -> void:
    for child in _basket_list.get_children():
        child.queue_free()
    if items.is_empty():
        basket_title.text = "柜台篮子：空 —— 点右侧货品加进来"
        basket_total.text = ""
        return

    basket_title.text = "柜台篮子 · %d / %d 件" % [items.size(), limit]
    for index in items.size():
        var item: Dictionary = items[index]
        var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var name_label := UITheme.label("%s  ×1" % String(goods.get("name", item.get("id", ""))), 14, UITheme.C_TEXT)
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(name_label)
        var remove := UITheme.button("×", UITheme.C_PANEL_2)
        remove.custom_minimum_size = Vector2(36, 28)
        remove.pressed.connect(func(): remove_basket.emit(index))
        row.add_child(remove)
        _basket_list.add_child(row)

    var market_total := Trade.basket_total_at_market(items, GameState.day, GameState.seed_value)
    basket_total.text = "按市价 %d 灵石" % market_total


func show_peddler_guest(peddler: Dictionary) -> void:
    customer_name.text = String(peddler.get("name", "行商"))
    customer_info.text = "行商 · 袖里货 · 可买 / 砍价 / 换货"
    customer_need.text = "「%s」" % String(peddler.get("greet", ""))


func refresh_peddler(peddler: Dictionary, appraised: Dictionary) -> void:
    for child in _peddler_list.get_children():
        child.queue_free()
    if peddler.is_empty():
        peddler_title.visible = false
        _barter_row.visible = false
        return

    peddler_title.visible = true
    peddler_title.text = "行商的货 · %s" % String(peddler.get("name", "行商"))
    _rebuild_barter_options(peddler)

    var items: Array = peddler.get("items", [])
    if items.is_empty():
        peddler_title.text = "行商的袖子空了。"
        _barter_row.visible = false
        return

    for index in items.size():
        var item: Dictionary = items[index]
        var goods: Dictionary = Data.get_goods(String(item.get("goodsId", "")))
        var note := ""
        if appraised.has(index):
            var authenticity := String(item.get("authenticity", "genuine"))
            if authenticity == "fake":
                note = "（赝品）"
            elif authenticity == "stolen":
                note = "（来路可疑）"
            else:
                note = "（真品）"

        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 6)
        var title := UITheme.label("%s — %d 灵石%s" % [
            String(goods.get("name", item.get("goodsId", ""))), int(item.get("price", 0)), note,
        ], 14, UITheme.C_TEXT)
        title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(title)

        if not appraised.has(index):
            var appraise := UITheme.button("验", UITheme.C_PANEL_2)
            appraise.custom_minimum_size = Vector2(34, 28)
            appraise.pressed.connect(func(): peddler_appraise.emit(index))
            row.add_child(appraise)

        if not bool(item.get("haggleTried", false)):
            var haggle := UITheme.button("砍", UITheme.C_PANEL_2)
            haggle.custom_minimum_size = Vector2(34, 28)
            haggle.pressed.connect(func(): peddler_haggle.emit(index))
            row.add_child(haggle)

        var buy := UITheme.button("买", UITheme.C_GOLD)
        buy.custom_minimum_size = Vector2(34, 28)
        buy.pressed.connect(func(): peddler_buy.emit(index))
        row.add_child(buy)
        _peddler_list.add_child(row)


func _rebuild_barter_options(peddler: Dictionary) -> void:
    _barter_ids = []
    _barter_select.clear()
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        var item: Dictionary = Data.get_goods(key)
        if not Economy.is_unlocked(item, GameState.shop_level):
            continue
        if GameState.stock_of(key) <= 0:
            continue
        _barter_select.add_item(String(item.get("name", key)))
        _barter_ids.append(key)
    _barter_row.visible = bool(peddler.get("barter", true)) and not _barter_ids.is_empty()


func _on_barter_pressed() -> void:
    if _barter_ids.is_empty():
        return
    var selected := _barter_select.get_selected()
    if selected < 0 or selected >= _barter_ids.size():
        return
    barter_requested.emit(String(_barter_ids[selected]))


func set_dialogue(text: String) -> void:
    dialogue.text = text


func set_hint(text: String) -> void:
    hint.text = text