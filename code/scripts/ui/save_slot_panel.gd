class_name SaveSlotPanel
extends Control
## 存档槽面板：读取 / 写入 / 删除。自动槽只在读取时可选，手动槽可覆盖。

signal slot_selected(slot: String)
signal closed

var mode := "load"
var _title: Label
var _hint: Label
var _list: VBoxContainer


func _init() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    z_index = 30

    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.6)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var panel := UITheme.make_panel(UITheme.C_PANEL, UITheme.C_GOLD)
    panel.custom_minimum_size = Vector2(760, 520)
    center.add_child(panel)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 8)
    col.add_child(header)
    _title = UITheme.label("存档", 20, UITheme.C_GOLD)
    _title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(_title)
    var close_btn := UITheme.button("关闭", UITheme.C_PANEL_2)
    close_btn.custom_minimum_size = Vector2(72, 32)
    close_btn.pressed.connect(_on_close)
    header.add_child(close_btn)
    col.add_child(UITheme.separator())

    _hint = UITheme.label("", 13, UITheme.C_MUTED)
    _hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(_hint)
    col.add_child(UITheme.separator())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(scroll)
    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list.add_theme_constant_override("separation", 8)
    scroll.add_child(_list)


func open(new_mode: String) -> void:
    mode = new_mode if new_mode in ["load", "save"] else "load"
    visible = true
    _title.text = "读取存档" if mode == "load" else "选择手动存档位"
    _hint.text = (
        "自动存档会在日结、空闲 5 分钟、关闭游戏前写入；手动槽由你决定。"
        if mode == "load"
        else "选择 1~3 号手动槽写入。自动存档由系统维护，不在这里覆盖。"
    )
    _refresh()


func close() -> void:
    visible = false


func _on_close() -> void:
    visible = false
    closed.emit()


func _refresh() -> void:
    for child in _list.get_children():
        child.queue_free()
    for meta in SaveManager.list_slots():
        _add_slot_row(meta)


func _add_slot_row(meta: Dictionary) -> void:
    var slot := String(meta.get("slot", ""))
    var empty := bool(meta.get("empty", true))
    var corrupt := bool(meta.get("corrupt", false))
    var row_panel := UITheme.make_panel(UITheme.C_PANEL_2, UITheme.C_LINE)
    _list.add_child(row_panel)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    row_panel.add_child(row)

    var info := VBoxContainer.new()
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.add_theme_constant_override("separation", 2)
    row.add_child(info)

    var head := UITheme.label("%s · %s" % [
        String(meta.get("label", slot)),
        "自动" if String(meta.get("kind", "")) == "auto" else "手动",
    ], 15, UITheme.C_GOLD)
    info.add_child(head)
    info.add_child(UITheme.label(_summary_text(meta, empty, corrupt), 13, UITheme.C_TEXT))
    if not empty and not corrupt:
        info.add_child(UITheme.label(String(meta.get("saved_at", "")), 12, UITheme.C_MUTED))

    var action := UITheme.button("", UITheme.C_JADE)
    action.custom_minimum_size = Vector2(82, 32)
    if mode == "load":
        action.text = "读取"
        action.disabled = empty or corrupt
        action.pressed.connect(func(): _select(slot))
    else:
        if String(meta.get("kind", "")) == "auto":
            action.text = "自动档"
            action.disabled = true
        else:
            action.text = "写入" if empty else "覆盖"
            action.pressed.connect(func(): _select(slot))
    row.add_child(action)

    if String(meta.get("kind", "")) == "manual" and not empty:
        var remove := UITheme.button("删除", UITheme.C_RED_BTN)
        remove.custom_minimum_size = Vector2(62, 32)
        remove.pressed.connect(func(): _delete(slot))
        row.add_child(remove)


func _summary_text(meta: Dictionary, empty: bool, corrupt: bool) -> String:
    if corrupt:
        return "存档损坏，可在保存模式覆盖。"
    if empty:
        return "空档位"
    var faction_id := String(meta.get("faction_id", ""))
    var faction_name := "未择道途"
    if not faction_id.is_empty():
        var info := Data.get_faction(faction_id)
        if not info.is_empty():
            faction_name = String(info.get("name", faction_id))
    return "第 %d 天 · 铺子 Lv.%d · %s · %d 灵石 · %s" % [
        int(meta.get("day", 0)),
        int(meta.get("shop_level", 0)),
        Rules.realm_name_at(int(meta.get("realm_index", 0))),
        int(meta.get("money", 0)),
        faction_name,
    ]


func _select(slot: String) -> void:
    visible = false
    slot_selected.emit(slot)


func _delete(slot: String) -> void:
    SaveManager.delete_slot(slot)
    _refresh()
