class_name TitleScreen
extends Control
## 标题界面：继续上次 / 选择存档 / 新游戏（新游戏后进入道途选择）。

signal new_game_requested
signal new_game_plus_requested
signal slots_requested
signal load_slot_requested(slot: String)

var _continue_btn: Button
var _plus_btn: Button
var _recent_label: Label
var _notes: VBoxContainer


func _init() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    z_index = 20

    var shade := ColorRect.new()
    shade.color = Color(0.06, 0.05, 0.04, 0.82)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var panel := UITheme.make_panel(UITheme.C_PANEL, UITheme.C_GOLD)
    panel.custom_minimum_size = Vector2(560, 430)
    center.add_child(panel)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 12)
    panel.add_child(col)

    var title := UITheme.label("万宝阁", 40, UITheme.C_GOLD)
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(title)
    var sub := UITheme.label("修仙售货铺 · 多存档", 15, UITheme.C_JADE)
    sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(sub)
    col.add_child(UITheme.separator())

    _recent_label = UITheme.label("", 13, UITheme.C_MUTED)
    _recent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _recent_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(_recent_label)

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 10)
    actions.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_child(actions)

    _continue_btn = UITheme.button("继续上次", UITheme.C_GOLD)
    _continue_btn.custom_minimum_size = Vector2(0, 42)
    _continue_btn.pressed.connect(_on_continue)
    actions.add_child(_continue_btn)

    _plus_btn = UITheme.button("二周目", UITheme.C_GOLD)
    _plus_btn.custom_minimum_size = Vector2(0, 42)
    _plus_btn.visible = false
    _plus_btn.pressed.connect(func(): new_game_plus_requested.emit())
    actions.add_child(_plus_btn)

    var slots_btn := UITheme.button("选择存档", UITheme.C_PANEL_2)
    slots_btn.custom_minimum_size = Vector2(0, 42)
    slots_btn.pressed.connect(func(): slots_requested.emit())
    actions.add_child(slots_btn)

    var new_btn := UITheme.button("新游戏", UITheme.C_JADE)
    new_btn.custom_minimum_size = Vector2(0, 42)
    new_btn.pressed.connect(func(): new_game_requested.emit())
    actions.add_child(new_btn)

    col.add_child(UITheme.separator())
    _notes = VBoxContainer.new()
    _notes.add_theme_constant_override("separation", 2)
    col.add_child(_notes)

    var footer := UITheme.label("存档：自动 + 3 个手动槽。日结、空闲 5 分钟、关闭游戏前自动写入。", 12, UITheme.C_MUTED)
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(footer)


func open(migration: Dictionary = {}) -> void:
    visible = true
    var recent := SaveManager.most_recent_slot()
    _continue_btn.disabled = recent.is_empty()
    if recent.is_empty():
        _recent_label.text = "还没有存档，开一局新游戏吧。"
    else:
        _recent_label.text = "最近：%s · 第 %d 天 · %d 灵石 · %s" % [
            String(recent.get("label", recent.get("slot", ""))),
            int(recent.get("day", 0)),
            int(recent.get("money", 0)),
            String(recent.get("saved_at", "")),
        ]

    for child in _notes.get_children():
        child.queue_free()
    var legacy := SaveManager.load_legacy()
    _plus_btn.visible = int(legacy.get("runs", 0)) > 0
    if _plus_btn.visible:
        _notes.add_child(UITheme.label(
            "继承记录：已见结局 %d/3 · 二周目 %d 次 · 新周目开局声望 +5" % [
                (legacy.get("endings", []) as Array).size(), int(legacy.get("runs", 0)),
            ], 13, UITheme.C_JADE))
    if bool(migration.get("migrated", false)):
        _notes.add_child(UITheme.label("旧版单槽存档已迁移到「存档 1」。", 13, UITheme.C_JADE))
    if bool(migration.get("backup", false)):
        _notes.add_child(UITheme.label("「存档 1」已有新档，旧档已保留为备份。", 13, UITheme.C_MUTED))


func close() -> void:
    visible = false


func _on_continue() -> void:
    var recent := SaveManager.most_recent_slot()
    if not recent.is_empty():
        load_slot_requested.emit(String(recent.get("slot", "")))
