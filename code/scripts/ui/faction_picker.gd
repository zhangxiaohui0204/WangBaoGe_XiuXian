class_name FactionPicker
extends Control
## 道途选择：新游戏必选；旧档缺 faction 时补选。选择后不可更改。

signal faction_chosen(faction_id: String)
signal cancelled

var _for_current := false
var _subtitle: Label
var _back_btn: Button
var _cards: HBoxContainer


func _init() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    visible = false
    mouse_filter = Control.MOUSE_FILTER_STOP
    z_index = 25

    var shade := ColorRect.new()
    shade.color = Color(0, 0, 0, 0.72)
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(shade)

    var center := CenterContainer.new()
    center.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var panel := UITheme.make_panel(UITheme.C_PANEL, UITheme.C_GOLD)
    panel.custom_minimum_size = Vector2(920, 640)
    center.add_child(panel)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    panel.add_child(col)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 8)
    col.add_child(header)
    var title := UITheme.label("选择道途", 24, UITheme.C_GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)
    _back_btn = UITheme.button("返回标题", UITheme.C_PANEL_2)
    _back_btn.custom_minimum_size = Vector2(92, 34)
    _back_btn.pressed.connect(func(): cancelled.emit())
    header.add_child(_back_btn)

    _subtitle = UITheme.label("", 13, UITheme.C_MUTED)
    _subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(_subtitle)
    col.add_child(UITheme.separator())

    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    col.add_child(scroll)
    _cards = HBoxContainer.new()
    _cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _cards.add_theme_constant_override("separation", 12)
    scroll.add_child(_cards)


func open(for_current_state: bool) -> void:
    _for_current = for_current_state
    _back_btn.visible = not for_current_state
    _subtitle.text = (
        "旧存档还没有道途；选择后店主形象与货架会更新。当前版本选择后不可更改。"
        if for_current_state
        else "道途决定店主形象与专属货品；当前版本选择后不可更改。"
    )
    _rebuild()
    visible = true


func close() -> void:
    visible = false


func _rebuild() -> void:
    for child in _cards.get_children():
        child.queue_free()
    for info in Data.factions:
        if info is Dictionary:
            _cards.add_child(_make_card(info))


func _make_card(info: Dictionary) -> Control:
    var faction_id := String(info.get("id", ""))
    var panel := UITheme.make_panel(UITheme.C_PANEL_2, UITheme.C_LINE)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.custom_minimum_size = Vector2(270, 460)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    panel.add_child(col)

    var art := UITheme.art_box(GameArt.portrait_texture(String(info.get("owner_cast", "owner")), "happy"), Vector2(150, 188))
    art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    col.add_child(art)

    var name_label := UITheme.label(String(info.get("name", faction_id)), 20, UITheme.C_GOLD)
    name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(name_label)

    var desc := UITheme.label(String(info.get("desc", "")), 13, UITheme.C_MUTED)
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    desc.custom_minimum_size = Vector2(0, 62)
    col.add_child(desc)
    col.add_child(UITheme.separator())

    col.add_child(UITheme.label("专属货品", 14, UITheme.C_JADE))
    var goods := Data.faction_goods_for(faction_id)
    if goods.is_empty():
        col.add_child(UITheme.label("暂无", 12, UITheme.C_MUTED))
    for item in goods:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 6)
        row.add_child(UITheme.art_box(GameArt.goods_icon_texture(
            String(item.get("category", "")), String(item.get("rarity", "common")),
        ), Vector2(24, 24)))
        var label := UITheme.label("%s · Lv.%d · %d" % [
            String(item.get("name", item.get("id", ""))),
            int(item.get("unlock_level", 1)),
            int(item.get("base_price", 0)),
        ], 12, UITheme.C_TEXT)
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(label)
        col.add_child(row)

    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    col.add_child(spacer)

    var btn := UITheme.button("选择此道途", UITheme.C_GOLD)
    btn.custom_minimum_size = Vector2(0, 40)
    btn.pressed.connect(func(): _choose(faction_id))
    col.add_child(btn)
    return panel


func _choose(faction_id: String) -> void:
    visible = false
    faction_chosen.emit(faction_id)
