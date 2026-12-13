class_name StoryPanel
extends Control
## 主线弹层：当前章节、目标进度、奖励与已完成记录。只读 GameState / Data。

const MarketSystem = preload("res://scripts/systems/market.gd")

signal closed

var _body: VBoxContainer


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
    panel.custom_minimum_size = Vector2(720, 520)
    center.add_child(panel)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 8)
    col.add_child(header)
    var title := UITheme.label("主线目标", 20, UITheme.C_GOLD)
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

    var finished := bool(status.get("finished", false))
    var head := "主线 · 已通" if finished else "第 %d 章 · %s" % [
        int(status.get("chapter", 0)), String(status.get("chapter_title", "")),
    ]
    _body.add_child(UITheme.label(head, 18, UITheme.C_GOLD))
    _body.add_child(UITheme.label(
        "主线进度 %d/%d · 旗标 %d" % [
            int(status.get("completed", 0)), int(status.get("total", 0)),
            (status.get("flags", []) as Array).size(),
        ], 13, UITheme.C_MUTED))

    if finished:
        _body.add_child(UITheme.label("当前主线已全部完成", 16, UITheme.C_TEXT))
        _body.add_child(UITheme.label(
            "第四~五章已走完，可在顶栏「结局」选择终道。", 13, UITheme.C_MUTED))
    else:
        _body.add_child(UITheme.label(String(status.get("title", "")), 17, UITheme.C_TEXT))
        var desc := UITheme.label(String(status.get("desc", "")), 13, UITheme.C_MUTED)
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _body.add_child(desc)
        _body.add_child(UITheme.separator())
        for objective in status.get("objectives", []):
            _body.add_child(_objective_row(objective))
        var reward = status.get("reward", null)
        if reward is Dictionary:
            var parts: Array = []
            var reward_text := String((reward as Dictionary).get("text", ""))
            if not reward_text.is_empty():
                parts.append(reward_text)
            if int((reward as Dictionary).get("money", 0)) > 0:
                parts.append("灵石 +%d" % int((reward as Dictionary).get("money", 0)))
            if not parts.is_empty():
                var reward_label := UITheme.label("奖励：" + " · ".join(parts), 13, UITheme.C_GOLD)
                reward_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
                _body.add_child(reward_label)

    _populate_market(int(status.get("step", 0)))

    var done_count: int = mini(int(status.get("completed", 0)), Data.story.size())
    if done_count > 0:
        _body.add_child(UITheme.separator())
        _body.add_child(UITheme.label("已完成", 14, UITheme.C_GOLD))
        for index in range(done_count):
            var step = Data.story[index]
            if not (step is Dictionary):
                continue
            var step_dict: Dictionary = step
            var reward = step_dict.get("reward", {})
            var suffix := ""
            if reward is Dictionary and not String((reward as Dictionary).get("title", "")).is_empty():
                suffix = " · " + String((reward as Dictionary).get("title", ""))
            _body.add_child(UITheme.label(
                "第 %d 章 · %s%s" % [
                    int(step_dict.get("chapter", 0)), String(step_dict.get("title", "")), suffix,
                ], 12, UITheme.C_MUTED))


func _populate_market(story_step: int) -> void:
    var market := MarketSystem.summary(GameState, Data.rivals)
    var days := int(market.get("days", 0))
    if days <= 0 and story_step < 6:
        return

    var box := UITheme.make_panel(UITheme.C_PANEL_2, UITheme.C_LINE)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 6)
    box.add_child(col)
    col.add_child(UITheme.label("%s · 坊市份额" % String(market.get("name", "万通商会")), 14, UITheme.C_GOLD))
    if days > 0:
        col.add_child(UITheme.label(
            "近 %d 日流水：万宝阁 %d · %s %d" % [
                days, int(market.get("player7", 0)),
                String(market.get("name", "万通商会")), int(market.get("rival7", 0)),
            ], 12, UITheme.C_MUTED))
    else:
        col.add_child(UITheme.label("收店后开始按日记账，每 7 天滚动计算份额。", 12, UITheme.C_MUTED))

    var bar := ProgressBar.new()
    bar.min_value = 0
    bar.max_value = 100
    bar.value = int(market.get("share", 0))
    bar.show_percentage = false
    bar.custom_minimum_size = Vector2(0, 12)
    col.add_child(bar)
    col.add_child(UITheme.label(
        "当前份额 %d%% · 历史最高 %d%%" % [int(market.get("share", 0)), int(market.get("best", 0))],
        13, UITheme.C_TEXT))
    var milestones: Array = market.get("milestones", [])
    var texts: Array = []
    for value in milestones:
        texts.append("%d%%" % int(value))
    col.add_child(UITheme.label(
        "里程碑 %s；份额只影响主线与称号，不扣灵石、不锁玩法。" % " / ".join(texts),
        12, UITheme.C_MUTED))
    _body.add_child(box)


func _objective_row(objective: Dictionary) -> Control:
    var done := bool(objective.get("done", false))
    var panel := UITheme.make_panel(
        UITheme.C_PANEL_2, UITheme.C_JADE if done else UITheme.C_LINE)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    panel.add_child(row)
    var mark := "✓ " if done else "· "
    var label := UITheme.label(mark + String(objective.get("label", "")), 13,
        UITheme.C_JADE if done else UITheme.C_TEXT)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    row.add_child(UITheme.label("%d / %d" % [
        mini(int(objective.get("current", 0)), int(objective.get("target", 0))),
        int(objective.get("target", 0)),
    ], 12, UITheme.C_MUTED))
    return panel
