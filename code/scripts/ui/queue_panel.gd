class_name QueuePanel
extends PanelContainer
## 左侧客流列表：今日还在门口等待的客人。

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

    _list = VBoxContainer.new()
    _list.add_theme_constant_override("separation", 6)
    _list.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(_list)


func refresh(waiting: Array) -> void:
    for child in _list.get_children():
        child.queue_free()
    if waiting.is_empty():
        _list.add_child(UITheme.label("门口没人了。", 14, UITheme.C_MUTED))
        return
    for i in waiting.size():
        var guest = waiting[i]
        if not (guest is Dictionary):
            continue
        var line := "%d. %s · %s  预算约 %d" % [
            i + 1,
            String((guest as Dictionary).get("name", "客人")),
            String((guest as Dictionary).get("identity", "")),
            int((guest as Dictionary).get("budget", 0)),
        ]
        var color := UITheme.C_TEXT if i == 0 else UITheme.C_MUTED
        var lbl := UITheme.label(line, 14, color)
        lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _list.add_child(lbl)