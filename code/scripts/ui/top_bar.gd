class_name TopBar
extends PanelContainer
## 顶栏：日期 / 灵潮 / 灵石 / 修为 / 声望。只读 GameState，不参与规则计算。

const StorySystem = preload("res://scripts/systems/story.gd")
const MarketSystem = preload("res://scripts/systems/market.gd")
const EndingsSystem = preload("res://scripts/systems/endings.gd")

signal rules_pressed
signal upgrade_pressed
signal breakthrough_pressed
signal story_pressed
signal ending_pressed

var lbl_day: Label
var lbl_time: Label
var lbl_region: Label
var lbl_faction: Label
var lbl_money: Label
var lbl_cultivation: Label
var lbl_reputation: Label
var btn_rules: Button
var btn_upgrade: Button
var btn_breakthrough: Button
var btn_story: Button
var btn_share: Button
var btn_ending: Button


func _init() -> void:
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL, UITheme.C_LINE))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    add_child(row)

    lbl_day = UITheme.label("第 1 天 · 待开场", 16, UITheme.C_TEXT)
    lbl_time = UITheme.label("时辰 4/4", 15, UITheme.C_JADE)
    lbl_region = UITheme.label("落霞坊市", 13, UITheme.C_JADE)
    lbl_faction = UITheme.label("未择道途", 13, UITheme.C_GOLD)
    lbl_money = UITheme.label("灵石 500", 16, UITheme.C_GOLD)
    lbl_cultivation = UITheme.label("修为 0 / 100 · 练气一层", 14, UITheme.C_TEXT)
    lbl_reputation = UITheme.label("声望 10", 14, UITheme.C_TEXT)

    row.add_child(lbl_day)
    row.add_child(lbl_time)
    row.add_child(lbl_region)
    row.add_child(lbl_faction)
    btn_story = UITheme.button("主线", UITheme.C_PANEL_2)
    btn_story.add_theme_font_size_override("font_size", 13)
    btn_story.pressed.connect(func(): story_pressed.emit())
    row.add_child(btn_story)
    btn_share = UITheme.button("份额", UITheme.C_PANEL_2)
    btn_share.add_theme_font_size_override("font_size", 13)
    btn_share.visible = false
    btn_share.pressed.connect(func(): story_pressed.emit())
    row.add_child(btn_share)
    btn_ending = UITheme.button("结局", UITheme.C_PANEL_2)
    btn_ending.add_theme_font_size_override("font_size", 13)
    btn_ending.visible = false
    btn_ending.pressed.connect(func(): ending_pressed.emit())
    row.add_child(btn_ending)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(spacer)
    row.add_child(lbl_money)
    row.add_child(lbl_cultivation)
    row.add_child(lbl_reputation)

    btn_breakthrough = UITheme.button("突破", UITheme.C_JADE)
    btn_breakthrough.add_theme_font_size_override("font_size", 13)
    btn_breakthrough.visible = false
    btn_breakthrough.pressed.connect(func(): breakthrough_pressed.emit())
    row.add_child(btn_breakthrough)

    btn_upgrade = UITheme.button("升级铺子", UITheme.C_PANEL_2)
    btn_upgrade.add_theme_font_size_override("font_size", 14)
    btn_upgrade.pressed.connect(func(): upgrade_pressed.emit())
    row.add_child(btn_upgrade)

    btn_rules = UITheme.button("规则", UITheme.C_PANEL_2)
    btn_rules.add_theme_font_size_override("font_size", 14)
    btn_rules.custom_minimum_size = Vector2(60, 40)
    btn_rules.pressed.connect(func(): rules_pressed.emit())
    row.add_child(btn_rules)


func refresh(shop_state_text: String) -> void:
    var info: Dictionary = GameState.level_info()
    lbl_day.text = "第 %d 天 · 第 %d 月 · Lv.%d %s · %s" % [
        GameState.day, GameState.month, GameState.shop_level,
        String(info.get("name", "破铺")), shop_state_text,
    ]
    lbl_time.text = "时辰 %d/%d" % [GameState.time_left, GameState.time_slots_for()]
    lbl_region.text = String(Regions.info(GameState, Data.regions).get("name", "落霞坊市"))
    var faction_info := Data.get_faction(GameState.faction_id())
    lbl_faction.text = String(faction_info.get("name", "未择道途")) if not faction_info.is_empty() else "未择道途"
    lbl_money.text = "灵石 %d" % GameState.money
    # 封顶后修为无下一境界，改为显示当前值与「可参悟」提示（M14-2）。
    var max_realm_index := Rules.REALMS.size() - 1
    if int(GameState.realm_index) >= max_realm_index:
        var insight_info := InsightSystem.status(GameState, Data.insights)
        var points := int(insight_info.get("points", 0))
        if bool(GameState.can_insight().get("ok", false)):
            lbl_cultivation.text = "修为 %d · %s（可参悟）" % [GameState.cultivation, GameState.realm_name()]
        elif points > 0:
            lbl_cultivation.text = "修为 %d · %s（悟性 %d 点待分配）" % [GameState.cultivation, GameState.realm_name(), points]
        else:
            lbl_cultivation.text = "修为 %d · %s" % [GameState.cultivation, GameState.realm_name()]
    else:
        lbl_cultivation.text = "修为 %d / %d · %s" % [
            GameState.cultivation, GameState.next_realm_need(), GameState.realm_name(),
        ]
    lbl_reputation.text = "声望 %d" % GameState.reputation
    _refresh_story()
    _refresh_share()
    _refresh_ending()
    _refresh_breakthrough()
    _refresh_upgrade()


func _refresh_story() -> void:
    var info := StorySystem.status(GameState, Data.story, Data.endings)
    if bool(info.get("finished", false)):
        btn_story.text = "主线已通"
    else:
        btn_story.text = "第 %d 章 · %s %d/%d" % [
            int(info.get("chapter", 0)), String(info.get("title", "")),
            int(info.get("doneCount", 0)), int(info.get("objectiveCount", 0)),
        ]
    btn_story.tooltip_text = "查看当前主线目标"


func _refresh_share() -> void:
    var story_info := StorySystem.status(GameState, Data.story, Data.endings)
    var market := MarketSystem.summary(GameState, Data.rivals)
    var days := int(market.get("days", 0))
    var step := int(story_info.get("step", 0))
    btn_share.visible = days > 0 or step >= 6
    if days > 0:
        btn_share.text = "%s · 份额 %d%%" % [String(market.get("name", "万通商会")), int(market.get("share", 0))]
    else:
        btn_share.text = "%s · 记账中" % String(market.get("name", "万通商会"))
    btn_share.tooltip_text = "近 %d 日：万宝阁 %d / %s %d" % [
        days, int(market.get("player7", 0)), String(market.get("name", "万通商会")), int(market.get("rival7", 0)),
    ]


func _refresh_ending() -> void:
    var story_info := StorySystem.status(GameState, Data.story, Data.endings)
    var ending := EndingsSystem.status(GameState, Data.endings)
    var unlocked := int(ending.get("unlockedCount", 0))
    var chosen := String(ending.get("chosen", ""))
    btn_ending.visible = bool(story_info.get("finished", false)) or not chosen.is_empty() or unlocked > 0
    if not chosen.is_empty():
        var picked = ending.get("chosenEnding", {})
        var picked_name := String((picked as Dictionary).get("name", "已择道")) if picked is Dictionary else "已择道"
        btn_ending.text = "已择道 · %s" % picked_name
    else:
        btn_ending.text = "结局 %d/%d" % [unlocked, (ending.get("endings", []) as Array).size()]
    btn_ending.tooltip_text = "已见结局 %d · 二周目 %d 次" % [
        int(ending.get("seenCount", 0)), int((ending.get("legacy", {}) as Dictionary).get("runs", 0)),
    ]


func _refresh_breakthrough() -> void:
    var next := GameState.next_realm_info()
    if next.is_empty() or int(GameState.cultivation) < int(next.get("need", 0)):
        btn_breakthrough.visible = false
        return
    btn_breakthrough.visible = true
    var check := GameState.can_breakthrough()
    if bool(check.get("ok", false)):
        btn_breakthrough.text = "突破 %d" % int(check.get("cost", 0))
    else:
        btn_breakthrough.text = "缺 %d 灵石" % int(check.get("cost", 0))
    btn_breakthrough.disabled = not bool(check.get("ok", false))
    btn_breakthrough.tooltip_text = String(check.get("reason", ""))


func _refresh_upgrade() -> void:
    var next := GameState.next_level_info()
    if next.is_empty():
        btn_upgrade.text = "已是最高等级"
        btn_upgrade.disabled = true
        return
    var ready: bool = int(GameState.cultivation) >= int(next.get("cultivation", 0)) and int(GameState.money) >= int(next.get("cost", 0))
    if ready:
        btn_upgrade.text = "升级到 Lv.%d（%d）" % [int(next.get("level", 0)), int(next.get("cost", 0))]
    else:
        btn_upgrade.text = "升级需 %d 灵石 / 修为 %d" % [
            int(next.get("cost", 0)), int(next.get("cultivation", 0)),
        ]
    btn_upgrade.disabled = not ready


