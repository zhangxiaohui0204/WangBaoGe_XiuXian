class_name ManagePanel
extends Control
## 店铺管理浮层：店员 / 炼丹炼器 / 宗门 / 拍卖 / 地图。
## G4-1 先接店员；其余标签在 G4-2/G4-3 填充。

signal close_pressed
signal hire_requested(employee_id: String)
signal fire_requested(employee_id: String)
signal build_requested(building_id: String)
signal assign_requested(employee_id: String, building_id: String)
signal sect_switch_requested(sect_id: String)
signal sect_support_requested
signal sect_pay_requested
signal auction_bid_requested(index: int)
signal commission_accept_requested(uid: String)
signal commission_deliver_requested(uid: String)
signal consign_requested(goods_id: String)
signal withdraw_requested(uid: String)
signal travel_requested(region_id: String)

var _tab := "employees"
var _body: VBoxContainer
var _tabs: Dictionary = {}


func _init() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP

    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.55)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var panel := UITheme.make_panel(UITheme.C_PANEL, UITheme.C_GOLD)
    panel.custom_minimum_size = Vector2(820, 560)
    center.add_child(panel)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 8)
    col.add_child(header)
    var title := UITheme.label("店铺管理", 20, UITheme.C_GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close_btn := UITheme.button("关闭", UITheme.C_PANEL_2)
    close_btn.custom_minimum_size = Vector2(72, 32)
    close_btn.pressed.connect(func(): close_pressed.emit())
    header.add_child(close_btn)
    col.add_child(UITheme.separator())

    var tab_row := HBoxContainer.new()
    tab_row.add_theme_constant_override("separation", 6)
    col.add_child(tab_row)
    _add_tab(tab_row, "employees", "店员")
    _add_tab(tab_row, "crafting", "炼丹炼器")
    _add_tab(tab_row, "sect", "宗门")
    _add_tab(tab_row, "auction", "拍卖")
    _add_tab(tab_row, "map", "地图")
    col.add_child(UITheme.separator())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(scroll)
    _body = VBoxContainer.new()
    _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _body.add_theme_constant_override("separation", 6)
    scroll.add_child(_body)


func _add_tab(row: HBoxContainer, key: String, text: String) -> void:
    var btn := UITheme.button(text, UITheme.C_PANEL_2)
    btn.custom_minimum_size = Vector2(0, 34)
    btn.pressed.connect(_on_tab_requested.bind(key))
    row.add_child(btn)
    _tabs[key] = btn


func _on_tab_requested(key: String) -> void:
    _tab = key
    refresh()


func open() -> void:
    visible = true
    refresh()


func close() -> void:
    visible = false


func refresh() -> void:
    for key in _tabs.keys():
        var btn: Button = _tabs[key]
        var color := UITheme.C_GOLD if key == _tab else UITheme.C_PANEL_2
        btn.add_theme_stylebox_override("normal", UITheme.panel_style(color, UITheme.C_LINE, 6))
    for child in _body.get_children():
        child.queue_free()
    match _tab:
        "employees":
            _build_employees()
        "crafting":
            _placeholder("炼丹阁 / 炼器阁将在 G4-2 接入。")
        "sect":
            _placeholder("宗门税赋将在 G4-2 接入。")
        "auction":
            _placeholder("拍卖 / 委托 / 寄卖将在 G4-3 接入。")
        "map":
            _placeholder("三地区与迁店将在 G4-3 接入。")
        _:
            _placeholder("")


func _placeholder(text: String) -> void:
    _body.add_child(UITheme.label(text, 14, UITheme.C_MUTED))


func _role_label(role: String) -> String:
    match role:
        "clerk":
            return "伙计"
        "guard":
            return "护卫"
        "alchemist":
            return "炼丹师"
        "forge":
            return "炼器师"
        _:
            return role


func _build_employees() -> void:
    _body.add_child(UITheme.label("当前雇员 · 槽位 %d / %d" % [
        GameState.employees.size(), GameState.employee_slots(),
    ], 16, UITheme.C_GOLD))
    if GameState.employees.is_empty():
        _body.add_child(UITheme.label("还没有雇员。", 14, UITheme.C_MUTED))
    else:
        for employee in GameState.employees:
            if not (employee is Dictionary):
                continue
            var row := HBoxContainer.new()
            row.add_theme_constant_override("separation", 8)
            var info := UITheme.label("%s · %s Lv.%d · 日薪 %d · 欠薪 %d 天" % [
                String(employee.get("name", "雇员")),
                _role_label(String(employee.get("role", "clerk"))),
                int(employee.get("level", 1)),
                int(employee.get("wage", 0)),
                int(employee.get("unpaidDays", 0)),
            ], 14, UITheme.C_TEXT)
            info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            row.add_child(info)
            var fire := UITheme.button("解雇", UITheme.C_RED)
            fire.custom_minimum_size = Vector2(64, 30)
            fire.pressed.connect(func(): fire_requested.emit(String(employee.get("id", ""))))
            row.add_child(fire)
            _body.add_child(row)

    _body.add_child(UITheme.separator())
    _body.add_child(UITheme.label("可招聘", 16, UITheme.C_GOLD))
    var hired: Dictionary = {}
    for employee in GameState.employees:
        if employee is Dictionary:
            hired[String(employee.get("id", ""))] = true

    var candidates: Array = []
    for template in Data.employees:
        if not (template is Dictionary):
            continue
        var key := String(template.get("id", ""))
        if hired.has(key):
            continue
        if int(template.get("unlock_shop_level", 1)) > int(GameState.shop_level):
            continue
        candidates.append(template)
    candidates.sort_custom(func(a, b): return int(a.get("level", 1)) < int(b.get("level", 1)))

    if candidates.is_empty():
        _body.add_child(UITheme.label("当前等级没有新的雇员可招。", 14, UITheme.C_MUTED))
        return
    for template in candidates:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var info := UITheme.label("%s · %s Lv.%d · 日薪 %d · 招聘 %d" % [
            String(template.get("name", "雇员")),
            _role_label(String(template.get("role", "clerk"))),
            int(template.get("level", 1)),
            int(template.get("wage", 0)),
            int(template.get("hire_cost", 0)),
        ], 14, UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var hire := UITheme.button("招聘", UITheme.C_JADE)
        hire.custom_minimum_size = Vector2(64, 30)
        hire.disabled = GameState.employees.size() >= GameState.employee_slots() or GameState.money < int(template.get("hire_cost", 0))
        hire.pressed.connect(func(): hire_requested.emit(String(template.get("id", ""))))
        row.add_child(hire)
        _body.add_child(row)