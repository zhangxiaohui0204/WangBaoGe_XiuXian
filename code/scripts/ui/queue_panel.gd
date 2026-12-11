class_name QueuePanel
extends PanelContainer
## 左侧客流列表：待处理的骚扰事件 + 今日还在门口等待的客人。

signal resolve_event(event_uid: String, choice: String)

var _list: VBoxContainer


func _init() -> void:
    custom_minimum_size = Vector2(250, 0)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_stretch_ratio = 0.9
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL, UITheme.C_LINE))

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    add_child(col)
    col.add_child(UITheme.label("今日客流", 17, UITheme.C_GOLD))
    col.add_child(UITheme.separator())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(scroll)

    _list = VBoxContainer.new()
    _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list.add_theme_constant_override("separation", 6)
    scroll.add_child(_list)


func refresh(waiting: Array, pending_events: Array = []) -> void:
    for child in _list.get_children():
        child.queue_free()
    for event in pending_events:
        if event is Dictionary:
            _add_event_card(event)
    if waiting.is_empty() and pending_events.is_empty():
        _list.add_child(UITheme.label("门口没人了。", 14, UITheme.C_MUTED))
        return
    for i in waiting.size():
        var guest = waiting[i]
        if not (guest is Dictionary):
            continue
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var cast_key := String((guest as Dictionary).get("identity_key", "scattered"))
        row.add_child(UITheme.art_box(GameArt.portrait_texture(cast_key, "happy"), Vector2(34, 46)))
        var line := "%d. %s · %s  预算约 %d" % [
            i + 1,
            String((guest as Dictionary).get("name", "客人")),
            String((guest as Dictionary).get("identity", "")),
            int((guest as Dictionary).get("budget", 0)),
        ]
        var color := UITheme.C_TEXT if i == 0 else UITheme.C_MUTED
        var lbl := UITheme.label(line, 14, color)
        lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
        row.add_child(lbl)
        _list.add_child(row)


func _add_event_card(event: Dictionary) -> void:
    var card := UITheme.make_panel(UITheme.C_PANEL_2, UITheme.C_RED)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 4)
    card.add_child(col)
    col.add_child(UITheme.label("事件 · %s" % String(event.get("title", "")), 15, UITheme.C_RED))
    var desc := UITheme.label(String(event.get("desc", "")), 12, UITheme.C_MUTED)
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(desc)

    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 4)
    grid.add_theme_constant_override("v_separation", 4)
    col.add_child(grid)
    var uid := String(event.get("uid", ""))
    var pay_cost := EventsSystem.pay_cost(GameState, event)
    _add_event_button(grid, "破财 %d" % pay_cost, uid, "pay")
    _add_event_button(grid, "据理", uid, "stand")
    _add_event_button(grid, "护卫", uid, "guard")
    _add_event_button(grid, "宗门", uid, "sect")
    _list.add_child(card)


func _add_event_button(grid: GridContainer, text: String, uid: String, choice: String) -> void:
    var btn := UITheme.button(text, UITheme.C_PANEL)
    btn.custom_minimum_size = Vector2(0, 26)
    btn.add_theme_font_size_override("font_size", 12)
    btn.pressed.connect(func(): resolve_event.emit(uid, choice))
    grid.add_child(btn)