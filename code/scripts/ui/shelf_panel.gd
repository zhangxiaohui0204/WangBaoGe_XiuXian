class_name ShelfPanel
extends PanelContainer
## 右栏货架：按解锁等级列出货品，点击把一件放上柜台。

signal goods_pressed(goods_id: String)

var _list: VBoxContainer
var _buttons: Dictionary = {}
var _order: Array = []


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


func refresh(offered_id: String) -> void:
    for goods_id in _order:
        var key := String(goods_id)
        if not _buttons.has(key):
            continue
        var btn: Button = _buttons[key]
        var item: Dictionary = Data.get_goods(key)
        var stock := GameState.stock_of(key)
        var marker := "▶ " if key == offered_id else "   "
        var market := Economy.market_price(key, GameState.day, GameState.seed_value)
        btn.text = "%s%s  ×%d   市价 %d" % [
            marker, String(item.get("name", key)), stock, market,
        ]
        btn.disabled = stock <= 0


func _on_goods_button(goods_id: String) -> void:
    goods_pressed.emit(goods_id)