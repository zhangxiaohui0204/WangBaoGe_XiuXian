class_name CounterPanel
extends PanelContainer
## 中栏柜台：当前客人、需求、对话、柜台篮子与提示。

signal remove_basket(index: int)

var customer_name: Label
var customer_info: Label
var customer_need: Label
var dialogue: Label
var hint: Label
var basket_title: Label
var _basket_list: VBoxContainer
var basket_total: Label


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


func set_dialogue(text: String) -> void:
    dialogue.text = text


func set_hint(text: String) -> void:
    hint.text = text