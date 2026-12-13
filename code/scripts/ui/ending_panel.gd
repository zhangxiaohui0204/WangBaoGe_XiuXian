class_name EndingPanel
extends Control
## 结局弹层：三结局条件、解锁状态、择道与二周目入口。只读 GameState / Data。

signal closed
signal state_changed
signal new_game_plus_requested(legacy: Dictionary)

const EndingsSystem = preload("res://scripts/systems/endings.gd")

var _body: VBoxContainer
var _shade: ColorRect


func _init() -> void:
    visible = false
    set_anchors_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP

    _shade = ColorRect.new()
    _shade.color = Color(0, 0, 0, 0.55)
    _shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    _shade.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(_shade)

    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var panel := UITheme.make_panel(UITheme.C_PANEL, UITheme.C_GOLD)
    panel.custom_minimum_size = Vector2(760, 560)
    center.add_child(panel)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 8)
    col.add_child(header)
    var title := UITheme.label("择道 · 三结局", 20, UITheme.C_GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    var close_btn := UITheme.button("关闭", UITheme.C_PANEL_2)
    close_btn.custom_minimum_size = Vector2(72, 32)
    close_btn.pressed.connect(_on_close)
    header.add_child(close_btn)
    col.add_child(UITheme.separator())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(scroll)
    _body = VBoxContainer.new()
    _body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _body.add_theme_constant_override("separation", 8)
    scroll.add_child(_body)


func open(status: Dictionary) -> void:
    visible = true
    _populate(status)


func close() -> void:
    visible = false


func _on_close() -> void:
    visible = false
    closed.emit()


func _populate(status: Dictionary) -> void:
    for child in _body.get_children():
        child.queue_free()

    var chosen := String(status.get("chosen", ""))
    var seen := int(status.get("seenCount", 0))
    var legacy: Dictionary = status.get("legacy", {})
    var seen_ids: Array = legacy.get("endings", [])
    var runs := int(legacy.get("runs", 0))
    var endings: Array = status.get("endings", [])

    if chosen.is_empty():
        _body.add_child(UITheme.label(
            "任一套条件达成即可选择；已解锁 %d/%d。" % [int(status.get("unlockedCount", 0)), endings.size()],
            13, UITheme.C_MUTED))
    else:
        var picked: Dictionary = status.get("chosenEnding", {})
        _body.add_child(UITheme.label(
            "第 %d 天择道 · 已见结局 %d/%d · 二周目 %d 次" % [
                int(status.get("day", 0)), seen, endings.size(), runs,
            ], 13, UITheme.C_MUTED))

    for entry in endings:
        if not (entry is Dictionary):
            continue
        _body.add_child(_ending_card(entry, chosen, seen_ids))

    if not chosen.is_empty():
        _body.add_child(UITheme.separator())
        _body.add_child(UITheme.label(
            "二周目继承结局图鉴，开局声望 +5；不继承灵石、铺子与库存。", 12, UITheme.C_MUTED))
        var plus := UITheme.button("开始二周目", UITheme.C_JADE)
        plus.custom_minimum_size = Vector2(0, 38)
        plus.pressed.connect(func():
            new_game_plus_requested.emit(EndingsSystem.new_game_plus_legacy(GameState))
        )
        _body.add_child(plus)
    elif int(status.get("unlockedCount", 0)) > 0:
        _body.add_child(UITheme.label("选择后本局结束，可在结局页开启二周目。", 12, UITheme.C_MUTED))


func _ending_card(entry: Dictionary, chosen: String, seen_ids: Array) -> Control:
    var unlocked := bool(entry.get("unlocked", false))
    var selected := String(entry.get("id", "")) == chosen
    var border := UITheme.C_GOLD if (unlocked or selected) else UITheme.C_LINE
    var card := UITheme.make_panel(UITheme.C_PANEL_2, border)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 4)
    card.add_child(col)

    col.add_child(UITheme.label(String(entry.get("name", "")), 16, UITheme.C_GOLD))
    col.add_child(UITheme.label(String(entry.get("title", "")), 12, UITheme.C_MUTED))
    var desc := UITheme.label(String(entry.get("desc", "")), 13, UITheme.C_TEXT)
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(desc)

    for requirement in entry.get("requirements", []):
        if not (requirement is Dictionary):
            continue
        var done := bool((requirement as Dictionary).get("done", false))
        var target := int((requirement as Dictionary).get("target", 0))
        var current := mini(int((requirement as Dictionary).get("current", 0)), target)
        col.add_child(UITheme.label(
            "%s%s %d / %d" % [
                "✓ " if done else "· ", String((requirement as Dictionary).get("label", "")),
                current, target,
            ], 12, UITheme.C_JADE if done else UITheme.C_MUTED))

    col.add_child(UITheme.label(
            "图鉴：%s" % ("已见" if seen_ids.has(String(entry.get("id", ""))) else "未收录"),
            12, UITheme.C_JADE if seen_ids.has(String(entry.get("id", ""))) else UITheme.C_MUTED))

    if selected:
        col.add_child(UITheme.label("本局已择此道", 13, UITheme.C_GOLD))
    elif not chosen.is_empty():
        col.add_child(UITheme.label("本局已择道，无法更改", 12, UITheme.C_MUTED))
    elif unlocked:
        var pick := UITheme.button("选择此结局", UITheme.C_GOLD)
        pick.custom_minimum_size = Vector2(0, 34)
        pick.pressed.connect(func():
            var result := EndingsSystem.choose(GameState, String(entry.get("id", "")), Data.endings)
            if bool(result.get("ok", false)):
                SaveManager.record_legacy(GameState.legacy)
                state_changed.emit()
                _populate(EndingsSystem.status(GameState, Data.endings))
        )
        col.add_child(pick)
    else:
        col.add_child(UITheme.label("条件未达成", 12, UITheme.C_MUTED))

    return card