class_name CounterPanel
extends PanelContainer
## 中栏柜台：当前客人、需求、对话、柜台篮子与提示。

signal remove_basket(index: int)
signal peddler_buy(index: int)
signal peddler_haggle(index: int)
signal peddler_appraise(index: int)
signal barter_requested(goods_id: String)

var customer_name: Label
var customer_info: Label
var customer_need: Label
var dialogue: Label
var hint: Label
var basket_title: Label
var _basket_list: VBoxContainer
var basket_total: Label
var peddler_title: Label
var _peddler_list: VBoxContainer
var _barter_row: HBoxContainer
var _barter_select: OptionButton
var _barter_ids: Array = []

const STAGE_HEIGHT := 235

## 招牌文字定位：各档外部 PNG 背景里空白牌匾的中心（背景纹理 1440×600 的像素坐标）。
## 缺少外部 PNG 时回退 SVG，牌匾中心固定在 (720, 164)。
const SIGN_SIZE := 240
const SIGN_ANCHORS := {
    1: Vector2(857, 128),
    2: Vector2(967, 95),
    3: Vector2(862, 98),
    4: Vector2(852, 162),
    5: Vector2(897, 102),
}
const SIGN_ANCHOR_SVG := Vector2(720, 164)

var _stage: Control
var _shop_bg: TextureRect
var _deco_overlay: Control
var _deco_key := ""
const DecorationSystem = preload("res://scripts/systems/decorations.gd")
var _sign: Label
var _owner_art: TextureRect
var _owner_cast := "owner"
var _guest_art: TextureRect
var _stage_level := 0
var _guest_cast := ""
var _guest_mood := ""


func _init() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_stretch_ratio = 2.0
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL_2, UITheme.C_GOLD))

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    add_child(col)

    col.add_child(_build_stage())

    customer_name = UITheme.label("铺子静悄悄的", 26, UITheme.C_TEXT)
    customer_info = UITheme.label("", 14, UITheme.C_MUTED)
    customer_need = UITheme.label("", 19, UITheme.C_GOLD)
    customer_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    dialogue = UITheme.label("点下方「下一位客人」开张。", 16, UITheme.C_TEXT)
    dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
    dialogue.vertical_alignment = VERTICAL_ALIGNMENT_TOP

    peddler_title = UITheme.label("", 15, UITheme.C_GOLD)
    peddler_title.visible = false
    _peddler_list = VBoxContainer.new()
    _peddler_list.add_theme_constant_override("separation", 4)
    _barter_row = HBoxContainer.new()
    _barter_row.add_theme_constant_override("separation", 6)
    _barter_row.visible = false
    _barter_select = OptionButton.new()
    _barter_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _barter_row.add_child(_barter_select)
    var barter_btn := UITheme.button("拿库存换", UITheme.C_PANEL_2)
    barter_btn.custom_minimum_size = Vector2(0, 32)
    barter_btn.pressed.connect(_on_barter_pressed)
    _barter_row.add_child(barter_btn)

    basket_title = UITheme.label("柜台篮子：空 —— 点右侧货品加进来", 14, UITheme.C_JADE)
    _basket_list = VBoxContainer.new()
    _basket_list.add_theme_constant_override("separation", 4)
    basket_total = UITheme.label("", 14, UITheme.C_GOLD)

    hint = UITheme.label("", 14, UITheme.C_JADE)
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    col.add_child(customer_name)
    col.add_child(customer_info)
    col.add_child(UITheme.separator())
    col.add_child(customer_need)
    col.add_child(peddler_title)
    col.add_child(_peddler_list)
    col.add_child(_barter_row)
    col.add_child(basket_title)
    col.add_child(_basket_list)
    col.add_child(basket_total)
    col.add_child(UITheme.separator())
    col.add_child(dialogue)
    col.add_child(UITheme.separator())
    col.add_child(hint)


# ────────────────────────── 舞台 ──────────────────────────

func _build_stage() -> Control:
    _stage = Control.new()
    _stage.custom_minimum_size = Vector2(0, STAGE_HEIGHT)
    _stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _stage.clip_contents = true

    _shop_bg = TextureRect.new()
    _shop_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    _shop_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _shop_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    _shop_bg.texture = GameArt.shop_texture(1)
    _shop_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _stage.add_child(_shop_bg)
    _stage_level = 1

    _deco_overlay = Control.new()
    _deco_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
    _deco_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _stage.add_child(_deco_overlay)

    _sign = UITheme.label("万宝阁", 26, Color("#F7E3A8"))
    _sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _sign.add_theme_color_override("font_outline_color", Color("#5A2A1E"))
    _sign.add_theme_constant_override("outline_size", 4)
    _sign.size = Vector2(SIGN_SIZE, SIGN_SIZE * 0.2)
    _stage.add_child(_sign)
    _stage.resized.connect(_place_sign)

    _owner_art = _make_actor()
    _owner_art.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    _owner_art.offset_left = -154
    _owner_art.offset_top = -178
    _owner_art.offset_right = -22
    _owner_art.offset_bottom = -6
    _owner_art.texture = GameArt.portrait_texture("owner", "happy")
    _stage.add_child(_owner_art)

    _guest_art = _make_actor()
    _guest_art.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    _guest_art.offset_left = 22
    _guest_art.offset_top = -178
    _guest_art.offset_right = 154
    _guest_art.offset_bottom = -6
    _guest_art.visible = false
    _stage.add_child(_guest_art)
    return _stage


func _make_actor() -> TextureRect:
    var actor := TextureRect.new()
    actor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    actor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return actor


## 店主立绘按道途切换：owner / owner_immortal / owner_demon / owner_ghost。
func set_owner_cast(cast_key: String) -> void:
    var key := cast_key if not cast_key.is_empty() else "owner"
    if key == _owner_cast:
        return
    _owner_cast = key
    if _owner_art != null:
        _owner_art.texture = GameArt.portrait_texture(key, "happy")


## 舞台刷新：店铺背景随等级换档；guest_cast 为空时隐藏顾客（店主常驻）。
func refresh_stage(shop_level: int, guest_cast: String, guest_mood: String) -> void:
    var level := clampi(shop_level, 1, 5)
    if level != _stage_level:
        _stage_level = level
        _shop_bg.texture = GameArt.shop_texture(level)
        _place_sign()
    _refresh_decor()

    if guest_cast.is_empty():
        _guest_cast = ""
        _guest_mood = ""
        _guest_art.visible = false
        return
    var mood := guest_mood if GameArt.MOODS.has(guest_mood) else "happy"
    if guest_cast == _guest_cast and mood == _guest_mood:
        _guest_art.visible = true
        return
    _guest_cast = guest_cast
    _guest_mood = mood
    _guest_art.texture = GameArt.portrait_texture(guest_cast, mood)
    _guest_art.visible = true


## 把招牌文字对到背景图里空白牌匾的中心：背景按 COVER 铺满舞台，需按裁切偏移换算。
## 装修叠加层：用色块标出已购置陈设与店面风格；不依赖外部素材。
func _refresh_decor() -> void:
    if _deco_overlay == null or _stage == null or _stage.size.x <= 0.0:
        return
    var info := DecorationSystem.summary(GameState, Data.decorations)
    var style := String(info.get("style", "classic"))
    var owned: Array = []
    for item in info.get("list", []):
        if item is Dictionary and bool((item as Dictionary).get("owned", false)):
            owned.append(String((item as Dictionary).get("id", "")))
    var key := "%s|%s" % [style, ",".join(owned)]
    if key == _deco_key:
        return
    _deco_key = key
    for child in _deco_overlay.get_children():
        child.queue_free()
    var tints := {
        "classic": Color("#8C6239"),
        "crimson": Color("#B23A2A"),
        "jade": Color("#4F8B7A"),
    }
    var tint: Color = tints.get(style, tints["classic"])
    var w := _stage.size.x
    var h := _stage.size.y
    if style != "classic":
        for x in [0.04, 0.92]:
            var strip := ColorRect.new()
            strip.color = Color(tint.r, tint.g, tint.b, 0.35)
            strip.position = Vector2(w * x, h * 0.05)
            strip.size = Vector2(w * 0.04, h * 0.8)
            _deco_overlay.add_child(strip)
    var marks := {
        "deco_lantern": [0.18, 0.2],
        "deco_sign": [0.5, 0.18],
        "deco_carpet": [0.5, 0.88],
        "deco_scroll": [0.12, 0.3],
        "deco_jade_screen": [0.1, 0.75],
        "deco_spirit_spring": [0.85, 0.85],
        "deco_arrays": [0.5, 0.8],
        "deco_incense": [0.9, 0.8],
        "deco_lattice": [0.62, 0.45],
    }
    for id in owned:
        var anchor = marks.get(id, null)
        if anchor == null:
            continue
        var dot := ColorRect.new()
        dot.color = Color(0.96, 0.87, 0.55, 0.7)
        dot.size = Vector2(w * 0.035, w * 0.035)
        dot.position = Vector2(w * float(anchor[0]), h * float(anchor[1]))
        _deco_overlay.add_child(dot)


func _place_sign() -> void:
    var texture := _shop_bg.texture
    if texture == null or _stage.size.x <= 0.0 or _stage.size.y <= 0.0:
        return
    var anchor: Vector2 = SIGN_ANCHORS.get(_stage_level, SIGN_ANCHOR_SVG)
    if not GameArt.has_external(GameArt.shop_path(_stage_level)):
        anchor = SIGN_ANCHOR_SVG
    var image := texture.get_size()
    var scale := maxf(_stage.size.x / image.x, _stage.size.y / image.y)
    var offset := (image * scale - _stage.size) * 0.5
    _sign.position = anchor * scale - offset - _sign.size * 0.5



func refresh_customer(customer: Dictionary) -> void:
    if customer.is_empty():
        customer_name.text = "铺子静悄悄的"
        customer_info.text = ""
        customer_need.text = ""
        return
    customer_name.text = String(customer.get("name", "客人"))
    customer_info.text = "身份：%s  ·  预算约 %d 灵石  ·  耐心 %d  ·  需求 %d 件" % [
        String(customer.get("identity", "")),
        int(customer.get("budget", 0)),
        int(customer.get("patience_left", 0)),
        int(customer.get("want_count", 1)),
    ]
    customer_need.text = "「%s」" % String(customer.get("want_line", ""))


func refresh_basket(items: Array, limit: int) -> void:
    for child in _basket_list.get_children():
        child.queue_free()
    if items.is_empty():
        basket_title.text = "柜台篮子：空 —— 点右侧货品加进来"
        basket_total.text = ""
        return

    basket_title.text = "柜台篮子 · %d / %d 件" % [items.size(), limit]
    for index in items.size():
        var item: Dictionary = items[index]
        var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var icon := GameArt.goods_icon_texture(
            String(goods.get("category", "")), String(goods.get("rarity", "common")),
        )
        row.add_child(UITheme.art_box(icon, Vector2(26, 26)))
        var name_label := UITheme.label("%s  ×1" % String(goods.get("name", item.get("id", ""))), 14, UITheme.C_TEXT)
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(name_label)
        var remove := UITheme.button("×", UITheme.C_PANEL_2)
        remove.custom_minimum_size = Vector2(36, 28)
        remove.pressed.connect(func(): remove_basket.emit(index))
        row.add_child(remove)
        _basket_list.add_child(row)

    var market_total := Trade.basket_total_at_market(items, GameState.day, GameState.seed_value)
    basket_total.text = "按市价 %d 灵石" % market_total


func show_peddler_guest(peddler: Dictionary) -> void:
    customer_name.text = String(peddler.get("name", "行商"))
    customer_info.text = "行商 · 袖里货 · 可买 / 砍价 / 换货"
    customer_need.text = "「%s」" % String(peddler.get("greet", ""))


func refresh_peddler(peddler: Dictionary, appraised: Dictionary) -> void:
    for child in _peddler_list.get_children():
        child.queue_free()
    if peddler.is_empty():
        peddler_title.visible = false
        _barter_row.visible = false
        return

    peddler_title.visible = true
    peddler_title.text = "行商的货 · %s" % String(peddler.get("name", "行商"))
    _rebuild_barter_options(peddler)

    var items: Array = peddler.get("items", [])
    if items.is_empty():
        peddler_title.text = "行商的袖子空了。"
        _barter_row.visible = false
        return

    for index in items.size():
        var item: Dictionary = items[index]
        var goods: Dictionary = Data.get_goods(String(item.get("goodsId", "")))
        var note := ""
        if appraised.has(index):
            var authenticity := String(item.get("authenticity", "genuine"))
            if authenticity == "fake":
                note = "（赝品）"
            elif authenticity == "stolen":
                note = "（来路可疑）"
            else:
                note = "（真品）"

        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 6)
        var title := UITheme.label("%s — %d 灵石%s" % [
            String(goods.get("name", item.get("goodsId", ""))), int(item.get("price", 0)), note,
        ], 14, UITheme.C_TEXT)
        title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(title)

        if not appraised.has(index):
            var appraise := UITheme.button("验", UITheme.C_PANEL_2)
            appraise.custom_minimum_size = Vector2(34, 28)
            appraise.pressed.connect(func(): peddler_appraise.emit(index))
            row.add_child(appraise)

        if not bool(item.get("haggleTried", false)):
            var haggle := UITheme.button("砍", UITheme.C_PANEL_2)
            haggle.custom_minimum_size = Vector2(34, 28)
            haggle.pressed.connect(func(): peddler_haggle.emit(index))
            row.add_child(haggle)

        var buy := UITheme.button("买", UITheme.C_GOLD)
        buy.custom_minimum_size = Vector2(34, 28)
        buy.pressed.connect(func(): peddler_buy.emit(index))
        row.add_child(buy)
        _peddler_list.add_child(row)


func _rebuild_barter_options(peddler: Dictionary) -> void:
    _barter_ids = []
    _barter_select.clear()
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        var item: Dictionary = Data.get_goods(key)
        if not Economy.is_available(GameState, item):
            continue
        if GameState.stock_of(key) <= 0:
            continue
        _barter_select.add_item(String(item.get("name", key)))
        _barter_ids.append(key)
    _barter_row.visible = bool(peddler.get("barter", true)) and not _barter_ids.is_empty()


func _on_barter_pressed() -> void:
    if _barter_ids.is_empty():
        return
    var selected := _barter_select.get_selected()
    if selected < 0 or selected >= _barter_ids.size():
        return
    barter_requested.emit(String(_barter_ids[selected]))


func set_dialogue(text: String) -> void:
    dialogue.text = text


func set_hint(text: String) -> void:
    hint.text = text