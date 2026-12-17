class_name ShelfPanel
extends PanelContainer
## 右栏「货架 / 进货」双标签：
## 货架：点货加进篮子；进货：逐件加减，按昨日需求或全补满后确认。

signal goods_pressed(goods_id: String)
signal restock_confirmed(plan: Dictionary)

var _list: VBoxContainer
var _buttons: Dictionary = {}
var _order: Array = []
var lbl_status: Label
var _tab_shelf: Button
var _tab_restock: Button
var _restock_actions: HBoxContainer
var _mode := "shelf"
var _restock_plan: Dictionary = {}
var _basket_ids_cache: Array = []


func _init() -> void:
    custom_minimum_size = Vector2(320, 0)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_stretch_ratio = 1.3
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL, UITheme.C_LINE))

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    add_child(col)

    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 6)
    col.add_child(tabs)
    _tab_shelf = UITheme.button("货架", UITheme.C_PANEL_2)
    _tab_shelf.custom_minimum_size = Vector2(0, 34)
    _tab_shelf.pressed.connect(func(): set_mode("shelf"))
    tabs.add_child(_tab_shelf)
    _tab_restock = UITheme.button("进货", UITheme.C_PANEL_2)
    _tab_restock.custom_minimum_size = Vector2(0, 34)
    _tab_restock.pressed.connect(func(): set_mode("restock"))
    tabs.add_child(_tab_restock)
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

    _restock_actions = HBoxContainer.new()
    _restock_actions.add_theme_constant_override("separation", 6)
    _restock_actions.visible = false
    col.add_child(_restock_actions)
    _add_restock_button("昨日+2", _on_auto_plan)
    _add_restock_button("补满", _on_full_plan)
    _add_restock_button("按委托备货", _on_commission_plan)
    _add_restock_button("确认", _on_confirm_plan)
    _add_restock_button("取消", func(): set_mode("shelf"))


func _add_restock_button(text: String, handler: Callable) -> void:
    var btn := UITheme.button(text, UITheme.C_PANEL_2)
    btn.custom_minimum_size = Vector2(0, 32)
    btn.pressed.connect(handler)
    _restock_actions.add_child(btn)


func setup(order: Array) -> void:
    _order = order.duplicate()
    _restock_plan.clear()
    _rebuild_view()


func set_mode(mode: String) -> void:
    _mode = mode
    _rebuild_view()


func refresh(basket_ids: Array) -> void:
    _basket_ids_cache = basket_ids.duplicate()
    if _mode == "shelf":
        _refresh_shelf()
    else:
        _rebuild_restock()


# ────────────────────────── 货架 ──────────────────────────

func _rebuild_view() -> void:
    for child in _list.get_children():
        child.queue_free()
    _buttons.clear()
    _tab_shelf.add_theme_stylebox_override(
        "normal",
        UITheme.panel_style(UITheme.C_GOLD if _mode == "shelf" else UITheme.C_PANEL_2, UITheme.C_LINE, 6),
    )
    _tab_restock.add_theme_stylebox_override(
        "normal",
        UITheme.panel_style(UITheme.C_GOLD if _mode == "restock" else UITheme.C_PANEL_2, UITheme.C_LINE, 6),
    )
    _restock_actions.visible = _mode == "restock"
    if _mode == "shelf":
        _rebuild_shelf()
    else:
        _rebuild_restock()


func _rebuild_shelf() -> void:
    for child in _list.get_children():
        child.queue_free()
    _buttons.clear()
    for goods_id in _order:
        var key := String(goods_id)
        var btn := UITheme.button("", UITheme.C_PANEL_2)
        btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
        btn.custom_minimum_size = Vector2(0, 46)
        var item: Dictionary = Data.get_goods(key)
        btn.icon = GameArt.goods_icon_texture(
            String(item.get("category", "")), String(item.get("rarity", "common")),
        )
        btn.add_theme_constant_override("icon_max_width", 26)
        btn.pressed.connect(func(): goods_pressed.emit(key))
        _list.add_child(btn)
        _buttons[key] = btn
    _refresh_shelf()


func _refresh_shelf() -> void:
    for goods_id in _order:
        var key := String(goods_id)
        if not _buttons.has(key):
            continue
        var btn: Button = _buttons[key]
        var item: Dictionary = Data.get_goods(key)
        var stock := GameState.stock_of(key)
        var picked := 0
        for basket_id in _basket_ids_cache:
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


# ────────────────────────── 进货 ──────────────────────────

func _rebuild_restock() -> void:
    for child in _list.get_children():
        child.queue_free()
    _buttons.clear()

    var cap := GameState.cap_for()
    var total_count := 0
    var total_cost := 0
    var commission_needs := Economy.commission_needs(GameState)
    for goods_id in _order:
        var key := String(goods_id)
        var item: Dictionary = Data.get_goods(key)
        var stock := GameState.stock_of(key)
        var room: int = max(0, cap - stock)
        var buy := int(_restock_plan.get(key, 0))
        var unit_cost: int = max(0, int(item.get("cost", 0)))
        total_count += buy
        total_cost += buy * unit_cost

        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 6)
        row.add_child(UITheme.art_box(
            GameArt.goods_icon_texture(
                String(item.get("category", "")), String(item.get("rarity", "common")),
            ),
            Vector2(24, 24),
        ))
        # 委托货品加「委托」标记，便于玩家优先备货。
        var want := int(commission_needs.get(key, 0))
        var label := "%s  %d/%d  单价 %d" % [
            String(item.get("name", key)), stock, cap, unit_cost,
        ]
        if want > 0:
            label += "  [委托 %d]" % want
        var title := UITheme.label(label, 13, UITheme.C_GOLD if want > 0 else UITheme.C_TEXT)
        title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(title)

        var minus := UITheme.button("-", UITheme.C_PANEL_2)
        minus.custom_minimum_size = Vector2(34, 28)
        minus.disabled = buy <= 0
        minus.pressed.connect(func(): _change_plan(key, -1, room))
        row.add_child(minus)

        var count_label := UITheme.label(str(buy), 14, UITheme.C_GOLD)
        count_label.custom_minimum_size = Vector2(30, 0)
        count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        row.add_child(count_label)

        var plus := UITheme.button("+", UITheme.C_PANEL_2)
        plus.custom_minimum_size = Vector2(34, 28)
        plus.disabled = buy >= room
        plus.pressed.connect(func(): _change_plan(key, 1, room))
        row.add_child(plus)

        _list.add_child(row)

    lbl_status.text = "计划 %d 件 · 花费 %d 灵石 · 现有 %d" % [total_count, total_cost, GameState.money]


func _change_plan(goods_id: String, delta: int, room: int) -> void:
    var current := int(_restock_plan.get(goods_id, 0)) + delta
    current = clampi(current, 0, room)
    if current <= 0:
        _restock_plan.erase(goods_id)
    else:
        _restock_plan[goods_id] = current
    _rebuild_restock()


func _on_auto_plan() -> void:
    var info := Economy.plan_auto_restock(GameState, Data.goods.values(), Data.shop_levels)
    var plan: Dictionary = info.get("plan", {})
    _restock_plan = plan.duplicate()
    _rebuild_restock()


func _on_full_plan() -> void:
    var info := Economy.plan_restock(GameState, Data.goods.values(), Data.shop_levels)
    var plan: Dictionary = info.get("plan", {})
    _restock_plan = plan.duplicate()
    _rebuild_restock()


## 按委托备货：只补进行中委托缺的货，不动常规补货（M12-2-2）。
func _on_commission_plan() -> void:
    var info := Economy.commission_restock_plan(GameState, Data.goods.values(), Data.shop_levels)
    var plan: Dictionary = info.get("plan", {})
    if plan.is_empty():
        var short_ids: Array = info.get("shortIds", [])
        if short_ids.is_empty():
            lbl_status.text = "没有进行中的委托，或委托货品已备齐。"
        else:
            lbl_status.text = "委托货品补不齐：%s" % "、".join(short_ids)
        return
    _restock_plan = plan.duplicate()
    var short_ids_after: Array = info.get("shortIds", [])
    if not short_ids_after.is_empty():
        lbl_status.text = "按委托备货；缺：%s" % "、".join(short_ids_after)
    else:
        lbl_status.text = "已按委托备货，花费 %d 灵石。" % int(info.get("spent", 0))
    _rebuild_restock()


func _on_confirm_plan() -> void:
    if _restock_plan.is_empty():
        lbl_status.text = "还没选要进的货。"
        return
    var plan := _restock_plan.duplicate()
    _restock_plan.clear()
    restock_confirmed.emit(plan)
    set_mode("shelf")