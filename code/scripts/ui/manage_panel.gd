class_name ManagePanel
extends Control
## 店铺管理浮层：店员 / 炼丹房 / 炼器房 / 道途 / 宗门 / 拍卖 / 地图。
## 每个标签按需构建，数据驱动；炼丹/炼器各自独立成页。

const AchievementsSystem = preload("res://scripts/systems/achievements.gd")
const DailySystem = preload("res://scripts/systems/daily_tasks.gd")
const DecorationSystem = preload("res://scripts/systems/decorations.gd")

signal close_pressed
signal hire_requested(employee_id: String)
signal fire_requested(employee_id: String)
signal train_requested(employee_id: String)
signal daily_claim_requested(task_id: String)
signal decoration_buy_requested(decoration_id: String)
signal build_requested(building_id: String)
signal assign_requested(employee_id: String, building_id: String)
signal unassign_requested(building_id: String)
signal craft_requested(recipe_id: String)
signal faction_pick_requested
signal sect_switch_requested(sect_id: String)
signal sect_support_requested
signal sect_pay_requested
signal auction_bid_requested(index: int)
signal commission_accept_requested(uid: String)
signal commission_deliver_requested(uid: String)
signal consign_requested(goods_id: String, factor: float)
signal withdraw_requested(uid: String)
signal travel_requested(region_id: String)
signal insight_requested
signal insight_allocate_requested(insight_id: String)

var _tab := "employees"
var _body: VBoxContainer
var _tabs: Dictionary = {}
var _consign_select: OptionButton
var _consign_factor: OptionButton
var _consign_ids: Array = []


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
    _add_tab(tab_row, "alchemy", "炼丹房")
    _add_tab(tab_row, "forge", "炼器房")
    _add_tab(tab_row, "faction", "道途")
    _add_tab(tab_row, "sect", "宗门")
    _add_tab(tab_row, "auction", "拍卖")
    _add_tab(tab_row, "map", "地图")
    _add_tab(tab_row, "achievements", "成就")
    _add_tab(tab_row, "daily", "任务")
    _add_tab(tab_row, "decor", "装修")
    _add_tab(tab_row, "insight", "参悟")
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
    btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    btn.add_theme_font_size_override("font_size", 13)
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
        "alchemy":
            _build_building("alchemy")
        "forge":
            _build_building("forge")
        "faction":
            _build_faction()
        "sect":
            _build_sect()
        "auction":
            _build_auction()
        "map":
            _build_map()
        "achievements":
            _build_achievements()
        "daily":
            _build_daily()
        "decor":
            _build_decor()
        "insight":
            _build_insight()
        _:
            _placeholder("")
    var spacer := Control.new()
    spacer.custom_minimum_size = Vector2(0, 10)
    _body.add_child(spacer)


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


func _trait_names(raw) -> String:
    var names: Array = []
    for item in (raw if raw is Array else []):
        if item is Dictionary:
            var name := String((item as Dictionary).get("name", (item as Dictionary).get("id", "")))
            if not name.is_empty():
                names.append(name)
            continue
        var wanted := String(item)
        for trait_def in Data.employee_traits:
            if trait_def is Dictionary and String((trait_def as Dictionary).get("id", "")) == wanted:
                var found := String((trait_def as Dictionary).get("name", wanted))
                if not names.has(found):
                    names.append(found)
                break
    return "、".join(names)


func _build_employees() -> void:
    _body.add_child(UITheme.label("当前雇员 · 槽位 %d / %d · 可招修为 ≤ %s" % [
        GameState.employees.size(), GameState.employee_slots(),
        Rules.realm_name_at(GameState.employee_realm_cap()),
    ], 16, UITheme.C_GOLD))
    if GameState.employees.is_empty():
        _body.add_child(UITheme.label("还没有雇员。", 14, UITheme.C_MUTED))
    else:
        for employee in GameState.employees:
            if not (employee is Dictionary):
                continue
            var row := HBoxContainer.new()
            row.add_theme_constant_override("separation", 8)
            var role := String(employee.get("role", "clerk"))
            row.add_child(UITheme.art_box(
                GameArt.portrait_texture(GameArt.cast_for_role(role), "happy"), Vector2(34, 46),
            ))
            var traits := _trait_names(employee.get("traits", []))
            var level_info := Employees.level_info(employee, Data.employee_levels)
            var exp_text := "Lv.%d %d/%d" % [
                int(level_info.get("level", 1)), int(level_info.get("exp", 0)), int(level_info.get("nextExp", 0)),
            ]
            if level_info.get("nextExp", null) == null:
                exp_text = "Lv.%d 满级" % int(level_info.get("level", 1))
            var info := UITheme.label("%s · %s · %s · %s · 炼制 %d · 售卖 %d · 日薪 %d · 欠薪 %d 天%s" % [
                String(employee.get("name", "雇员")),
                _role_label(role),
                exp_text,
                Rules.realm_name_at(int(employee.get("realm_index", 0))),
                int(employee.get("craft", 0)),
                int(employee.get("sales", 0)),
                int(employee.get("wage", 0)),
                int(employee.get("unpaidDays", 0)),
                (" · " + traits) if not traits.is_empty() else "",
            ], 14, UITheme.C_TEXT)
            info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            row.add_child(info)
            var train_cost := Employees.train_cost(employee, Data.employee_levels)
            var train_stat := Employees.train_stat(employee)
            var at_cap := not train_stat.is_empty() and int(employee.get(train_stat, 0)) >= int(level_info.get("attrCap", 5))
            var train := UITheme.button("培养 %d" % train_cost, UITheme.C_JADE)
            train.custom_minimum_size = Vector2(80, 30)
            train.disabled = bool(employee.get("trainedToday", false)) or at_cap or GameState.money < train_cost
            var train_tip := "培养 +1 主属性 / +10 经验"
            if bool(employee.get("trainedToday", false)):
                train_tip = "今天已经培养过了"
            elif at_cap:
                train_tip = "当前等级最多练到 %d" % int(level_info.get("attrCap", 5))
            elif GameState.money < train_cost:
                train_tip = "灵石不足"
            train.tooltip_text = train_tip
            train.pressed.connect(func(): train_requested.emit(String(employee.get("id", ""))))
            row.add_child(train)
            var fire := UITheme.button("解雇", UITheme.C_RED_BTN)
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
    candidates.sort_custom(func(a, b): return int(a.get("realm_index", 0)) < int(b.get("realm_index", 0)))

    if candidates.is_empty():
        _body.add_child(UITheme.label("当前等级没有新的雇员可招。", 14, UITheme.C_MUTED))
        return
    for template in candidates:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var role := String(template.get("role", "clerk"))
        row.add_child(UITheme.art_box(
            GameArt.portrait_texture(GameArt.cast_for_role(role), "thinking"), Vector2(34, 46),
        ))
        var traits := _trait_names(template.get("traits", []))
        var info := UITheme.label("%s · %s · %s · 炼制 %d · 售卖 %d · 日薪 %d · 招聘 %d%s" % [
            String(template.get("name", "雇员")),
            _role_label(role),
            Rules.realm_name_at(int(template.get("realm_index", 0))),
            int(template.get("craft", 0)),
            int(template.get("sales", 0)),
            int(template.get("wage", 0)),
            int(template.get("hire_cost", 0)),
            (" · " + traits) if not traits.is_empty() else "",
        ], 14, UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var hire := UITheme.button("招聘", UITheme.C_JADE)
        hire.custom_minimum_size = Vector2(64, 30)
        var realm_ok := int(template.get("realm_index", 0)) <= GameState.employee_realm_cap()
        hire.disabled = GameState.employees.size() >= GameState.employee_slots() \
            or GameState.money < int(template.get("hire_cost", 0)) \
            or not realm_ok
        hire.tooltip_text = "" if realm_ok else "当前铺子最多可招%s" % Rules.realm_name_at(GameState.employee_realm_cap())
        hire.pressed.connect(func(): hire_requested.emit(String(template.get("id", ""))))
        row.add_child(hire)
        _body.add_child(row)


func _build_building(building_id: String) -> void:
    var def := Data.get_building(building_id)
    if def.is_empty():
        _placeholder("建筑数据缺失：%s" % building_id)
        return
    var building: Dictionary = GameState.production.get(building_id, {})
    var level := int(building.get("level", 0))
    var slots := Crafting.building_slots(GameState, building_id, Data.buildings)
    var used := Crafting.slots_used(GameState, building_id)
    var building_name := String(def.get("name", building_id))
    _body.add_child(UITheme.label("%s Lv.%d · 生产槽 %d/%d" % [
        building_name, level, used, slots,
    ], 18, UITheme.C_GOLD))

    var next := Crafting.next_building_level(GameState, building_id, Data.buildings)
    if next.is_empty():
        _body.add_child(UITheme.label("已是最高等级。", 13, UITheme.C_MUTED))
    else:
        var next_level := int(next.get("level", 0))
        var cost := int(next.get("cost", 0))
        var need_shop := int(next.get("shop_level", 1))
        var shop_ok := int(GameState.shop_level) >= need_shop
        var money_ok := GameState.money >= cost
        var verb := "建造" if level <= 0 else "升级"
        var build_btn := UITheme.button("%s到 Lv.%d（%d）" % [verb, next_level, cost], UITheme.C_JADE)
        build_btn.custom_minimum_size = Vector2(220, 30)
        build_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        build_btn.disabled = not shop_ok or not money_ok
        if not shop_ok:
            build_btn.tooltip_text = "需铺子 Lv.%d" % need_shop
        elif not money_ok:
            build_btn.tooltip_text = "灵石不足：需 %d，现有 %d" % [cost, GameState.money]
        else:
            build_btn.tooltip_text = "建造/升级"
        build_btn.pressed.connect(func(): build_requested.emit(building_id))
        _body.add_child(build_btn)

        if not shop_ok:
            _body.add_child(UITheme.label("需铺子 Lv.%d" % need_shop, 13, UITheme.C_MUTED))
        elif not money_ok:
            _body.add_child(UITheme.label(
                "灵石不足：需 %d，现有 %d" % [cost, GameState.money], 13, UITheme.C_MUTED,
            ))
        else:
            var unlock_names: Array = []
            for recipe in _recipes_for(building_id, next_level):
                unlock_names.append(String(recipe.get("name", recipe.get("id", ""))))
            if unlock_names.is_empty():
                _body.add_child(UITheme.label("下一级：+1 生产槽", 13, UITheme.C_MUTED))
            else:
                _body.add_child(UITheme.label(
                    "下一级解锁：%s" % "、".join(unlock_names), 13, UITheme.C_MUTED,
                ))

    var assigned := Crafting.craft_employee(GameState, building_id)
    if not assigned.is_empty():
        _body.add_child(UITheme.label("派驻：%s（炼制 %d）" % [
            String(assigned.get("name", "")), int(assigned.get("craft", 0)),
        ], 13, UITheme.C_JADE))
        var unassign := UITheme.button("撤下", UITheme.C_PANEL_2)
        unassign.custom_minimum_size = Vector2(80, 28)
        unassign.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        unassign.pressed.connect(func(): unassign_requested.emit(building_id))
        _body.add_child(unassign)

    if level > 0:
        for employee in GameState.employees:
            if not (employee is Dictionary):
                continue
            if String(employee.get("role", "")) != String(def.get("role", "")):
                continue
            if String(employee.get("id", "")) == String(assigned.get("id", "")):
                continue
            var assign := UITheme.button("派驻 %s" % String(employee.get("name", "雇员")), UITheme.C_PANEL_2)
            assign.custom_minimum_size = Vector2(180, 28)
            assign.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
            assign.pressed.connect(func(): assign_requested.emit(String(employee.get("id", "")), building_id))
            _body.add_child(assign)

    _body.add_child(UITheme.separator())
    _body.add_child(UITheme.label("配方", 15, UITheme.C_GOLD))
    for recipe in _recipes_for(building_id):
        var recipe_level := int(recipe.get("level", 1))
        var locked := recipe_level > level
        var inputs: Dictionary = recipe.get("inputs", {})
        var parts: Array = []
        for goods_id in inputs.keys():
            var goods := Data.get_goods(String(goods_id))
            parts.append("%s×%d" % [String(goods.get("name", goods_id)), int(inputs[goods_id])])
        var check := Crafting.can_start_recipe(GameState, recipe, Data.goods.values(), Data.buildings)
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var prefix := ""
        if locked:
            prefix = "【需 Lv.%d】" % recipe_level
        var info := UITheme.label("%s%s ×%d · %s · 成功 %d%% · %d 天 · 工钱 %d" % [
            prefix, String(recipe.get("name", recipe.get("id", ""))), int(recipe.get("output_count", 1)),
            "、".join(parts),
            int(round(Crafting.success_chance(recipe, assigned, building_id) * 100.0)),
            int(recipe.get("days", 1)), int(recipe.get("wage", 0)),
        ], 13, UITheme.C_MUTED if locked else UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var start_text := "开工"
        if locked:
            start_text = "需 Lv.%d" % recipe_level
        var start := UITheme.button(start_text, UITheme.C_GOLD)
        start.custom_minimum_size = Vector2(72, 28)
        start.disabled = locked or not bool(check.get("ok", false))
        if locked:
            start.tooltip_text = "需%s Lv.%d" % [building_name, recipe_level]
        else:
            start.tooltip_text = String(check.get("reason", ""))
        start.pressed.connect(func(): craft_requested.emit(String(recipe.get("id", ""))))
        row.add_child(start)
        _body.add_child(row)

    var queue: Array = building.get("queue", [])
    if not queue.is_empty():
        var jobs: Array = []
        for job in queue:
            var recipe := Data.get_recipe(String(job.get("recipeId", "")))
            jobs.append("%s（%d 天）" % [
                String(recipe.get("name", "未知")), int(job.get("daysLeft", 0)),
            ])
        _body.add_child(UITheme.label("在制：%s" % "、".join(jobs), 13, UITheme.C_MUTED))


func _recipes_for(building_id: String, exact_level: int = -1) -> Array:
    var result: Array = []
    for recipe in Data.recipes:
        if not (recipe is Dictionary):
            continue
        if String((recipe as Dictionary).get("building", "")) != building_id:
            continue
        if exact_level >= 0 and int((recipe as Dictionary).get("level", 1)) != exact_level:
            continue
        # 势力专属配方只在本道途展示（M13-4-2）。
        if not Economy.recipe_allowed(GameState, recipe):
            continue
        result.append(recipe)
    return result


func _build_faction() -> void:
    var info := Data.get_faction(GameState.faction_id())
    if info.is_empty():
        _body.add_child(UITheme.label("还没有选择道途；选择后店主形象与专属货品才会生效。", 15, UITheme.C_TEXT))
        var pick_btn := UITheme.button("补选道途", UITheme.C_GOLD)
        pick_btn.custom_minimum_size = Vector2(0, 38)
        pick_btn.pressed.connect(func(): faction_pick_requested.emit())
        _body.add_child(pick_btn)
        return

    var card := HBoxContainer.new()
    card.add_theme_constant_override("separation", 12)
    card.add_child(UITheme.art_box(
        GameArt.portrait_texture(String(info.get("owner_cast", "owner")), "happy"), Vector2(96, 120),
    ))
    var body := VBoxContainer.new()
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 4)
    body.add_child(UITheme.label(String(info.get("name", info.get("id", ""))), 20, UITheme.C_GOLD))
    var desc := UITheme.label(String(info.get("desc", "")), 13, UITheme.C_MUTED)
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.add_child(desc)
    card.add_child(body)
    _body.add_child(card)
    _body.add_child(UITheme.label("道途决定店主形象与专属货品；当前版本选择后不可更改。", 13, UITheme.C_MUTED))
    _body.add_child(UITheme.separator())

    _body.add_child(UITheme.label("专属货品", 16, UITheme.C_GOLD))
    var goods := Data.faction_goods_for(GameState.faction_id())
    if goods.is_empty():
        _body.add_child(UITheme.label("暂无专属货品。", 13, UITheme.C_MUTED))
        return
    for item in goods:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        row.add_child(UITheme.art_box(GameArt.goods_icon_texture(
            String(item.get("category", "")), String(item.get("rarity", "common")),
        ), Vector2(28, 28)))
        var label := UITheme.label("%s · Lv.%d · 约 %d 灵石" % [
            String(item.get("name", item.get("id", ""))),
            int(item.get("unlock_level", 1)),
            int(item.get("base_price", 0)),
        ], 14, UITheme.C_TEXT)
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(label)
        _body.add_child(row)
    _body.add_child(UITheme.separator())


func _build_sect() -> void:
    var preview := Sect.tax_preview(GameState, Data.sects)
    var info: Dictionary = preview.get("sect", {})
    _body.add_child(UITheme.label("%s · 好感 %d · 欠税 %d（连续 %d 月）" % [
        String(info.get("name", "宗门")), int(GameState.sect.get("favor", 0)),
        int(GameState.sect.get("debt", 0)), int(GameState.sect.get("debtMonths", 0)),
    ], 16, UITheme.C_GOLD))
    _body.add_child(UITheme.label(String(info.get("desc", "")), 13, UITheme.C_MUTED))
    var tax_text := "修为豁免，本期不缴税。"
    if not bool(preview.get("exempt", false)):
        tax_text = "本期税 %d 灵石 · 欠税 %d · 距下次缴税 %d 天" % [
            int(preview.get("tax", 0)), int(preview.get("debt", 0)), int(preview.get("daysLeft", 0)),
        ]
    _body.add_child(UITheme.label(tax_text, 14, UITheme.C_TEXT))

    var offer = GameState.sect.get("supportOffer", null)
    if offer is Dictionary and String(offer.get("goodsId", "")) != "":
        var goods := Data.get_goods(String(offer.get("goodsId", "")))
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var label := UITheme.label("宗门供货：%s · %d 灵石（七折）" % [
            String(goods.get("name", offer.get("goodsId", ""))), int(offer.get("price", 0)),
        ], 14, UITheme.C_JADE)
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(label)
        var buy := UITheme.button("买", UITheme.C_GOLD)
        buy.custom_minimum_size = Vector2(52, 28)
        buy.pressed.connect(func(): sect_support_requested.emit())
        row.add_child(buy)
        _body.add_child(row)
    elif bool(preview.get("supportLocked", false)):
        _body.add_child(UITheme.label("欠税未清，宗门支持已停。", 13, UITheme.C_RED))

    if int(GameState.sect.get("debt", 0)) > 0:
        var pay := UITheme.button("补缴欠税", UITheme.C_JADE)
        pay.custom_minimum_size = Vector2(160, 30)
        pay.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
        pay.pressed.connect(func(): sect_pay_requested.emit())
        _body.add_child(pay)

    _body.add_child(UITheme.separator())
    _body.add_child(UITheme.label("改投宗门（一次，500 灵石）", 15, UITheme.C_GOLD))
    for sect in Data.sects:
        if not (sect is Dictionary):
            continue
        if String(sect.get("id", "")) == String(GameState.sect.get("id", "")):
            continue
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var label := UITheme.label("%s · 税率 %d%% · 护店 %d%%" % [
            String(sect.get("name", "宗门")),
            int(round(float(sect.get("tax_rate", 0.0)) * 100.0)),
            int(round(float(sect.get("protect", 0.0)) * 100.0)),
        ], 14, UITheme.C_TEXT)
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(label)
        var switch_btn := UITheme.button("改投", UITheme.C_PANEL_2)
        switch_btn.custom_minimum_size = Vector2(58, 28)
        switch_btn.disabled = bool(GameState.sect.get("switched", false)) or int(GameState.shop_level) < 2 or GameState.money < int(Rules.RULES["sectSwitchCost"])
        switch_btn.pressed.connect(func(): sect_switch_requested.emit(String(sect.get("id", ""))))
        row.add_child(switch_btn)
        _body.add_child(row)


func _goods_names(need: Dictionary) -> String:
    var parts: Array = []
    for goods_id in need.keys():
        var goods := Data.get_goods(String(goods_id))
        parts.append("%s×%d" % [String(goods.get("name", goods_id)), int(need[goods_id])])
    return "、".join(parts)


func _build_auction() -> void:
    if int(GameState.shop_level) < int(Rules.RULES["auctionUnlockLevel"]):
        _body.add_child(UITheme.label("拍卖行需铺子 Lv.4 解锁。", 14, UITheme.C_MUTED))
        _body.add_child(UITheme.separator())
    else:
        _body.add_child(UITheme.label("拍卖行 · 下一场第 %d 天" % int(GameState.auction.get("nextDay", 30)), 16, UITheme.C_GOLD))
        var lots: Array = GameState.auction.get("lots", [])
        if lots.is_empty():
            _body.add_child(UITheme.label("本场还没有拍品。", 13, UITheme.C_MUTED))
        for index in lots.size():
            var lot: Dictionary = lots[index]
            var goods := Data.get_goods(String(lot.get("goodsId", "")))
            var status := String(lot.get("status", "open"))
            var status_text := "竞拍中"
            if status == "won":
                status_text = "已拍得"
            elif status == "lost":
                status_text = "已流拍"
            var row := HBoxContainer.new()
            row.add_theme_constant_override("separation", 8)
            var info := UITheme.label("%s · 当前 %d 灵石 · 剩 %d 轮 · %s" % [
                String(goods.get("name", lot.get("goodsId", ""))),
                int(lot.get("currentBid", 0)), int(lot.get("roundsLeft", 0)), status_text,
            ], 13, UITheme.C_TEXT)
            info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            row.add_child(info)
            var bid_btn := UITheme.button("出价", UITheme.C_GOLD)
            bid_btn.custom_minimum_size = Vector2(58, 28)
            bid_btn.disabled = status != "open"
            bid_btn.pressed.connect(func(): auction_bid_requested.emit(index))
            row.add_child(bid_btn)
            _body.add_child(row)
        _body.add_child(UITheme.separator())

    _body.add_child(UITheme.label("宗门委托", 16, UITheme.C_GOLD))
    var available: Array = GameState.commissions.get("available", [])
    if available.is_empty():
        _body.add_child(UITheme.label("暂无新委托。", 13, UITheme.C_MUTED))
    for offer in available:
        if not (offer is Dictionary):
            continue
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var info := UITheme.label("%s · %s · %d 天 · 报酬 %d" % [
            String(offer.get("title", "")), _goods_names(offer.get("need", {})),
            int(offer.get("daysLeft", 0)), int(offer.get("reward", 0)),
        ], 13, UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var accept := UITheme.button("接取", UITheme.C_JADE)
        accept.custom_minimum_size = Vector2(58, 28)
        accept.pressed.connect(func(): commission_accept_requested.emit(String(offer.get("uid", ""))))
        row.add_child(accept)
        _body.add_child(row)

    var active: Array = GameState.commissions.get("active", [])
    if not active.is_empty():
        _body.add_child(UITheme.label("进行中", 14, UITheme.C_JADE))
    for offer in active:
        if not (offer is Dictionary):
            continue
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var info := UITheme.label("%s · %s · 剩 %d 天" % [
            String(offer.get("title", "")), _goods_names(offer.get("need", {})),
            int(offer.get("daysLeft", 0)),
        ], 13, UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var deliver := UITheme.button("交付", UITheme.C_GOLD)
        deliver.custom_minimum_size = Vector2(58, 28)
        deliver.pressed.connect(func(): commission_deliver_requested.emit(String(offer.get("uid", ""))))
        row.add_child(deliver)
        _body.add_child(row)
    _body.add_child(UITheme.separator())

    _body.add_child(UITheme.label("寄卖 · %d / %d" % [
        GameState.consignments.size(), int(Rules.RULES["consignmentMax"]),
    ], 16, UITheme.C_GOLD))
    for entry in GameState.consignments:
        if not (entry is Dictionary):
            continue
        var goods := Data.get_goods(String(entry.get("goodsId", "")))
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var info := UITheme.label("%s · %d 灵石 · 剩 %d 天" % [
            String(goods.get("name", entry.get("goodsId", ""))),
            int(entry.get("price", 0)), int(entry.get("daysLeft", 0)),
        ], 13, UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var withdraw := UITheme.button("撤回", UITheme.C_PANEL_2)
        withdraw.custom_minimum_size = Vector2(58, 28)
        withdraw.pressed.connect(func(): withdraw_requested.emit(String(entry.get("uid", ""))))
        row.add_child(withdraw)
        _body.add_child(row)

    var consign_row := HBoxContainer.new()
    consign_row.add_theme_constant_override("separation", 6)
    _consign_select = OptionButton.new()
    _consign_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _consign_ids = []
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        var goods := Data.get_goods(key)
        if not Economy.is_available(GameState, goods):
            continue
        if GameState.stock_of(key) <= 0:
            continue
        _consign_select.add_item(String(goods.get("name", key)))
        _consign_ids.append(key)
    consign_row.add_child(_consign_select)
    _consign_factor = OptionButton.new()
    _consign_factor.add_item("市价")
    _consign_factor.add_item("九折")
    _consign_factor.add_item("加价20%")
    consign_row.add_child(_consign_factor)
    var consign := UITheme.button("寄卖", UITheme.C_JADE)
    consign.custom_minimum_size = Vector2(58, 28)
    consign.disabled = _consign_ids.is_empty() or GameState.consignments.size() >= int(Rules.RULES["consignmentMax"])
    consign.pressed.connect(_on_consign_clicked)
    consign_row.add_child(consign)
    _body.add_child(consign_row)


func _on_consign_clicked() -> void:
    if _consign_select == null or _consign_ids.is_empty():
        return
    var selected := _consign_select.get_selected()
    if selected < 0 or selected >= _consign_ids.size():
        return
    var factors: Array = [1.0, 0.9, 1.2]
    var factor: float = factors[clampi(_consign_factor.get_selected(), 0, 2)]
    consign_requested.emit(String(_consign_ids[selected]), factor)


func _build_map() -> void:
    var current := Regions.info(GameState, Data.regions)
    _body.add_child(UITheme.label("当前：%s · 日租 %d · 税×%.2f · 风险×%.2f · 客流×%.2f" % [
        String(current.get("name", "落霞坊市")), int(GameState.region.get("rent", 0)),
        float(GameState.region.get("taxModifier", 1.0)),
        float(GameState.region.get("risk", 1.0)),
        float(GameState.region.get("customerModifier", 1.0)),
    ], 15, UITheme.C_GOLD))
    _body.add_child(UITheme.separator())

    for region in Data.regions:
        if not (region is Dictionary):
            continue
        var region_id := String(region.get("id", ""))
        var is_current := region_id == String(GameState.region.get("current", ""))
        var locked := Regions.lock_reason(GameState, region)
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var info := UITheme.label("%s · 租 %d · 税×%.2f · 风险×%.2f · 客流×%.2f%s" % [
            String(region.get("name", region_id)), int(region.get("rent", 0)),
            float(region.get("tax_modifier", 1.0)), float(region.get("risk", 1.0)),
            float(region.get("customer_modifier", 1.0)),
            "（当前）" if is_current else "",
        ], 13, UITheme.C_TEXT)
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(info)
        var btn := UITheme.button(
            "当前" if is_current else "迁店 %d" % int(region.get("travel_cost", 0)),
            UITheme.C_PANEL_2 if is_current else UITheme.C_JADE,
        )
        btn.custom_minimum_size = Vector2(90, 28)
        btn.disabled = is_current or locked != "" or GameState.money < int(region.get("travel_cost", 0))
        btn.tooltip_text = locked
        btn.pressed.connect(func(): travel_requested.emit(region_id))
        row.add_child(btn)
        _body.add_child(row)
        var desc := UITheme.label(String(region.get("desc", "")), 12, UITheme.C_MUTED)
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _body.add_child(desc)


func _build_achievements() -> void:
    var info := AchievementsSystem.status(GameState, Data.achievements)
    _body.add_child(UITheme.label("成就 %d / %d" % [
        int(info.get("unlockedCount", 0)), int(info.get("total", 0)),
    ], 16, UITheme.C_GOLD))
    var milestone_texts: Array = []
    for item in AchievementsSystem.milestone_status(GameState, Data.achievement_milestones):
        if not (item is Dictionary):
            continue
        var state_text := "已领" if bool((item as Dictionary).get("claimed", false)) else ("可领" if bool((item as Dictionary).get("reached", false)) else "未达")
        milestone_texts.append("%d 项 %s +%d" % [
            int((item as Dictionary).get("count", 0)), state_text, int((item as Dictionary).get("money", 0)),
        ])
    _body.add_child(UITheme.label("阶段奖励：%s" % " · ".join(milestone_texts), 12, UITheme.C_MUTED))
    for category in info.get("categories", []):
        _body.add_child(UITheme.label(String(category), 15, UITheme.C_JADE))
        for raw in info.get("list", []):
            if not (raw is Dictionary):
                continue
            var item: Dictionary = raw
            if String(item.get("category", "")) != String(category):
                continue
            var unlocked := bool(item.get("unlocked", false))
            var hidden := bool(item.get("hidden", false))
            var card := UITheme.make_panel(
                UITheme.C_PANEL_2, UITheme.C_GOLD if unlocked else UITheme.C_LINE)
            var col := VBoxContainer.new()
            col.add_theme_constant_override("separation", 4)
            card.add_child(col)
            var title := String(item.get("name", ""))
            var desc := String(item.get("desc", ""))
            if hidden and not unlocked:
                title = "？？？"
                desc = "达成后揭晓"
            col.add_child(UITheme.label(title, 14, UITheme.C_TEXT if not unlocked else UITheme.C_GOLD))
            var desc_label := UITheme.label(desc, 12, UITheme.C_MUTED)
            desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
            col.add_child(desc_label)
            col.add_child(UITheme.label("%d / %d" % [
                mini(int(item.get("current", 0)), int(item.get("target", 1))),
                int(item.get("target", 1)),
            ], 12, UITheme.C_TEXT))
            var bar := ProgressBar.new()
            bar.min_value = 0
            bar.max_value = 100
            bar.value = 100 if unlocked else int(item.get("percent", 0))
            bar.show_percentage = false
            bar.custom_minimum_size = Vector2(0, 8)
            col.add_child(bar)
            if unlocked:
                col.add_child(UITheme.label("已解锁 · 第 %d 天" % int(item.get("day", 0)), 11, UITheme.C_GOLD))
            _body.add_child(card)


func _build_daily() -> void:
    var info := DailySystem.status(GameState, Data.daily_tasks)
    _body.add_child(UITheme.label("第 %d 天任务 · 已领取 %d / %d" % [
        int(info.get("day", 1)), int(info.get("claimedCount", 0)), (info.get("tasks", []) as Array).size(),
    ], 16, UITheme.C_GOLD))
    for raw in info.get("tasks", []):
        if not (raw is Dictionary):
            continue
        var task: Dictionary = raw
        var card := UITheme.make_panel(
            UITheme.C_PANEL_2, UITheme.C_GOLD if bool(task.get("claimed", false)) else UITheme.C_LINE)
        var col := VBoxContainer.new()
        col.add_theme_constant_override("separation", 4)
        card.add_child(col)
        col.add_child(UITheme.label(String(task.get("name", "")), 14, UITheme.C_TEXT))
        var desc := UITheme.label(String(task.get("desc", "")), 12, UITheme.C_MUTED)
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        col.add_child(desc)
        col.add_child(UITheme.label("%d / %d · 奖励 %d 灵石" % [
            mini(int(task.get("current", 0)), int(task.get("target", 1))),
            int(task.get("target", 1)), int(task.get("reward", 0)),
        ], 12, UITheme.C_TEXT))
        var bar := ProgressBar.new()
        bar.min_value = 0
        bar.max_value = 100
        bar.value = 100 if bool(task.get("claimed", false)) else int(task.get("percent", 0))
        bar.show_percentage = false
        bar.custom_minimum_size = Vector2(0, 8)
        col.add_child(bar)
        var claim := UITheme.button(
            "已领取" if bool(task.get("claimed", false)) else "领取 %d" % int(task.get("reward", 0)),
            UITheme.C_GOLD,
        )
        claim.custom_minimum_size = Vector2(0, 32)
        claim.disabled = bool(task.get("claimed", false)) or int(task.get("current", 0)) < int(task.get("target", 1))
        claim.pressed.connect(func(): daily_claim_requested.emit(String(task.get("id", ""))))
        col.add_child(claim)
        _body.add_child(card)


func _build_insight() -> void:
    # 参悟页：元婴中期封顶后用富余修为换悟性点（M14-2）。
    var max_index := Rules.REALMS.size() - 1
    var at_cap := int(GameState.realm_index) >= max_index
    var info := InsightSystem.status(GameState, Data.insights)

    _body.add_child(UITheme.label("参悟", 18, UITheme.C_GOLD))
    if not at_cap:
        var hint := UITheme.label(
            "修为封顶（%s）之后，多余的修为可在此参悟，换取永久悟性。" % Rules.realm_name_at(max_index),
            14, UITheme.C_MUTED,
        )
        hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _body.add_child(hint)
        return

    _body.add_child(UITheme.label("可用悟性 %d · 累计 %d · 每次参悟消耗修为 %d" % [
        int(info.get("points", 0)), int(info.get("total", 0)), InsightSystem.COST,
    ], 14, UITheme.C_TEXT))
    _body.add_child(UITheme.label("当前修为 %d" % GameState.cultivation, 13, UITheme.C_MUTED))

    var insight_btn := UITheme.button("参悟（-%d 修为）" % InsightSystem.COST, UITheme.C_GOLD)
    insight_btn.custom_minimum_size = Vector2(0, 36)
    var can := GameState.can_insight()
    insight_btn.disabled = not bool(can.get("ok", false))
    if not bool(can.get("ok", false)):
        insight_btn.text = String(can.get("reason", "不可参悟"))
    insight_btn.pressed.connect(func(): insight_requested.emit())
    _body.add_child(insight_btn)

    _body.add_child(UITheme.separator())
    for raw in info.get("items", []):
        if not (raw is Dictionary):
            continue
        var item: Dictionary = raw
        var card := UITheme.make_panel(UITheme.C_PANEL_2, UITheme.C_LINE)
        var col := VBoxContainer.new()
        col.add_theme_constant_override("separation", 4)
        card.add_child(col)
        col.add_child(UITheme.label("%s  %d / %d" % [
            String(item.get("name", "")), int(item.get("used", 0)), int(item.get("max", 0)),
        ], 14, UITheme.C_TEXT))
        var desc := UITheme.label(String(item.get("desc", "")), 12, UITheme.C_MUTED)
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        col.add_child(desc)
        var add_btn := UITheme.button("+1", UITheme.C_JADE)
        add_btn.custom_minimum_size = Vector2(0, 30)
        var iid := String(item.get("id", ""))
        add_btn.disabled = int(info.get("points", 0)) <= 0 or int(item.get("used", 0)) >= int(item.get("max", 0))
        add_btn.pressed.connect(func(): insight_allocate_requested.emit(iid))
        col.add_child(add_btn)
        _body.add_child(card)


func _build_decor() -> void:
    var info := DecorationSystem.summary(GameState, Data.decorations)
    _body.add_child(UITheme.label("装修 %d / %d · 预算 +%d%% · 客流 +%d · 耐心 +%d · 声望 +%d" % [
        int(info.get("ownedCount", 0)), (info.get("list", []) as Array).size(),
        int(round(float(info.get("budgetBonus", 0.0)) * 100.0)),
        int(info.get("customerBonus", 0)),
        int(info.get("waitBonus", 0)),
        int(info.get("reputationBonus", 0)),
    ], 16, UITheme.C_GOLD))
    var style_row := HBoxContainer.new()
    style_row.add_theme_constant_override("separation", 6)
    _body.add_child(style_row)
    for style in DecorationSystem.STYLES:
        var style_id := String((style as Dictionary).get("id", ""))
        var btn := UITheme.button(String((style as Dictionary).get("name", style_id)), UITheme.C_PANEL_2)
        btn.custom_minimum_size = Vector2(72, 30)
        btn.tooltip_text = String((style as Dictionary).get("desc", ""))
        btn.pressed.connect(func(): decoration_buy_requested.emit("style:" + style_id))
        style_row.add_child(btn)
    for raw in info.get("list", []):
        if not (raw is Dictionary):
            continue
        var item: Dictionary = raw
        var owned := bool(item.get("owned", false))
        var card := UITheme.make_panel(
            UITheme.C_PANEL_2, UITheme.C_GOLD if owned else UITheme.C_LINE)
        var col := VBoxContainer.new()
        col.add_theme_constant_override("separation", 4)
        card.add_child(col)
        col.add_child(UITheme.label("%s · %s" % [
            String(item.get("name", "")), String(item.get("category", "陈设")),
        ], 14, UITheme.C_TEXT))
        var desc := UITheme.label(String(item.get("desc", "")), 12, UITheme.C_MUTED)
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        col.add_child(desc)
        var effects = item.get("effects", {})
        var parts: Array = []
        if effects is Dictionary:
            if float((effects as Dictionary).get("budget_bonus", 0.0)) > 0:
                parts.append("预算 +%d%%" % int(round(float((effects as Dictionary).get("budget_bonus", 0.0)) * 100.0)))
            if int((effects as Dictionary).get("customer_bonus", 0)) > 0:
                parts.append("客流 +%d" % int((effects as Dictionary).get("customer_bonus", 0)))
            if int((effects as Dictionary).get("wait_bonus", 0)) > 0:
                parts.append("耐心 +%d" % int((effects as Dictionary).get("wait_bonus", 0)))
            if int((effects as Dictionary).get("reputation", 0)) > 0:
                parts.append("声望 +%d" % int((effects as Dictionary).get("reputation", 0)))
        col.add_child(UITheme.label("%s · 需 Lv.%d · %d 灵石" % [
            " · ".join(parts), int(item.get("requiredLevel", 1)), int(item.get("cost", 0)),
        ], 12, UITheme.C_TEXT))
        if owned:
            col.add_child(UITheme.label("已购置", 12, UITheme.C_GOLD))
        else:
            var buy := UITheme.button("购置 %d" % int(item.get("cost", 0)), UITheme.C_GOLD)
            buy.custom_minimum_size = Vector2(0, 32)
            buy.disabled = int(GameState.shop_level) < int(item.get("requiredLevel", 1)) \
                or int(GameState.money) < int(item.get("cost", 0))
            buy.pressed.connect(func(): decoration_buy_requested.emit(String(item.get("id", ""))))
            col.add_child(buy)
        _body.add_child(card)