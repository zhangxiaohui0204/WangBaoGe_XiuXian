class_name ShelfPanel
extends PanelContainer
## 右栏货架：按解锁等级列出货品，点击把一件放上柜台。

signal goods_pressed(goods_id: String)

var _list: VBoxContainer
var _buttons: Dictionary = {}
var _order: Array = []
var lbl_status: Label


func _init() -> void:
    custom_minimum_size = Vector2(320, 0)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_stretch_ratio = 1.3
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL, UITheme.C_LINE))

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    add_child(col)
    col.add_child(UITheme.label("货架 · 点一件货上柜", 16, UITheme.C_GOLD))
    col.add_child(UITheme.separator())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(scroll)

    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list.add_theme_constant_override("separation", 6)
    scroll.add_child(_list)

    col.add_child(UITheme.separator())
    lbl_status = UITheme.label("", 13, UITheme.C_MUTED)
    lbl_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(lbl_status)


func setup(order: Array) -> void:
    for child in _list.get_children():
        child.queue_free()
    _buttons.clear()
    _order = order.duplicate()
    for goods_id in _order:
        var btn := UITheme.button("", UITheme.C_PANEL_2)
        btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
        btn.custom_minimum_size = Vector2(0, 46)
        btn.pressed.connect(_on_goods_button.bind(String(goods_id)))
        _list.add_child(btn)
        _buttons[String(goods_id)] = btn


func refresh(basket_ids: Array) -> void:
    for goods_id in _order:
        var key := String(goods_id)
        if not _buttons.has(key):
            continue
        var btn: Button = _buttons[key]
        var item: Dictionary = Data.get_goods(key)
        var stock := GameState.stock_of(key)
        var picked := 0
        for basket_id in basket_ids:
            if String(basket_id) == key:
                picked += 1
        var marker := "▶ " if picked > 0 else "   "
        var picked_text: String = "  篮 %d" % picked if picked > 0 else ""
        var market := Economy.market_price(key, GameState.day, GameState.seed_value)
        btn.text = "%s%s  ×%d   市价 %d%s" % [
            marker, String(item.get("name", key)), stock, market, picked_text,
        ]
        btn.disabled = stock <= 0

    var shortages := Economy.shortage_ids(GameState, Data.goods.values(), Data.shop_levels)
    lbl_status.text = "缺货 %d 件 · 自动补货：昨日销量 + 2" % shortages.size()


func _on_goods_button(goods_id: String) -> void:
    goods_pressed.emit(goods_id)