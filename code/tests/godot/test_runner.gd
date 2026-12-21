extends Node
## Godot headless 冒烟测试：数据表 / 新档 / 交易 / 境界 / 日结 / 存档迁移。
## 运行：
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/test_scene.tscn

const StorySystem = preload("res://scripts/systems/story.gd")
const MarketSystem = preload("res://scripts/systems/market.gd")
const EndingsSystem = preload("res://scripts/systems/endings.gd")
const AchievementsSystem = preload("res://scripts/systems/achievements.gd")
const DailySystem = preload("res://scripts/systems/daily_tasks.gd")
const DecorationSystem = preload("res://scripts/systems/decorations.gd")
const TutorialSystem = preload("res://scripts/systems/tutorial.gd")

var passed := 0
var failures := 0


func _ready() -> void:
    _test_data()
    _test_goods_catalog()
    _test_customer_catalog()
    _test_faction_customer_weights()
    _test_faction_recipes()
    _test_faction_auction_commission()
    _test_faction_events()
    _test_insight()
    _test_insight_effects()
    _test_ui_insight()
    _test_theme_contrast()
    _test_tutorial()
    _test_tutorial_flow()
    _test_faction()
    _test_new_game()
    _test_story()
    _test_market()
    _test_endings()
    _test_achievements()
    _test_daily_tasks()
    _test_decorations()
    _test_deal()
    _test_realm()
    _test_end_day()
    _test_save_roundtrip()
    _test_v1_migration()
    _test_v12_to_v13_migration()
    _test_save_slots()
    _test_market_deterministic()
    _test_rng_parity()
    _test_auto_restock()
    _test_upgrade()
    _test_queue_levels()
    _test_queue_region_mods()
    _test_restock_quote()
    _test_basket_trade()
    _test_basket_settle()
    _test_manual_restock()
    _test_peddler_trade()
    _test_exposure()
    _test_employees()
    _test_employee_bonuses()
    _test_time_queue()
    _test_wages()
    _test_crafting()
    _test_sect()
    _test_events()
    _test_event_catalog()
    _test_auction()
    _test_commissions()
    _test_commission_restock()
    _test_restock_reserve()
    _test_consignment()
    _test_travel()
    _test_ui_basket()
    _test_ui_tutorial()
    _test_ui_peddler()
    _test_ui_manage()
    _test_ui_faction()
    _test_ui_faction_flow()
    _test_art()

    if failures == 0:
        print("GODOT TESTS PASS (%d checks)" % passed)
        get_tree().quit(0)
    else:
        print("GODOT TESTS FAIL (%d failed / %d passed)" % [failures, passed])
        get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
    if condition:
        passed += 1
    else:
        failures += 1
        push_error("测试失败: " + message)


func _test_data() -> void:
    _check(Data.loaded, "数据表应已加载")
    _check(Data.goods.size() == 99, "货品应为 90 共享 + 9 专属 = 99 件，实际 %d" % Data.goods.size())
    _check(Data.customers.size() == 14, "顾客模板应为 14 个，实际 %d" % Data.customers.size())
    _check(Data.shop_levels.size() == 5, "店铺等级应为 5 级")
    _check(Data.employees.size() == 13, "雇员模板应为 13 名，实际 %d" % Data.employees.size())
    _check(Data.employee_traits.size() == 6, "雇员特性应为 6 条，实际 %d" % Data.employee_traits.size())
    _check(Data.employee_levels.size() == 5, "雇员等级应为 5 级，实际 %d" % Data.employee_levels.size())
    for index in range(Data.employee_levels.size()):
        var row: Dictionary = Data.employee_levels[index]
        _check(int(row.get("level", 0)) == index + 1, "雇员等级应连续")
        _check(int(row.get("exp", -1)) >= 0, "雇员经验阈值不应为负")
        if index > 0:
            _check(int(row.get("exp", 0)) > int((Data.employee_levels[index - 1] as Dictionary).get("exp", 0)), "雇员经验阈值应递增")
    var level_one_candidates := 0
    for template in Data.employees:
        _check(template.has("realm_index") and template.has("craft") and template.has("sales"), "%s 缺少雇员属性" % template.get("id", ""))
        _check(int(template.get("realm_index", -1)) >= 0 and int(template.get("realm_index", 99)) <= 16, "%s 修为越界" % template.get("id", ""))
        _check(int(template.get("craft", -1)) >= 0 and int(template.get("craft", 99)) <= 5, "%s 炼制越界" % template.get("id", ""))
        _check(int(template.get("sales", -1)) >= 0 and int(template.get("sales", 99)) <= 5, "%s 售卖越界" % template.get("id", ""))
        if int(template.get("unlock_shop_level", 1)) <= 1:
            level_one_candidates += 1
        var cap := 14
        for shop in Data.shop_levels:
            if shop is Dictionary and int(shop.get("level", 0)) == int(template.get("unlock_shop_level", 1)):
                cap = int(shop.get("employee_realm_cap", 14))
        _check(int(template.get("realm_index", 0)) <= cap, "%s 修为超过解锁店铺的招聘上限" % template.get("id", ""))
    _check(level_one_candidates >= 1, "Lv.1 应至少有一名可招雇员")
    _check((Data.shop_levels[4] as Dictionary).get("employee_realm_cap", 0) == 14, "Lv.5 可招修为上限应为金丹后期")
    _check(Data.regions.size() == 3, "地区应为 3 个")
    _check(Data.recipes.size() == 32, "配方应为 32 个（26 通用 + 6 势力专属）")
    _check(Data.sects.size() == 3, "宗门应为 3 家")
    _check(Data.factions.size() == 3, "道途应为 3 个")
    _check(Data.faction_goods.size() == 9, "专属货应为 9 件")
    _check(Data.story.size() == 18, "主线目标应为 18 个（第一~五章），实际 %d" % Data.story.size())
    _check(Data.rivals.size() == 1, "万通商会配置应为 1 条，实际 %d" % Data.rivals.size())
    _check(Data.endings.size() == 3, "结局应为 3 个，实际 %d" % Data.endings.size())
    _check(Data.achievements.size() == 50, "成就应为 50 个，实际 %d" % Data.achievements.size())
    _check(Data.achievement_milestones.size() == 5, "成就阶段奖励应为 5 档，实际 %d" % Data.achievement_milestones.size())
    _check(Data.daily_tasks.size() == 8, "每日任务模板应为 8 条，实际 %d" % Data.daily_tasks.size())
    _check(Data.decorations.size() == 9, "装修项目应为 9 个，实际 %d" % Data.decorations.size())
    var hidden_count := 0
    var achievement_ids: Dictionary = {}
    for achievement in Data.achievements:
        var id := String(achievement.get("id", ""))
        _check(not id.is_empty() and not achievement_ids.has(id), "成就 id 缺失或重复：%s" % id)
        achievement_ids[id] = true
        _check(not String(achievement.get("name", "")).is_empty(), "成就 %s 缺少名称" % id)
        _check(not String(achievement.get("category", "")).is_empty(), "成就 %s 缺少分类" % id)
        _check(int(achievement.get("value", 0)) >= 1, "成就 %s 目标值异常" % id)
        if bool(achievement.get("hidden", false)):
            hidden_count += 1
    _check(hidden_count == 5, "隐藏成就应为 5 个，实际 %d" % hidden_count)


func _test_tutorial() -> void:
    # 数据表：结构、字段与判定键按 docs/M12_PLAN.md §3.1~3.2。
    _check(not Data.tutorial.is_empty(), "引导数据表应已加载")
    _check(int(Data.tutorial.get("version", 0)) == 2, "引导数据表版本应为 2")
    _check(String(Data.tutorial.get("npc", "")) == "老周", "引导 NPC 应为老周")
    var steps: Array = Data.tutorial.get("steps", [])
    _check(steps.size() == 6, "引导应为 6 步，实际 %d" % steps.size())
    var valid_advances := [
        "customer_at_counter", "basket_not_empty", "deal_done_today",
        "day_advanced", "story_panel_opened", "realm_ge_1",
    ]
    var seen_ids: Dictionary = {}
    var seen_advances: Dictionary = {}
    for step in steps:
        if not (step is Dictionary):
            _check(false, "引导步骤应为对象")
            continue
        var row: Dictionary = step
        var sid := String(row.get("id", ""))
        _check(not sid.is_empty() and not seen_ids.has(sid), "引导步骤 id 应唯一且非空")
        seen_ids[sid] = true
        _check(not String(row.get("title", "")).is_empty(), "%s 缺少标题" % sid)
        var text := String(row.get("text", ""))
        _check(not text.is_empty() and text.length() <= 30, "%s 文案应为 1~30 字" % sid)
        _check(not String(row.get("highlight", "")).is_empty(), "%s 缺少高亮目标" % sid)
        var allow: Array = row.get("allow", [])
        _check(allow is Array and not (allow as Array).is_empty(), "%s 缺少放行动作" % sid)
        var advance := String(row.get("advance", ""))
        _check(valid_advances.has(advance), "%s 判定键应合法：%s" % [sid, advance])
        _check(not seen_advances.has(advance), "判定键 %s 不应重复" % advance)
        seen_advances[advance] = true
    if not steps.is_empty() and (steps[0] is Dictionary):
        _check(String((steps[0] as Dictionary).get("id", "")) == "tut_greet", "第 1 步应为招呼客人")
    if steps.size() >= 6 and (steps[5] is Dictionary):
        _check(String((steps[5] as Dictionary).get("id", "")) == "tut_breakthrough", "第 6 步应为突破")
    _check(seen_advances.size() == 6, "6 步应覆盖 6 个判定键")

    # 新档默认：未开始、未完成、未跳过。
    GameState.new_game(66001)
    _check(GameState.tutorial == {"step": 0, "done": false, "skipped": false, "marks": {}}, "新档引导应为第 0 步未完成")

    # 存档往返：进度保留。
    GameState.tutorial = {"step": 3, "done": false, "skipped": false, "marks": {"basket_not_empty": true}}
    var payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(66002)
    _check(GameState.from_payload(payload), "带引导进度的存档应能读取")
    _check(int(GameState.tutorial.get("step", -1)) == 3, "存档往返应保留引导步数")
    _check(not bool(GameState.tutorial.get("done", true)), "存档往返应保留引导未完成状态")

    # 旧档缺字段：视为已引导，不触发。
    var old_payload := {"version": SaveManager.SAVE_VERSION, "state": {"day": 4, "money": 800}}
    GameState.new_game(66003)
    _check(GameState.from_payload(old_payload), "缺 tutorial 字段的旧档应能读取")
    _check(bool(GameState.tutorial.get("done", false)), "旧档缺 tutorial 字段应默认已引导")
    _check(int(GameState.tutorial.get("step", -1)) == 6, "旧档缺 tutorial 字段步数应为 6")

    # 脏数据清洗：步数夹取、布尔归一。
    var dirty_payload := {
        "version": SaveManager.SAVE_VERSION,
        "state": {"day": 2, "tutorial": {"step": 99, "done": "yes", "skipped": 2}},
    }
    GameState.new_game(66004)
    _check(GameState.from_payload(dirty_payload), "脏 tutorial 字段的存档应能读取")
    _check(int(GameState.tutorial.get("step", -1)) == 6, "引导步数越界应夹取到 6")
    _check(bool(GameState.tutorial.get("done", false)), "引导 done 脏值应归一为真")
    _check(bool(GameState.tutorial.get("skipped", false)), "引导 skipped 脏值应归一为真")


func _test_tutorial_flow() -> void:
    # 触发：仅新档（第 1 天、0 成交、未完成）出现引导。
    GameState.new_game(67001)
    var info := TutorialSystem.status(GameState, Data.tutorial)
    _check(bool(info.get("active", false)), "新档应进入引导")
    _check(int(info.get("step", -1)) == 0, "新档引导应从第 1 步开始")
    _check(String(info.get("id", "")) == "tut_greet", "新档首个引导步骤应为招呼客人")
    _check(String(info.get("highlight", "")) == "btn_next", "新档首个高亮应为下一位客人按钮")
    _check(String(info.get("npc", "")) == "老周", "引导 NPC 应来自数据表")
    _check((info.get("allow", []) as Array).has("next_customer"), "引导应放行高亮动作")
    _check(not (info.get("allow", []) as Array).has("close_day"), "引导不应放行非目标动作")
    # 推进：柜台有客人 → 第 2 步（挑货）。
    GameState.queue = [{"id": "c1"}]
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(int(info.get("step", -1)) == 1, "柜台有客人应推进到挑货")
    _check(String(info.get("highlight", "")) == "shelf_panel", "第 2 步高亮货架")

    # 篮子非空 → 第 3 步（报价）。篮子属 UI 状态，由 note_action 上报。
    GameState.queue = []
    GameState.today["deals"] = 0
    TutorialSystem.note_action(GameState, "add_to_basket")
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(int(info.get("step", -1)) == 2, "篮子有货应推进到报价")
    _check(String(info.get("highlight", "")) == "btn_quote", "第 3 步高亮报价")

    # 今日成交 ≥ 1 → 第 4 步（收店）。
    GameState.today["deals"] = 1
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(int(info.get("step", -1)) == 3, "今日成交应推进到收店")
    _check(String(info.get("highlight", "")) == "btn_close", "第 4 步高亮结账收店")

    # 已收店（第 2 天）→ 第 5 步（看目标）。
    GameState.today = GameState._default_today()
    GameState.day = 2
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(int(info.get("step", -1)) == 4, "已收店应推进到看目标")
    _check(String(info.get("highlight", "")) == "btn_story", "第 5 步高亮主线按钮")

    # 打开过主线弹窗 → 第 6 步（突破）。主线弹窗同属 UI 状态，由 note_action 上报。
    TutorialSystem.note_action(GameState, "open_story")
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(int(info.get("step", -1)) == 5, "打开主线弹窗应推进到突破")
    _check(String(info.get("highlight", "")) == "btn_breakthrough", "第 6 步高亮突破按钮")

    # 境界 ≥ 练气二层 → 引导完成。
    GameState.realm_index = 1
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(not bool(info.get("active", true)), "走完 6 步后引导应结束")
    _check(bool(GameState.tutorial.get("done", false)), "走完 6 步应标记完成")
    _check(int(GameState.tutorial.get("step", -1)) == 6, "走完 6 步步数应为上限")
    _check(not bool(GameState.tutorial.get("skipped", true)), "走完 6 步不应标记跳过")

    # 一次性推进多步：跳过前置条件时直接补到当前进度。
    GameState.new_game(67002)
    GameState.day = 3
    GameState.today["deals"] = 2
    GameState.realm_index = 1
    TutorialSystem.note_action(GameState, "add_to_basket")
    TutorialSystem.note_action(GameState, "open_story")
    info = TutorialSystem.status(GameState, Data.tutorial)
    _check(int(GameState.tutorial.get("step", -1)) == 6, "一次性满足全部条件应直接走完")
    _check(bool(GameState.tutorial.get("done", false)), "一次性走完应标记完成")

    # marks 随存档往返保留。
    var marks_payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(67011)
    _check(GameState.from_payload(marks_payload), "带引导标记的存档应能读取")
    _check(bool((GameState.tutorial.get("marks", {}) as Dictionary).get("basket_not_empty", false)), "引导标记应随存档往返")
    _check(bool((GameState.tutorial.get("marks", {}) as Dictionary).get("story_panel_opened", false)), "主线标记应随存档往返")

    # 跳过：幂等，且完成后不再推进。
    GameState.new_game(67003)
    var skipped := TutorialSystem.skip(GameState)
    _check(bool(skipped.get("ok", false)), "跳过引导应成功")
    _check(bool(GameState.tutorial.get("skipped", false)), "跳过应写入 skipped")
    _check(bool(GameState.tutorial.get("done", false)), "跳过应视为完成")
    var again := TutorialSystem.skip(GameState)
    _check(bool(again.get("ok", false)), "重复跳过应幂等成功")
    _check(not bool(TutorialSystem.status(GameState, Data.tutorial).get("active", true)), "跳过后不再出现引导")

    # 旧档不触发：完成标记 / 非首日 / 已有成交。
    GameState.new_game(67004)
    GameState.tutorial = {"step": 6, "done": true, "skipped": false}
    _check(not bool(TutorialSystem.status(GameState, Data.tutorial).get("active", true)), "已完成的老档不应触发引导")
    GameState.new_game(67005)
    GameState.day = 2
    _check(not bool(TutorialSystem.status(GameState, Data.tutorial).get("active", true)), "非首日存档不应触发引导")
    GameState.new_game(67006)
    GameState.totals["deals"] = 3
    _check(not bool(TutorialSystem.status(GameState, Data.tutorial).get("active", true)), "已有成交的存档不应触发引导")

    # 二周目新档：默认跳过。
    GameState.new_game(67007, "", false, {"runs": 1, "endings": ["ending_ascend"]})
    _check(bool(GameState.tutorial.get("done", false)), "二周目新档引导应默认完成")
    _check(not bool(TutorialSystem.status(GameState, Data.tutorial).get("active", true)), "二周目新档不应出现引导")
    GameState.new_game(67008)
    _check(not bool(GameState.tutorial.get("done", true)), "一周目新档引导不应默认完成")

    # 异常输入：空数据表不崩，且视为不触发。
    GameState.new_game(67009)
    var empty := TutorialSystem.status(GameState, {})
    _check(not bool(empty.get("active", true)), "数据表为空时不应触发引导")
    _check(String(empty.get("id", "x")).is_empty(), "数据表为空时不应有步骤 id")

    # 门控：引导期间只放行 allow 里的动作。
    GameState.new_game(67010)
    _check(TutorialSystem.allows(GameState, Data.tutorial, "next_customer"), "第 1 步应放行下一位客人")
    _check(not TutorialSystem.allows(GameState, Data.tutorial, "quote"), "第 1 步不应放行报价")
    _check(not TutorialSystem.allows(GameState, Data.tutorial, "close_day"), "第 1 步不应放行收店")
    _check(TutorialSystem.allows(GameState, Data.tutorial, "manage"), "第 1 步应放行店铺入口")
    GameState.tutorial = {"step": 6, "done": true, "skipped": false, "marks": {}}
    _check(TutorialSystem.allows(GameState, Data.tutorial, "quote"), "引导结束后应放行全部动作")

    # status 不得覆盖已上报的 marks。
    GameState.new_game(67012)
    TutorialSystem.note_action(GameState, "add_to_basket")
    TutorialSystem.status(GameState, Data.tutorial)
    _check(bool((GameState.tutorial.get("marks", {}) as Dictionary).get("basket_not_empty", false)), "status 不应清掉已上报的引导标记")


func _test_goods_catalog() -> void:
    # M13-3：货品 46 共享 + 9 专属 = 55 → 90 共享 + 9 专属 = 99；配方 18 → 26（纯数据，D4/D5）。
    var shared_count := Data.goods.size() - Data.faction_goods.size()
    _check(Data.goods.size() == 99, "货品总数应为 99，实际 %d" % Data.goods.size())
    _check(shared_count == 90, "共享货品应为 90 件，实际 %d" % shared_count)
    _check(Data.faction_goods.size() == 9, "势力专属货应保持 9 件，实际 %d" % Data.faction_goods.size())
    _check(Data.recipes.size() == 32, "配方应为 32 个（26 通用 + 6 势力专属），实际 %d" % Data.recipes.size())

    var categories := ["pill", "talisman", "weapon", "artifact", "beast", "manual", "puppet", "herb", "material"]
    var by_category: Dictionary = {}
    var by_rarity: Dictionary = {}
    var by_unlock: Dictionary = {}
    var seen_ids: Dictionary = {}

    for goods_id in Data.goods.keys():
        var key := String(goods_id)
        var item: Dictionary = Data.get_goods(key)
        _check(not item.is_empty(), "%s 应能取到货品定义" % key)
        _check(not seen_ids.has(key), "货品 id 应唯一：%s" % key)
        seen_ids[key] = true

        _check(not String(item.get("name", "")).is_empty(), "%s 缺少名称" % key)
        _check(not String(item.get("desc", "")).is_empty(), "%s 缺少描述" % key)

        var category := String(item.get("category", ""))
        _check(categories.has(category), "%s 的品类应合法：%s" % [key, category])
        by_category[category] = int(by_category.get(category, 0)) + 1

        var rarity := String(item.get("rarity", ""))
        _check(["common", "fine", "rare", "epic"].has(rarity), "%s 的稀有度应合法：%s" % [key, rarity])
        by_rarity[rarity] = int(by_rarity.get(rarity, 0)) + 1

        var base_price := int(item.get("base_price", 0))
        var cost := int(item.get("cost", -1))
        _check(base_price > 0, "%s 的 base_price 应 > 0" % key)
        _check(cost >= 0, "%s 的 cost 应 ≥ 0" % key)
        # 成本必须低于售价，否则补货必亏（经济正确性硬约束）。
        _check(cost < base_price, "%s 的 cost(%d) 应低于 base_price(%d)" % [key, cost, base_price])

        var unlock := int(item.get("unlock_level", 0))
        _check(unlock >= 1 and unlock <= 5, "%s 的 unlock_level 应在 1~5：%d" % [key, unlock])
        by_unlock[unlock] = int(by_unlock.get(unlock, 0)) + 1

    # 品类覆盖：每类至少 6 件（原有 5~7 件，扩容后应更丰富）
    for category in categories:
        _check(int(by_category.get(category, 0)) >= 6, "%s 类货品应 ≥ 6 件，实际 %d" % [category, int(by_category.get(category, 0))])
    # 稀有度梯度：至少要有 fine / rare，避免全是 common
    _check(int(by_rarity.get("fine", 0)) >= 8, "fine 货品应 ≥ 8 件，实际 %d" % int(by_rarity.get("fine", 0)))
    _check(int(by_rarity.get("rare", 0)) >= 6, "rare 货品应 ≥ 6 件，实际 %d" % int(by_rarity.get("rare", 0)))
    # 等级覆盖：每档都要有货
    for level in [1, 2, 3, 4, 5]:
        _check(int(by_unlock.get(level, 0)) >= 6, "Lv.%d 解锁货品应 ≥ 6 件，实际 %d" % [level, int(by_unlock.get(level, 0))])

    # 配方：输出必须是存在的货品，输入必须是存在的货品，产出量合理
    var recipe_ids: Dictionary = {}
    var recipe_outputs: Dictionary = {}
    for recipe in Data.recipes:
        _check(recipe is Dictionary, "配方条目应为对象")
        if not (recipe is Dictionary):
            continue
        var row: Dictionary = recipe
        var rid := String(row.get("id", ""))
        _check(not rid.is_empty() and not recipe_ids.has(rid), "配方 id 应唯一且非空：%s" % rid)
        recipe_ids[rid] = true

        var output := String(row.get("output", ""))
        _check(seen_ids.has(output), "%s 的产出货品应存在：%s" % [rid, output])
        recipe_outputs[output] = true

        var output_count := int(row.get("output_count", 0))
        _check(output_count >= 1, "%s 的产出数量应 ≥ 1" % rid)
        var success := float(row.get("success", -1.0))
        _check(success > 0.0 and success <= 1.0, "%s 的成功率应在 (0,1]：%s" % [rid, success])
        var recipe_days := int(row.get("days", 0))
        _check(recipe_days >= 1, "%s 的炼制天数应 ≥ 1" % rid)
        _check(int(row.get("wage", -1)) >= 0, "%s 的工资应 ≥ 0" % rid)
        var building := String(row.get("building", ""))
        _check(building == "alchemy" or building == "forge", "%s 的建筑应合法：%s" % [rid, building])

        var inputs = row.get("inputs", {})
        _check(inputs is Dictionary and not (inputs as Dictionary).is_empty(), "%s 缺少输入材料" % rid)
        if inputs is Dictionary:
            for input_id in (inputs as Dictionary).keys():
                var input_key := String(input_id)
                _check(seen_ids.has(input_key), "%s 的输入货品应存在：%s" % [rid, input_key])
                _check(int((inputs as Dictionary)[input_id]) >= 1, "%s 的输入数量应 ≥ 1：%s" % [rid, input_key])

    # 可炼制覆盖：至少 20 种货品有配方，否则炼制系统内容过薄
    _check(recipe_outputs.size() >= 20, "应有 ≥ 20 种货品可炼制，实际 %d" % recipe_outputs.size())


func _test_faction_customer_weights() -> void:
    # M13-4-1：顾客按道途加权，且总权重不变、队列不空。
    var factions := ["faction_immortal", "faction_demon", "faction_ghost"]

    # 1) 数据侧：至少 6 条顾客带 faction_weights，且乘数在 0.4~2.0。
    var with_weights := 0
    for row in Data.customers:
        if not (row is Dictionary):
            continue
        var weights = (row as Dictionary).get("faction_weights", null)
        if weights == null:
            continue
        _check(weights is Dictionary, "%s 的 faction_weights 应为对象" % String((row as Dictionary).get("id", "")))
        if not (weights is Dictionary):
            continue
        with_weights += 1
        for faction_id in (weights as Dictionary).keys():
            _check(factions.has(String(faction_id)), "%s 的 faction_weights 含未知道途：%s" % [String((row as Dictionary).get("id", "")), faction_id])
            var mult := float((weights as Dictionary)[faction_id])
            _check(mult >= 0.4 and mult <= 2.0, "%s 的 %s 乘数应在 0.4~2.0：%s" % [String((row as Dictionary).get("id", "")), faction_id, mult])
    _check(with_weights >= 6, "应至少 6 条顾客带势力权重，实际 %d" % with_weights)

    # 2) 行为侧：同种子下不同道途的客群构成应不同。
    var signature: Dictionary = {}
    for faction_id in factions:
        GameState.new_game(130001, faction_id, true)
        GameState.shop_level = 1
        var counts: Dictionary = {}
        for day in range(1, 41):
            var queue := CustomerAI.build_queue(day, 130001, 1, Data.shop_levels, 0, {}, 0.0, 0, faction_id)
            _check(queue.size() > 0, "%s 第 %d 天队列不应为空" % [faction_id, day])
            for item in queue:
                if item is Dictionary:
                    var cid := String((item as Dictionary).get("id", ""))
                    counts[cid] = int(counts.get(cid, 0)) + 1
        signature[faction_id] = counts

    var immortal_sig: Dictionary = signature["faction_immortal"]
    var demon_sig: Dictionary = signature["faction_demon"]
    var ghost_sig: Dictionary = signature["faction_ghost"]
    _check(immortal_sig != demon_sig, "玄清道与血河道客群构成应不同")
    _check(immortal_sig != ghost_sig, "玄清道与幽都道客群构成应不同")
    _check(demon_sig != ghost_sig, "血河道与幽都道客群构成应不同")

    # 3) 偏好验证：玄清道应更常见丹师，血河道更常见散修，幽都道更常见器师/妖修。
    var immortal_alchemist := int(immortal_sig.get("cust_alchemist_01", 0))
    var demon_alchemist := int(demon_sig.get("cust_alchemist_01", 0))
    _check(immortal_alchemist > demon_alchemist, "玄清道应比血河道更常遇到丹师（%d vs %d）" % [immortal_alchemist, demon_alchemist])

    var demon_scattered := int(demon_sig.get("cust_scattered_01", 0))
    var immortal_scattered := int(immortal_sig.get("cust_scattered_01", 0))
    _check(demon_scattered > immortal_scattered, "血河道应比玄清道更常遇到散修（%d vs %d）" % [demon_scattered, immortal_scattered])

    # 4) 无道途时行为不变（向后兼容）。
    GameState.new_game(130002)
    GameState.shop_level = 1
    var neutral := CustomerAI.build_queue(7, 130002, 1, Data.shop_levels)
    _check(neutral.size() > 0, "未选道途时队列不应为空")

    # 5) 权重乘数不得改变队列长度（总权重口径一致）。
    for faction_id in factions:
        GameState.new_game(130003, faction_id, true)
        GameState.shop_level = 3
        var q3 := CustomerAI.build_queue(11, 130003, 3, Data.shop_levels, 0, {}, 0.0, 0, faction_id)
        _check(q3.size() > 0, "%s Lv.3 队列不应为空" % faction_id)


func _test_faction_recipes() -> void:
    # M13-4-2：势力专属配方。只在展示处过滤；炼制队列按 id 查找，不受势力限制。
    var factions := ["faction_immortal", "faction_demon", "faction_ghost"]

    # 1) 数据：每条道途 2 个专属配方，且输入材料全道途可得。
    var per_faction: Dictionary = {}
    for recipe in Data.recipes:
        if not (recipe is Dictionary):
            continue
        var row: Dictionary = recipe
        var list = row.get("factions", [])
        if not (list is Array) or (list as Array).is_empty():
            continue
        _check((list as Array).size() == 1, "%s 应只属一个道途" % String(row.get("id", "")))
        var owner := String((list as Array)[0])
        _check(factions.has(owner), "%s 的道途应合法：%s" % [String(row.get("id", "")), owner])
        per_faction[owner] = int(per_faction.get(owner, 0)) + 1
        # 输入材料必须是共享货（无 factions 字段），否则换道途会缺料。
        var inputs: Dictionary = row.get("inputs", {})
        for input_id in inputs.keys():
            var goods: Dictionary = Data.get_goods(String(input_id))
            var goods_factions = goods.get("factions", [])
            _check(not (goods_factions is Array) or (goods_factions as Array).is_empty(),
                "%s 的输入 %s 应是共享货" % [String(row.get("id", "")), String(input_id)])
    for faction_id in factions:
        _check(int(per_faction.get(faction_id, 0)) == 2, "%s 应有 2 个专属配方，实际 %d" % [faction_id, int(per_faction.get(faction_id, 0))])
    _check(Data.recipes.size() == 32, "配方应为 32 个（26 通用 + 6 专属），实际 %d" % Data.recipes.size())

    # 2) 可用性：Economy.recipe_allowed 只放行通用 + 本道途。
    GameState.new_game(130010, "faction_immortal", true)
    var immortal_count := 0
    var blocked_count := 0
    for recipe in Data.recipes:
        if not (recipe is Dictionary):
            continue
        var allowed := Economy.recipe_allowed(GameState, recipe)
        var list = (recipe as Dictionary).get("factions", [])
        if list is Array and (list as Array).has("faction_demon"):
            _check(not allowed, "玄清道不应能炼血河道配方：%s" % String((recipe as Dictionary).get("id", "")))
            blocked_count += 1
        elif list is Array and (list as Array).has("faction_immortal"):
            _check(allowed, "玄清道应能炼本道途配方：%s" % String((recipe as Dictionary).get("id", "")))
            immortal_count += 1
        elif list is Array and (list as Array).has("faction_ghost"):
            _check(not allowed, "玄清道不应能炼幽都道配方")
        else:
            _check(allowed, "通用配方应对玄清道可用：%s" % String((recipe as Dictionary).get("id", "")))
    _check(immortal_count == 2, "玄清道专属配方应为 2 个，实际 %d" % immortal_count)
    _check(blocked_count == 2, "血河道专属配方应为 2 个，实际 %d" % blocked_count)

    # 3) 无道途时只放行通用配方。
    GameState.new_game(130011)
    var neutral_count := 0
    for recipe in Data.recipes:
        if recipe is Dictionary and Economy.recipe_allowed(GameState, recipe):
            neutral_count += 1
    _check(neutral_count == 26, "未选道途时应只有 26 个通用配方，实际 %d" % neutral_count)

    # 4) 老存档兼容：队列里若有他道途配方，仍能按 id 找到（不被过滤掉）。
    GameState.new_game(130012, "faction_immortal", true)
    var demon_recipe_id := ""
    for recipe in Data.recipes:
        if recipe is Dictionary and String((recipe as Dictionary).get("id", "")).begins_with("recipe_demon_"):
            demon_recipe_id = String((recipe as Dictionary).get("id", ""))
            break
    _check(not demon_recipe_id.is_empty(), "应存在血河道专属配方用于兼容测试")
    var found := false
    for recipe in Data.recipes:
        if recipe is Dictionary and String((recipe as Dictionary).get("id", "")) == demon_recipe_id:
            found = true
            break
    _check(found, "炼制按 id 查找不应受势力过滤影响")


func _test_faction_auction_commission() -> void:
    # M13-4-3：拍品/委托靠「指向势力专属货」自动过滤，无需新字段。
    var factions := ["faction_immortal", "faction_demon", "faction_ghost"]

    # 1) 数据：每条道途各 1 个专属拍品 + 1 个专属委托。
    var auction_per_faction: Dictionary = {}
    for lot in Data.auctions:
        if not (lot is Dictionary):
            continue
        var goods_id := String((lot as Dictionary).get("goodsId", ""))
        var goods: Dictionary = Data.get_goods(goods_id)
        var list = goods.get("factions", [])
        if list is Array and not (list as Array).is_empty():
            var owner := String((list as Array)[0])
            auction_per_faction[owner] = int(auction_per_faction.get(owner, 0)) + 1
    for faction_id in factions:
        _check(int(auction_per_faction.get(faction_id, 0)) >= 1, "%s 应有 ≥1 个专属拍品，实际 %d" % [faction_id, int(auction_per_faction.get(faction_id, 0))])

    var commission_per_faction: Dictionary = {}
    for template in Data.commissions:
        if not (template is Dictionary):
            continue
        var need: Dictionary = (template as Dictionary).get("need", {})
        for goods_id in need.keys():
            var goods: Dictionary = Data.get_goods(String(goods_id))
            var list = goods.get("factions", [])
            if list is Array and not (list as Array).is_empty():
                var owner := String((list as Array)[0])
                commission_per_faction[owner] = int(commission_per_faction.get(owner, 0)) + 1
                break
    for faction_id in factions:
        _check(int(commission_per_faction.get(faction_id, 0)) >= 1, "%s 应有 ≥1 个专属委托，实际 %d" % [faction_id, int(commission_per_faction.get(faction_id, 0))])

    # 2) 行为：玄清道刷新拍品/委托时，不应出现血河道专属内容。
    GameState.new_game(130020, "faction_immortal", true)
    GameState.shop_level = 4
    GameState.day = 30
    Auction.refresh_auctions(GameState, Data.auctions, Data.goods.values(), Data.shop_levels)
    var lots: Array = GameState.auction.get("lots", [])
    _check(not lots.is_empty(), "Lv.4 第 30 天应刷出拍品")
    for lot in lots:
        if not (lot is Dictionary):
            continue
        var goods: Dictionary = Data.get_goods(String((lot as Dictionary).get("goodsId", "")))
        var list = goods.get("factions", [])
        if list is Array and not (list as Array).is_empty():
            _check((list as Array).has("faction_immortal"), "玄清道拍品不应含他道途专属货：%s" % String((lot as Dictionary).get("goodsId", "")))

    Auction.refresh_commissions(GameState, Data.commissions, Data.shop_levels)
    var offers: Array = GameState.commissions.get("available", [])
    _check(not offers.is_empty(), "应刷出委托")
    for offer in offers:
        if not (offer is Dictionary):
            continue
        var need: Dictionary = (offer as Dictionary).get("need", {})
        for goods_id in need.keys():
            var goods: Dictionary = Data.get_goods(String(goods_id))
            var list = goods.get("factions", [])
            if list is Array and not (list as Array).is_empty():
                _check((list as Array).has("faction_immortal"), "玄清道委托不应要他道途专属货：%s" % String(goods_id))


func _test_faction_events() -> void:
    # M13-4-4：事件势力变体。缺失 factions = 通用。
    var factions := ["faction_immortal", "faction_demon", "faction_ghost"]

    var per_faction: Dictionary = {}
    for row in Data.events:
        if not (row is Dictionary):
            continue
        var list = (row as Dictionary).get("factions", [])
        if not (list is Array) or (list as Array).is_empty():
            continue
        _check((list as Array).size() == 1, "%s 应只属一个道途" % String((row as Dictionary).get("id", "")))
        var owner := String((list as Array)[0])
        _check(factions.has(owner), "%s 的道途应合法：%s" % [String((row as Dictionary).get("id", "")), owner])
        per_faction[owner] = int(per_faction.get(owner, 0)) + 1
        # 专属事件权重应低于通用事件（避免过频）。
        _check(int((row as Dictionary).get("weight", 1)) <= 2, "%s 的权重应 ≤ 2" % String((row as Dictionary).get("id", "")))

    for faction_id in factions:
        _check(int(per_faction.get(faction_id, 0)) >= 1, "%s 应有 ≥1 个专属事件，实际 %d" % [faction_id, int(per_faction.get(faction_id, 0))])
    _check(Data.events.size() == 24, "事件应为 24 条（21 通用 + 3 专属），实际 %d" % Data.events.size())

    # 行为：玄清道多天抽取中，不应出现血河道/幽都道专属事件。
    GameState.new_game(130030, "faction_immortal", true)
    var seen_other := false
    for day in range(1, 121):
        GameState.day = day
        GameState.events = {"pending": [], "history": []}
        var rolled := EventsSystem.roll_daily(GameState, Data.events, Data.shop_levels, Data.sects)
        for item in rolled:
            if not (item is Dictionary):
                continue
            var event_id := String((item as Dictionary).get("eventId", ""))
            for row in Data.events:
                if row is Dictionary and String((row as Dictionary).get("id", "")) == event_id:
                    var list = (row as Dictionary).get("factions", [])
                    if list is Array and not (list as Array).is_empty() and not (list as Array).has("faction_immortal"):
                        seen_other = true
    _check(not seen_other, "玄清道不应触发他道途专属事件")


func _test_insight() -> void:
    # M14-2：封顶后修为出口。参悟消耗修为换悟性点，加成上限受数据表约束。
    var max_realm := Rules.REALMS.size() - 1

    # 1) 数据表：3 条悟性，各 max 5，每点效果 ≤ 5%。
    _check(Data.insights.size() == 3, "悟性条目应为 3 条，实际 %d" % Data.insights.size())
    var seen_ids: Dictionary = {}
    for row in Data.insights:
        _check(row is Dictionary, "悟性条目应为对象")
        if not (row is Dictionary):
            continue
        var item: Dictionary = row
        var iid := String(item.get("id", ""))
        _check(not iid.is_empty() and not seen_ids.has(iid), "悟性 id 应唯一：%s" % iid)
        seen_ids[iid] = true
        _check(not String(item.get("name", "")).is_empty(), "%s 缺少名称" % iid)
        _check(not String(item.get("desc", "")).is_empty(), "%s 缺少描述" % iid)
        _check(int(item.get("max", 0)) == 5, "%s 的上限应为 5，实际 %d" % [iid, int(item.get("max", 0))])
        var effect: Dictionary = item.get("effect", {})
        _check(not effect.is_empty(), "%s 缺少效果定义" % iid)
        _check(not String(effect.get("type", "")).is_empty(), "%s 缺少效果类型" % iid)
        var per_point := float(effect.get("per_point", 0.0))
        _check(per_point > 0.0 and per_point <= 0.05, "%s 每点效果应在 (0, 0.05]：%s" % [iid, per_point])

    # 2) 未封顶不可参悟。
    GameState.new_game(140001)
    GameState.cultivation = 999999
    _check(not bool(GameState.can_insight().get("ok", true)), "未封顶时不应能参悟")
    _check(not bool(GameState.insight_once(Data.insights).get("ok", true)), "未封顶时参悟应失败")

    # 3) 封顶但修为不足不可参悟。
    GameState.new_game(140002)
    GameState.realm_index = max_realm
    GameState.cultivation = 1000
    _check(not bool(GameState.can_insight().get("ok", true)), "修为不足时不应能参悟")

    # 4) 封顶且修为足够：参悟扣修为、加悟性点。
    GameState.new_game(140003)
    GameState.realm_index = max_realm
    GameState.cultivation = 120000
    var before_peak := int(GameState.cultivation_peak)
    var result := GameState.insight_once(Data.insights)
    _check(bool(result.get("ok", false)), "封顶且修为足够应能参悟")
    _check(GameState.cultivation == 70000, "参悟应扣 50000 修为，实际 %d" % GameState.cultivation)
    _check(int(GameState.insight.get("points", 0)) == 1, "参悟应 +1 悟性点")
    _check(int(GameState.insight.get("total", 0)) == 1, "累计悟性应为 1")
    _check(int(GameState.cultivation_peak) == before_peak, "参悟不应改变历史最高修为")

    # 5) 悟性点分配：单项上限 5。
    var sense_id := "insight_sense"
    # 先补足 5 点悟性（每次参悟扣 50000 修为）。
    GameState.cultivation = 500000
    for i in 4:
        GameState.insight_once(Data.insights)
    _check(int(GameState.insight.get("points", 0)) == 5, "应累计 5 点可用悟性，实际 %d" % int(GameState.insight.get("points", 0)))
    for i in 5:
        GameState.allocate_insight(Data.insights, sense_id)
    var allocated: Dictionary = GameState.insight.get("allocated", {})
    _check(int(allocated.get(sense_id, 0)) == 5, "神识应能分配到 5 点，实际 %d" % int(allocated.get(sense_id, 0)))
    GameState.cultivation = 999999
    GameState.add_cultivation(0)
    GameState.insight_once(Data.insights)
    var over := GameState.allocate_insight(Data.insights, sense_id)
    _check(not bool(over.get("ok", true)), "超过单项上限应拒绝分配")

    # 6) 加成计算：满点神识应给 0.25 减免。
    var bonus := InsightSystem.bonus(GameState, Data.insights, "expose_reduction")
    _check(absf(bonus - 0.25) < 0.0001, "5 点神识应给 0.25 减免，实际 %s" % bonus)

    # 7) 存档往返。
    var payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(140004)
    _check(GameState.from_payload(payload), "带悟性字段的存档应能读取")
    _check(int(GameState.insight.get("points", -1)) >= 0, "存档往返应保留悟性点")
    _check(int((GameState.insight.get("allocated", {}) as Dictionary).get(sense_id, 0)) == 5, "存档往返应保留已分配点数")
    _check(int(GameState.cultivation_peak) >= 999999, "存档往返应保留历史最高修为")

    # 8) 旧档缺字段：默认 0。
    var old_payload := {"version": SaveManager.SAVE_VERSION, "state": {"day": 5, "money": 100, "cultivation": 12345}}
    GameState.new_game(140005)
    _check(GameState.from_payload(old_payload), "缺悟性字段的旧档应能读取")
    _check(int(GameState.insight.get("points", -1)) == 0, "旧档悟性点应为 0")
    _check((GameState.insight.get("allocated", {}) as Dictionary).is_empty(), "旧档已分配应为空")
    _check(int(GameState.cultivation_peak) == 12345, "旧档历史最高修为应回退到当前修为")

    # 9) 主线修为口径：参悟后主线仍按历史最高判定。
    GameState.new_game(140006)
    GameState.cultivation = 300000
    GameState.add_cultivation(0)
    _check(int(GameState.cultivation_peak) == 300000, "修为提升应更新历史最高")
    GameState.realm_index = max_realm
    GameState.insight_once(Data.insights)
    var peak_value := StorySystem.objective_value(GameState, {"type": "cultivation", "value": 300000})
    _check(peak_value == 300000, "参悟后主线修为判定应仍为 300000，实际 %d" % peak_value)


func _test_insight_effects() -> void:
    # M14-2：三项悟性效果接入。用满点验证数值边界。
    var max_realm := Rules.REALMS.size() - 1

    # 1) 气运：满点应把事件概率压到 40%。
    GameState.new_game(140101)
    GameState.shop_level = 3
    GameState.realm_index = 0
    var base_chance := EventsSystem.daily_chance(GameState)
    GameState.insight = {"points": 0, "total": 5, "allocated": {"insight_luck": 5}}
    var reduced_chance := EventsSystem.daily_chance(GameState)
    _check(reduced_chance < base_chance, "气运满点应降低事件概率（%.4f → %.4f）" % [base_chance, reduced_chance])
    var ratio_chance := reduced_chance / maxf(base_chance, 0.0001)
    _check(absf(ratio_chance - 0.75) < 0.01, "5 点气运应为 −25%%，实际比例 %.4f" % ratio_chance)

    # 2) 神识：满点应把赝品识破概率压到 75%。
    GameState.new_game(140102)
    GameState.suspect = {"pill_huiling_1": 5}
    var exposed_total := 0
    for i in 400:
        GameState.suspect = {"pill_huiling_1": 400}
        GameState.suspect_checks = i
        if bool(GameState.exposure_check("pill_huiling_1").get("exposed", false)):
            exposed_total += 1
    var base_rate := float(exposed_total) / 400.0

    GameState.new_game(140103)
    GameState.insight = {"points": 0, "total": 5, "allocated": {"insight_sense": 5}}
    var reduced_total := 0
    for i in 400:
        GameState.suspect = {"pill_huiling_1": 400}
        GameState.suspect_checks = i
        if bool(GameState.exposure_check("pill_huiling_1").get("exposed", false)):
            reduced_total += 1
    var reduced_rate := float(reduced_total) / 400.0
    _check(reduced_rate < base_rate, "神识满点应降低识破率（%s → %s）" % [base_rate, reduced_rate])

    # 3) 议价：满点应放宽还价阈值。
    # 用真实顾客模板（保证 wants 通过）与真实 GameState（InsightSystem 需读 state.insight）。
    GameState.new_game(140104)
    GameState.shop_level = 3
    var guest: Dictionary = (Data.customers[0] as Dictionary).duplicate(true)
    var wanted_id := ""
    for goods_id in Data.goods_ids():
        if Trade.wants(guest, String(goods_id)) and int(Data.get_goods(String(goods_id)).get("unlock_level", 1)) <= 3:
            wanted_id = String(goods_id)
            break
    _check(not wanted_id.is_empty(), "应能找到该顾客想要的货品")
    if not wanted_id.is_empty():
        var base_price := Economy.market_price(wanted_id, 5, 777)
        guest["patience_left"] = 3
        # 直接扫绝对价格：ratio 由 Trade 内部按 value_to 计算，与 market_price 不同基准。
        var found_diff := false
        for step in range(50, 300):
            var probe_price: int = max(1, int(round(float(base_price) * float(step) / 100.0)))
            GameState.insight = {"points": 0, "total": 0, "allocated": {}}
            var strict_result := Trade.evaluate(guest, wanted_id, probe_price, 10, GameState)
            GameState.insight = {"points": 0, "total": 5, "allocated": {"insight_bargain": 5}}
            var loose_result := Trade.evaluate(guest, wanted_id, probe_price, 10, GameState)
            if String(strict_result.get("result", "")) != String(loose_result.get("result", "")):
                found_diff = true
                break
        _check(found_diff, "议价满点应让部分价格从拒绝变为可还价")


func _test_ui_insight() -> void:
    # M14-2 UI：封顶后顶栏显示「可参悟」，未封顶显示进度。
    var max_realm := Rules.REALMS.size() - 1
    GameState.new_game(140201)
    GameState.realm_index = 3
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)
    main._refresh_all()
    _check(main.top_bar.lbl_cultivation.text.contains("/"), "未封顶时顶栏应显示 x / y 进度")

    GameState.realm_index = max_realm
    GameState.cultivation = 100000
    main._refresh_all()
    _check(main.top_bar.lbl_cultivation.text.contains("可参悟"), "封顶且修为足够时顶栏应提示可参悟")
    _check(not main.top_bar.lbl_cultivation.text.contains("/"), "封顶后不应再显示 x / y 进度")

    # 参悟页：封顶前不显示参悟按钮。
    GameState.realm_index = 3
    main.manage_panel._tab = "insight"
    main.manage_panel.refresh()
    var found_btn_before := false
    for child in main.manage_panel._body.get_children():
        if child is Button and String((child as Button).text).contains("参悟（"):
            found_btn_before = true
    _check(not found_btn_before, "未封顶时参悟页不应有参悟按钮")

    # 封顶后显示参悟按钮且可点击。
    GameState.realm_index = max_realm
    GameState.cultivation = 100000
    main.manage_panel.refresh()
    var insight_btn: Button = null
    for child in main.manage_panel._body.get_children():
        if child is Button and String((child as Button).text).contains("参悟（"):
            insight_btn = child
            break
    _check(insight_btn != null, "封顶后参悟页应有参悟按钮")
    if insight_btn != null:
        _check(not insight_btn.disabled, "修为足够时参悟按钮应可点击")

    # 点击参悟：扣修为、加悟性点。
    var before := GameState.cultivation
    main._on_insight()
    _check(GameState.cultivation == before - InsightSystem.COST, "参悟应扣修为")
    _check(int(GameState.insight.get("points", 0)) == 1, "参悟应 +1 悟性点")

    main.queue_free()


func _test_theme_contrast() -> void:
    # UI 配色对比度（WCAG 2.1 AA：正文 ≥ 4.5，大字号/禁用态 ≥ 3.0）。
    # 见 docs/THEME_CONTRAST_PLAN.md。
    var aa := 4.5
    var large := 3.0

    # 1) 所有按钮背景色 × 自动择优字色，必须 ≥ AA。
    var button_colors := {
        "C_GOLD": UITheme.C_GOLD,
        "C_JADE": UITheme.C_JADE,
        "C_RED_BTN": UITheme.C_RED_BTN,
        "C_PANEL_2": UITheme.C_PANEL_2,
        "C_PANEL": UITheme.C_PANEL,
        "C_LINE": UITheme.C_LINE,
    }
    for name in button_colors.keys():
        var bg: Color = button_colors[name]
        var fg := UITheme.contrast_text(bg)
        var ratio := UITheme.contrast_ratio(fg, bg)
        _check(ratio >= aa, "按钮 %s 对比度应 ≥ %.1f，实际 %.2f" % [name, aa, ratio])

    # 2) 浅底必须选深字，深底必须选浅字。
    _check(UITheme.contrast_text(UITheme.C_GOLD).is_equal_approx(UITheme.C_TEXT_ON_LIGHT), "金黄底应选深字")
    _check(UITheme.contrast_text(UITheme.C_JADE).is_equal_approx(UITheme.C_TEXT_ON_LIGHT), "青绿底应选深字")
    _check(UITheme.contrast_text(UITheme.C_PANEL_2).is_equal_approx(UITheme.C_TEXT), "深褐底应选浅字")
    _check(UITheme.contrast_text(UITheme.C_RED_BTN).is_equal_approx(UITheme.C_TEXT), "朱红底应选浅字")

    # 3) 禁用态 ≥ 大字号下限。
    for name in button_colors.keys():
        var bg: Color = button_colors[name]
        var disabled_bg := bg.darkened(0.45)
        var disabled_fg := UITheme.contrast_text(disabled_bg).lerp(disabled_bg, 0.15)
        var ratio := UITheme.contrast_ratio(disabled_fg, disabled_bg)
        _check(ratio >= large, "按钮 %s 禁用态对比度应 ≥ %.1f，实际 %.2f" % [name, large, ratio])

    # 4) 正文与辅助文字在三种面板背景上 ≥ AA。
    for bg in [UITheme.C_BG, UITheme.C_PANEL, UITheme.C_PANEL_2]:
        var text_ratio := UITheme.contrast_ratio(UITheme.C_TEXT, bg)
        _check(text_ratio >= aa, "C_TEXT 在面板上应 ≥ %.1f，实际 %.2f" % [aa, text_ratio])
        var muted_ratio := UITheme.contrast_ratio(UITheme.C_MUTED, bg)
        _check(muted_ratio >= aa, "C_MUTED 在面板上应 ≥ %.1f，实际 %.2f" % [aa, muted_ratio])

    # 5) 语义色作文字时也要够看（金/青在深面板上）。
    _check(UITheme.contrast_ratio(UITheme.C_GOLD, UITheme.C_PANEL) >= aa, "C_GOLD 文字应 ≥ AA")
    _check(UITheme.contrast_ratio(UITheme.C_JADE, UITheme.C_PANEL) >= aa, "C_JADE 文字应 ≥ AA")

    # 6) 对比度公式自检：黑白应为 21:1。
    _check(absf(UITheme.contrast_ratio(Color.WHITE, Color.BLACK) - 21.0) < 0.1, "黑白对比度应为 21:1")


func _test_customer_catalog() -> void:
    # M13-2：顾客 7 → 12 类，纯数据扩容（D4/D5：不新增 type/机制）。
    _check(Data.customers.size() == 14, "顾客模板应为 14 个，实际 %d" % Data.customers.size())

    var seen_ids: Dictionary = {}
    var tier_count: Dictionary = {}
    var level_one_count := 0
    var identity_keys: Dictionary = {}
    var all_categories := ["pill", "talisman", "weapon", "artifact", "beast", "manual", "puppet", "herb", "material"]

    for row in Data.customers:
        _check(row is Dictionary, "顾客条目应为对象")
        if not (row is Dictionary):
            continue
        var item: Dictionary = row
        var cust_id := String(item.get("id", ""))
        _check(not cust_id.is_empty() and not seen_ids.has(cust_id), "顾客 id 应唯一且非空：%s" % cust_id)
        seen_ids[cust_id] = true

        _check(not String(item.get("name", "")).is_empty(), "%s 缺少姓名" % cust_id)
        _check(not String(item.get("identity", "")).is_empty(), "%s 缺少身份" % cust_id)
        _check(not String(item.get("greet_line", "")).is_empty(), "%s 缺少招呼语" % cust_id)
        _check(not String(item.get("want_line", "")).is_empty(), "%s 缺少需求语" % cust_id)
        _check(not String(item.get("hint_line", "")).is_empty(), "%s 缺少提示语" % cust_id)

        var identity_key := String(item.get("identity_key", ""))
        _check(not identity_key.is_empty(), "%s 缺少 identity_key" % cust_id)
        identity_keys[identity_key] = true

        var tier := String(item.get("realm_tier", ""))
        _check(["qi", "foundation", "golden", "nascent"].has(tier), "%s 的 realm_tier 应合法：%s" % [cust_id, tier])
        tier_count[tier] = int(tier_count.get(tier, 0)) + 1

        var realm_index := int(item.get("realm_index", -1))
        _check(realm_index >= 0 and realm_index <= 16, "%s 的 realm_index 应合法：%d" % [cust_id, realm_index])

        # 想要品类必须落在合法枚举内
        var want_categories: Array = item.get("want_categories", [])
        _check(want_categories is Array and not want_categories.is_empty(), "%s 缺少想要品类" % cust_id)
        for category in want_categories:
            _check(all_categories.has(String(category)), "%s 的品类应合法：%s" % [cust_id, category])

        # 数值区间合法性
        var want_count: Array = item.get("want_count", [])
        _check(want_count is Array and (want_count as Array).size() >= 2, "%s 的 want_count 应为区间" % cust_id)
        if want_count is Array and (want_count as Array).size() >= 2:
            _check(int(want_count[0]) >= 1 and int(want_count[1]) >= int(want_count[0]), "%s 的 want_count 区间应合法" % cust_id)
        var budget: Array = item.get("budget", [])
        _check(budget is Array and (budget as Array).size() >= 2, "%s 的 budget 应为区间" % cust_id)
        if budget is Array and (budget as Array).size() >= 2:
            _check(int(budget[0]) > 0 and int(budget[1]) >= int(budget[0]), "%s 的 budget 区间应合法" % cust_id)
        _check(int(item.get("patience", 0)) >= 1, "%s 的耐心应 ≥ 1" % cust_id)
        var urgency := float(item.get("urgency", -1.0))
        _check(urgency >= 0.0 and urgency <= 1.0, "%s 的 urgency 应在 0~1" % cust_id)

        # 权重表：5 档，且至少一档 > 0
        var weights: Array = item.get("weight_by_level", [])
        _check(weights is Array and (weights as Array).size() == 5, "%s 的权重表应为 5 档" % cust_id)
        var weight_sum := 0.0
        for weight in weights:
            _check(float(weight) >= 0.0, "%s 的权重不应为负" % cust_id)
            weight_sum += float(weight)
        _check(weight_sum > 0.0, "%s 至少应有一个等级可出现" % cust_id)
        if not weights.is_empty() and float(weights[0]) > 0.0:
            level_one_count += 1

        # 品类倍率：必须覆盖全部 9 类，避免乘算缺失
        var mult = item.get("mult", {})
        _check(mult is Dictionary, "%s 的 mult 应为对象" % cust_id)
        if mult is Dictionary:
            for category in all_categories:
                _check((mult as Dictionary).has(category), "%s 的 mult 缺少 %s" % [cust_id, category])

    # 大境界覆盖：至少练气 / 筑基 / 金丹三档都要有客群
    for tier in ["qi", "foundation", "golden"]:
        _check(int(tier_count.get(tier, 0)) >= 2, "%s 档顾客应 ≥ 2 类，实际 %d" % [tier, int(tier_count.get(tier, 0))])
    # Lv.1 客群要够多，避免新手期客流单一
    _check(level_one_count >= 6, "Lv.1 可出现的顾客应 ≥ 6 类，实际 %d" % level_one_count)
    # 身份多样性
    _check(identity_keys.size() >= 6, "顾客身份应 ≥ 6 种，实际 %d" % identity_keys.size())

    # 原 7 条必须保留（旧存档队列里可能有这些模板派生的顾客）
    for legacy_id in [
        "cust_scattered_01", "cust_alchemist_01", "cust_sword_01", "cust_artificer_01",
        "cust_foundation_01", "cust_golden_01", "cust_yao_01",
    ]:
        _check(seen_ids.has(legacy_id), "原有顾客 %s 应保留" % legacy_id)


func _test_faction() -> void:
    GameState.new_game(70003, "faction_immortal", true)
    _check(GameState.faction_id() == "faction_immortal", "新档应记录玄清道")
    _check(GameState.has_faction(), "新档应标记道途已选")
    _check(GameState.owner_cast() == "owner_immortal", "玄清道店主形象应为 owner_immortal")
    _check(GameState.stock_of("pill_xuanqing_1") == 3, "本道途 Lv.1 专属货应铺满库存")
    _check(GameState.stock_of("weapon_duangu_1") == 0, "他道途专属货不应有库存")

    var available := Economy.available_goods(GameState, Data.goods.values())
    var has_immortal := false
    var has_demon := false
    for item in available:
        if not (item is Dictionary):
            continue
        var goods_id := String((item as Dictionary).get("id", ""))
        if goods_id == "pill_xuanqing_1":
            has_immortal = true
        if goods_id == "weapon_duangu_1":
            has_demon = true
    _check(has_immortal, "玄清道货架应包含本道途专属货")
    _check(not has_demon, "玄清道货架不应包含血河道专属货")
    _check(Economy.is_available(GameState, Data.get_goods("pill_huiling_1")), "共享货应对任何道途可用")

    var legacy_payload := {
        "version": 2,
        "state": {"day": 3, "money": 1000, "inventory": {"pill_huiling_1": 2}},
    }
    _check(GameState.from_payload(legacy_payload), "v2 无道途旧档应能读取")
    _check(not GameState.has_faction(), "v2 旧档不应自动获得道途")
    _check(GameState.faction_id() == "", "v2 旧档道途应留空等待补选")


func _test_new_game() -> void:
    GameState.new_game(12345)
    _check(GameState.day == 1, "新档应为第 1 天")
    _check(GameState.money == 500, "新档灵石应为 500")
    _check(GameState.shop_level == 1, "新档铺子应为 Lv.1")
    _check(GameState.cap_for() == 3, "Lv.1 库存上限应为 3")
    _check(GameState.stock_of("pill_huiling_1") == 3, "一级货应铺满库存")
    _check(GameState.stock_of("pill_taiyi_1") == 0, "五级货不应有库存")
    _check(GameState.region.get("current", "") == "region_luoxia", "默认地区应为落霞坊市")
    _check(GameState.time_left == 4, "Lv.1 每日应有 4 个时辰")


func _test_story() -> void:
    GameState.new_game(61001)
    _check(int(GameState.story.get("step", -1)) == 0, "新档主线应停在第 1 步")
    _check((GameState.story.get("flags", []) as Array).is_empty(), "新档主线旗标应为空")
    var start := StorySystem.status(GameState, Data.story, Data.endings)
    _check(String(start.get("title", "")) == "开门第一单", "初始主线应为开门第一单")
    _check(int(start.get("objectiveCount", 0)) == 2, "初始主线应有 2 条目标")
    _check(int(start.get("doneCount", -1)) < int(start.get("objectiveCount", 0)), "初始主线不应提前整步完成")

    GameState.totals["deals"] = 1
    GameState.money = 520
    var first := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((first.get("advanced", []) as Array).size() == 1, "完成第一单后应推进 1 步")
    _check(GameState.money == 620, "完成第 1 步应奖励 100 灵石")
    StorySystem.sync(GameState, Data.story, Data.endings)
    _check(GameState.money == 620, "重复同步不应重复发主线奖励")
    _check((GameState.story.get("flags", []) as Array).has("opened"), "推进后应写入 opened 旗标")
    _check(int(GameState.story.get("step", 0)) == 1, "推进后应进入第 2 步")
    _check(String(StorySystem.status(GameState, Data.story, Data.endings).get("title", "")) == "第一笔像样的买卖", "第 2 步标题应同步")

    GameState.totals["revenue"] = 25000
    GameState.totals["deals"] = 12
    GameState.totals["commissionReward"] = 600
    GameState.shop_level = 3
    GameState.money = 12000
    GameState.employees = [{"id": "story_employee", "role": "clerk"}]
    GameState.sect["favor"] = 6
    GameState.production["alchemy"]["level"] = 1
    var all := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((all.get("advanced", []) as Array).size() == 5, "补齐条件后应连续推进 5 步")
    _check(int(GameState.story.get("step", 0)) == 6, "主线第一批 6 步应全部完成")
    _check((GameState.story.get("flags", []) as Array).has("chapter1_done"), "第一章完成旗标应写入")
    _check(not bool((all.get("status", {}) as Dictionary).get("finished", false)), "第一章完成后主线不应标记 finished")

    GameState.shop_level = 4
    GameState.totals["auctionWins"] = 1
    GameState.region["unlocked"] = ["region_luoxia", "region_yunhai"]
    GameState.reputation = 32
    var chapter2a := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((chapter2a.get("advanced", []) as Array).size() == 2, "拍卖与云海渡应推进 2 步")
    _check(int(GameState.story.get("step", 0)) == 8, "第二章前两步后应进入第 9 步")
    _check((GameState.story.get("flags", []) as Array).has("yunhai_guest"), "云海渡旗标应写入")

    GameState.totals["revenue"] = 90000
    GameState.market["share"] = 41
    var chapter2b := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((chapter2b.get("advanced", []) as Array).size() == 1, "份额四成应完成第二章")
    _check(int(GameState.story.get("step", 0)) == 9, "第二章完成后应进入第 10 步")
    _check((GameState.story.get("flags", []) as Array).has("share_40"), "四成份额旗标应写入")

    GameState.totals["commissionReward"] = 3200
    GameState.sect["favor"] = 9
    var unlocked: Array = GameState.region["unlocked"]
    if not unlocked.has("region_chisha"):
        unlocked.append("region_chisha")
    GameState.region["unlocked"] = unlocked
    GameState.day = 55
    GameState.market["share"] = 61
    GameState.market["history"] = [{"day": 55, "revenue": 6100, "rival": 3900}]
    GameState.shop_level = 5
    var chapter3 := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((chapter3.get("advanced", []) as Array).size() == 3, "第三章应连续推进 3 步")
    _check(int(GameState.story.get("step", 0)) == 12, "第一~三章 12 步应全部完成")
    _check((GameState.story.get("flags", []) as Array).has("chapter3_done"), "第三章完成旗标应写入")
    _check(not bool((chapter3.get("status", {}) as Dictionary).get("finished", false)), "第三章完成后主线仍应继续")

    GameState.cultivation = 250000
    GameState.production["alchemy"]["level"] = 4
    GameState.totals["commissionReward"] = 4500
    GameState.sect["favor"] = 20
    GameState.totals["days"] = 100
    GameState.day = 101
    var chapter4 := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((chapter4.get("advanced", []) as Array).size() == 3, "第四章应连续推进 3 步")
    _check(int(GameState.story.get("step", 0)) == 15, "第四章完成后应进入第 16 步")
    _check((GameState.story.get("flags", []) as Array).has("nascent_prep"), "元婴之资旗标应写入")
    _check((GameState.story.get("flags", []) as Array).has("wantong_ledger"), "万通账本旗标应写入")
    _check((GameState.story.get("flags", []) as Array).has("jiuzhou_route"), "九洲货路旗标应写入")
    _check(not bool((chapter4.get("status", {}) as Dictionary).get("finished", false)), "第四章完成后主线仍应继续")

    GameState.realm_index = 15
    GameState.cultivation = 300000
    GameState.totals["revenue"] = 2000000
    GameState.market["share"] = 80
    GameState.market["history"] = [{"day": 151, "revenue": 8000, "rival": 2000}]
    GameState.sect["favor"] = 26
    GameState.totals["days"] = 150
    GameState.day = 151
    var chapter5 := StorySystem.sync(GameState, Data.story, Data.endings)
    _check((chapter5.get("advanced", []) as Array).size() == 3, "第五章应连续推进 3 步")
    _check(int(GameState.story.get("step", 0)) == 18, "第一~五章 18 步应全部完成")
    _check((GameState.story.get("flags", []) as Array).has("chapter5_done"), "第五章完成旗标应写入")
    _check(bool((chapter5.get("status", {}) as Dictionary).get("finished", false)), "五章完成后应标记 finished")

    var ending_info := EndingsSystem.status(GameState, Data.endings)
    _check((ending_info.get("endings", []) as Array).size() == 3, "结局应为 3 个")
    _check(int(ending_info.get("unlockedCount", 0)) == 3, "三个结局应全部解锁")
    var picked := EndingsSystem.choose(GameState, "ending_merchant", Data.endings)
    _check(bool(picked.get("ok", false)), "条件达成后应能选择结局")
    _check(String(GameState.ending.get("chosen", "")) == "ending_merchant", "结局选择应写入 ending")
    _check(int(GameState.ending.get("day", 0)) == 151, "结局选择应记录天数")
    _check(int(GameState.legacy.get("runs", 0)) == 1, "择道应累计二周目次数")
    _check((GameState.legacy.get("endings", []) as Array).has("ending_merchant"), "择道应写入结局图鉴")
    _check(not bool(EndingsSystem.choose(GameState, "ending_ascend", Data.endings).get("ok", false)), "本局已择道后不应改选")
    var locked_ending := EndingsSystem.choose(GameState, "ending_merchant", Data.endings)
    _check(not bool(locked_ending.get("ok", true)), "已择道后重复选择应失败")

    var payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(61002)
    _check(GameState.from_payload(payload), "带主线的存档应能读取")
    _check(int(GameState.story.get("step", 0)) == 18, "存档往返应保留主线进度")
    _check((GameState.story.get("flags", []) as Array).has("chapter5_done"), "存档往返应保留主线旗标")
    _check(int(GameState.market.get("share", 0)) == 80, "存档往返应保留坊市份额")
    _check((GameState.market.get("history", []) as Array).size() == 1, "存档往返应保留份额历史")
    _check(String(GameState.ending.get("chosen", "")) == "ending_merchant", "存档往返应保留结局选择")
    _check(int(GameState.legacy.get("runs", 0)) == 1, "存档往返应保留二周目记录")

    var legacy := {"version": 3, "state": {"day": 4, "money": 800}}
    _check(GameState.from_payload(legacy), "无主线旧档应能读取")
    _check(int(GameState.story.get("step", -1)) == 0, "无主线旧档应从第 1 步开始")
    _check(int(GameState.market.get("share", -1)) == 0, "无份额旧档应从 0 开始")
    _check(String(GameState.ending.get("chosen", "x")).is_empty(), "无结局旧档应未通关")
    _check(int(GameState.legacy.get("runs", -1)) == 0, "无结局旧档应无继承")


func _test_endings() -> void:
    GameState.new_game(62002)
    var status := EndingsSystem.status(GameState, Data.endings)
    _check(int(status.get("unlockedCount", -1)) == 0, "新档不应解锁任何结局")
    _check(not bool(EndingsSystem.choose(GameState, "ending_merchant", Data.endings).get("ok", true)), "条件未达成不应选择结局")

    var dirty_ending := EndingsSystem.sanitize_ending({"chosen": 7, "day": -3})
    _check(String(dirty_ending.get("chosen", "")) == "7", "结局存档应转字符串")
    _check(int(dirty_ending.get("day", -1)) == 0, "结局存档应夹取天数")
    var dirty_legacy := EndingsSystem.sanitize_legacy({"runs": -2, "endings": ["a", "a", ""]})
    _check(int(dirty_legacy.get("runs", -1)) == 0, "二周目次数应夹取")
    _check((dirty_legacy.get("endings", []) as Array).size() == 1, "结局图鉴应去重")

    var carried := {"runs": 1, "endings": ["ending_ascend"]}
    GameState.new_game(62003, "", false, carried)
    _check(GameState.reputation == 15, "二周目开局声望应为 15")
    _check(int(GameState.legacy.get("runs", 0)) == 1, "二周目应继承结局次数")
    _check(int(GameState.story.get("step", -1)) == 0, "二周目主线应重置")
    _check((GameState.market.get("history", []) as Array).is_empty(), "二周目份额应重置")
    _check(String(GameState.ending.get("chosen", "")).is_empty(), "二周目结局应重置")
    _check(GameState.money == 500 and GameState.shop_level == 1, "二周目不应继承经济")

    var merged := EndingsSystem.merge_legacy(
        {"runs": 1, "endings": ["ending_ascend"]},
        {"runs": 3, "endings": ["ending_ascend", "ending_jiuzhou"]},
    )
    _check(int(merged.get("runs", 0)) == 3, "图鉴次数应取较大值")
    _check((merged.get("endings", []) as Array).size() == 2, "图鉴应合并不同结局")


func _test_achievements() -> void:
    GameState.new_game(63001)
    _check((GameState.achievements.get("unlocked", []) as Array).is_empty(), "新档不应有已解锁成就")
    GameState.totals["deals"] = 1
    GameState.day = 2
    var first := AchievementsSystem.sync(GameState, Data.achievements)
    var first_ok := false
    for item in first:
        if item is Dictionary and String((item as Dictionary).get("id", "")) == "ach_first_deal":
            first_ok = true
    _check(first_ok, "完成第一单应解锁开张成就")
    _check(AchievementsSystem.sync(GameState, Data.achievements).is_empty(), "成就解锁应幂等")
    GameState.totals["deals"] = 100
    var second := AchievementsSystem.sync(GameState, Data.achievements)
    var second_ok := false
    for item in second:
        if item is Dictionary and String((item as Dictionary).get("id", "")) == "ach_deals_100":
            second_ok = true
    _check(second_ok, "100 单应解锁百单成就")
    var status := AchievementsSystem.status(GameState, Data.achievements)
    _check(int(status.get("unlockedCount", 0)) == 2, "已解锁成就应为 2")
    _check(int(status.get("total", 0)) == Data.achievements.size(), "成就总数应与数据一致")

    var payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(63002)
    _check(GameState.from_payload(payload), "带成就的存档应能读取")
    _check((GameState.achievements.get("unlocked", []) as Array).size() == 2, "存档往返应保留成就")
    var old_payload := {"version": 8, "state": {"day": 3, "money": 800}}
    _check(GameState.from_payload(old_payload), "无成就旧档应能读取")
    _check((GameState.achievements.get("unlocked", []) as Array).is_empty(), "无成就旧档应以空成就开始")
    _check((GameState.achievements.get("milestones", []) as Array).is_empty(), "无成就旧档应以空阶段奖励开始")

    GameState.new_game(63003)
    GameState.totals["deals"] = 1
    var report := GameState.end_day()
    _check((report.get("achievements", []) as Array).size() >= 1, "日结报告应包含新解锁成就")

    GameState.new_game(63005)
    GameState.money = 0
    var ten: Array = []
    for index in range(10):
        ten.append({"id": "m%d" % index, "day": 1})
    GameState.achievements["unlocked"] = ten
    var first_milestone := AchievementsSystem.grant_milestones(GameState, Data.achievement_milestones)
    _check(first_milestone.size() == 1, "10 项应领取第一阶段奖励")
    _check(GameState.money == 1000, "第一阶段奖励应为 1,000 灵石")
    _check(AchievementsSystem.grant_milestones(GameState, Data.achievement_milestones).is_empty(), "阶段奖励不应重复领取")
    for index in range(10):
        ten.append({"id": "n%d" % index, "day": 1})
    GameState.achievements["unlocked"] = ten
    var second_milestone := AchievementsSystem.grant_milestones(GameState, Data.achievement_milestones)
    _check(second_milestone.size() == 1, "20 项应领取第二阶段奖励")
    _check(GameState.money == 4000, "两个阶段累计应为 4,000")
    var milestone_payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(63006)
    _check(GameState.from_payload(milestone_payload), "带阶段奖励的存档应能读取")
    _check((GameState.achievements.get("milestones", []) as Array).size() == 2, "存档往返应保留阶段奖励")

    GameState.new_game(63004)
    GameState.money = 0
    GameState.realm_index = 16
    GameState.inventory = {"a": 30, "b": 30}
    GameState.employees = [
        {"id": "h1", "role": "clerk", "traits": [{"id": "sweet_tongue", "effect": "sales", "value": 1}]},
        {"id": "h2", "role": "guard", "traits": [{"id": "tough", "effect": "guard_defense", "value": 3}]},
        {"id": "h3", "role": "alchemist", "traits": [{"id": "steady_hand", "effect": "craft_success", "value": 0.05}]},
        {"id": "h4", "role": "forge", "traits": [
            {"id": "forge_eye", "effect": "forge_success", "value": 0.05},
            {"id": "herb_sense", "effect": "alchemy_success", "value": 0.05},
            {"id": "sharp_eye", "effect": "auto_serve_price", "value": 0.02},
        ]},
    ]
    var hidden_new := AchievementsSystem.sync(GameState, Data.achievements)
    for wanted in [
        "ach_hidden_broke", "ach_hidden_all_roles", "ach_hidden_trait_collector",
        "ach_hidden_stock_full", "ach_hidden_realm_max",
    ]:
        var found := false
        for item in hidden_new:
            if item is Dictionary and String((item as Dictionary).get("id", "")) == String(wanted):
                found = true
        _check(found, "隐藏成就 %s 应解锁" % String(wanted))


func _test_daily_tasks() -> void:
    GameState.new_game(64001)
    GameState.shop_level = 3
    GameState.day = 5
    var generated_a := DailySystem.generate(GameState, Data.daily_tasks)
    var generated_b := DailySystem.generate(GameState, Data.daily_tasks)
    _check((generated_a.get("tasks", []) as Array).size() == 3, "每日任务应生成 3 条")
    var ids_a: Array = []
    for item in generated_a.get("tasks", []):
        if item is Dictionary:
            ids_a.append(String((item as Dictionary).get("id", "")))
    var unique := {}
    for id in ids_a:
        unique[id] = true
    _check(unique.size() == 3, "每日任务不应重复")
    var ids_b: Array = []
    for item in generated_b.get("tasks", []):
        if item is Dictionary:
            ids_b.append(String((item as Dictionary).get("id", "")))
    _check(ids_a == ids_b, "同一天同种子每日任务应一致")

    GameState.daily = {"day": 5, "tasks": [{"id": "task_deals_8", "claimed": false}]}
    GameState.today["deals"] = 8
    GameState.money = 0
    var claim := DailySystem.claim(GameState, "task_deals_8", Data.daily_tasks)
    _check(bool(claim.get("ok", false)), "完成每日任务应能领取")
    _check(GameState.money == 200, "每日任务奖励应为 200 灵石")
    _check(not bool(DailySystem.claim(GameState, "task_deals_8", Data.daily_tasks).get("ok", true)), "每日任务不应重复领取")
    GameState.daily["tasks"].append({"id": "task_revenue_3000", "claimed": false})
    GameState.today["revenue"] = 100
    _check(not bool(DailySystem.claim(GameState, "task_revenue_3000", Data.daily_tasks).get("ok", true)), "未完成任务不应领取")

    GameState.end_day()
    _check(int(GameState.daily.get("day", 0)) == int(GameState.day), "日结应生成次日任务")
    _check((GameState.daily.get("tasks", []) as Array).size() == 3, "次日应重新生成 3 条任务")
    var all_unclaimed := true
    for item in GameState.daily.get("tasks", []):
        if item is Dictionary and bool((item as Dictionary).get("claimed", false)):
            all_unclaimed = false
    _check(all_unclaimed, "次日任务应全部未领取")

    var payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(64002)
    _check(GameState.from_payload(payload), "带每日任务的存档应能读取")
    _check((GameState.daily.get("tasks", []) as Array).size() == 3, "存档往返应保留每日任务")
    var old_payload := {"version": 10, "state": {"day": 3, "money": 800}}
    _check(GameState.from_payload(old_payload), "无每日任务旧档应能读取")
    _check((GameState.daily.get("tasks", []) as Array).is_empty(), "无每日任务旧档应以空任务开始")


func _test_decorations() -> void:
    GameState.new_game(65001)
    GameState.shop_level = 3
    GameState.money = 100000
    var gate := DecorationSystem.buy(GameState, "deco_jade_screen", Data.decorations)
    _check(not bool(gate.get("ok", true)), "铺子等级不足不应能买高阶装修")
    _check(String(gate.get("reason", "")).contains("Lv.5"), "等级不足应提示所需等级")
    var first := DecorationSystem.buy(GameState, "deco_lantern", Data.decorations)
    _check(bool(first.get("ok", false)), "应能购置红灯笼")
    _check(GameState.money == 99400, "购置红灯笼应扣 600")
    _check(not bool(DecorationSystem.buy(GameState, "deco_lantern", Data.decorations).get("ok", true)), "同一装修不应重复购买")
    DecorationSystem.buy(GameState, "deco_incense", Data.decorations)
    var info := DecorationSystem.summary(GameState, Data.decorations)
    _check(int(info.get("ownedCount", 0)) == 2, "应已购置 2 件装修")
    _check(abs(float(info.get("budgetBonus", 0.0)) - 0.05) < 0.0001, "预算加成应为 5%")
    _check(int(info.get("customerBonus", 0)) == 1, "客流加成应为 1")
    _check(int(info.get("waitBonus", 0)) == 1, "耐心加成应为 1")
    _check(bool(DecorationSystem.set_style(GameState, "jade").get("ok", false)), "应能切换装修风格")
    _check(not bool(DecorationSystem.set_style(GameState, "unknown").get("ok", true)), "未知风格应被拒绝")

    var plain := CustomerAI.build_queue(3, 4242, 5, Data.shop_levels)
    var boosted := CustomerAI.build_queue(
        3, 4242, 5, Data.shop_levels, int(info.get("waitBonus", 0)), {},
        float(info.get("budgetBonus", 0.0)), int(info.get("customerBonus", 0)))
    _check(boosted.size() == plain.size() + 1, "客流加成应多 1 位客人")
    var plain_total := 0
    var boosted_total := 0
    for item in plain:
        if item is Dictionary:
            plain_total += int((item as Dictionary).get("budget", 0))
    for item in boosted:
        if item is Dictionary:
            boosted_total += int((item as Dictionary).get("budget", 0))
    _check(boosted_total > plain_total, "装修预算加成应提高客群预算")

    var payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(65002)
    _check(GameState.from_payload(payload), "带装修的存档应能读取")
    _check((GameState.decorations.get("owned", []) as Array).size() == 2, "存档往返应保留已购置装修")
    _check(String(GameState.decorations.get("style", "")) == "jade", "存档往返应保留装修风格")
    var old_payload := {"version": 11, "state": {"day": 3, "money": 800}}
    _check(GameState.from_payload(old_payload), "无装修旧档应能读取")
    _check((GameState.decorations.get("owned", []) as Array).is_empty(), "无装修旧档应以空装修开始")
    _check(String(GameState.decorations.get("style", "")) == "classic", "无装修旧档应使用默认风格")


func _test_market() -> void:
    GameState.new_game(62001)
    GameState.day = 1
    GameState.today["revenue"] = 1000
    MarketSystem.record_market_day(GameState, Data.rivals)
    _check((GameState.market.get("history", []) as Array).size() == 1, "收店后应记录 1 天流水")
    _check(int(GameState.market.get("player7", 0)) == 1000, "当日玩家流水应计入近 7 日")
    _check(int(GameState.market.get("rival7", 0)) == 5000, "万通首日流水应按基准计算")
    _check(int(GameState.market.get("share", 0)) == 17, "首日份额应为 17%")

    MarketSystem.record_market_day(GameState, Data.rivals)
    _check((GameState.market.get("history", []) as Array).size() == 1, "同日重复记账不应重复")

    GameState.day = 2
    GameState.today["revenue"] = 2000
    MarketSystem.record_market_day(GameState, Data.rivals)
    _check((GameState.market.get("history", []) as Array).size() == 2, "第二日应追加历史")
    _check(int(GameState.market.get("player7", 0)) == 3000, "第二日应累计近 7 日玩家流水")
    _check(int(GameState.market.get("rival7", 0)) == 10004, "两日万通流水应为 10004")

    for day_index in range(3, 10):
        GameState.day = day_index
        GameState.today["revenue"] = 1000
        MarketSystem.record_market_day(GameState, Data.rivals)
    _check((GameState.market.get("history", []) as Array).size() == 9, "记账应保留完整历史")
    _check(int(GameState.market.get("player7", 0)) == 7000, "近 7 日只统计最近 7 天玩家流水")

    var dirty := MarketSystem.sanitize_market({
        "history": [
            {"day": 2, "revenue": 300, "rival": 100},
            {"day": 2, "revenue": 999, "rival": 999},
            {"day": 1, "revenue": 100, "rival": 200},
        ],
        "share": 999,
        "best": 42,
    })
    _check((dirty.get("history", []) as Array).size() == 2, "份额历史应按天去重")
    _check(int(dirty.get("share", 0)) == 57, "份额应按历史重算")
    _check(int(dirty.get("best", 0)) == 57, "最高份额应保留并取较大值")


func _test_deal() -> void:
    GameState.new_game(20001)
    var money_before := GameState.money
    var stock_before := GameState.stock_of("pill_huiling_1")
    GameState.record_deal("pill_huiling_1", 35)
    _check(GameState.money == money_before + 35, "成交后灵石应增加")
    _check(GameState.stock_of("pill_huiling_1") == stock_before - 1, "成交后库存应减 1")
    _check(int(GameState.today.get("deals", 0)) == 1, "今日成交数应为 1")
    _check(GameState.cultivation > 0, "成交应获得修为")


func _test_realm() -> void:
    GameState.new_game(30001)
    GameState.realm_index = 10
    GameState.cultivation = 25000
    GameState.money = 100000
    var can := GameState.can_breakthrough()
    _check(bool(can.get("ok", false)), "修为与灵石足够时应可突破")
    _check(int(can.get("cost", 0)) == 6000, "突破到筑基后期应消耗 6000")
    var result := GameState.breakthrough()
    _check(bool(result.get("ok", false)), "突破应成功")
    _check(GameState.realm_index == 11, "突破后境界索引应为 11")
    _check(GameState.money == 94000, "突破后应扣 6000 灵石")

    GameState.add_cultivation(1)
    _check(GameState.realm_index == 11, "修为增加不应自动升境")
    _check(not bool(GameState.can_breakthrough().get("ok", false)), "修为不足时不应继续突破")


func _test_end_day() -> void:
    GameState.new_game(40001)
    var cultivation_before := GameState.cultivation
    var report := GameState.end_day()
    _check(GameState.day == 2, "日结后应进入第 2 天")
    _check(GameState.cultivation == cultivation_before + 12, "日结应打坐 +12 修为")
    _check(int(report.get("meditate", 0)) == 12, "日结报告应记录打坐修为")
    _check(int(GameState.today.get("deals", -1)) == 0, "日结后今日统计应清零")
    _check(GameState.time_left == 4, "日结后时辰应重置")


func _test_save_roundtrip() -> void:
    GameState.new_game(50001)
    GameState.day = 9
    GameState.money = 4321
    GameState.realm_index = 12
    GameState.cultivation = 42000
    GameState.region = {
        "current": "region_yunhai", "unlocked": ["region_luoxia", "region_yunhai"],
        "rent": 30, "taxModifier": 1.15, "risk": 1.1,
        "customerModifier": 1.2, "budgetModifier": 1.25,
    }
    GameState.production["alchemy"]["level"] = 2
    var snapshot := GameState.to_dict()
    var payload := {"version": 2, "state": snapshot}

    GameState.new_game(50002)
    var ok := GameState.from_payload(payload)
    _check(ok, "v2 存档应能读取")
    _check(GameState.day == 9, "存档天数应恢复")
    _check(GameState.money == 4321, "存档灵石应恢复")
    _check(GameState.realm_index == 12, "存档境界应恢复")
    _check(GameState.region.get("current", "") == "region_yunhai", "存档地区应恢复")
    _check(int(GameState.production["alchemy"].get("level", 0)) == 2, "存档生产建筑应恢复")
    _check(GameState.sect.get("id", "") == "sect_taixu", "存档宗门应恢复")


func _test_v1_migration() -> void:
    var payload := {
        "version": 1,
        "state": {
            "day": 7,
            "money": 900,
            "reputation": 5,
            "cultivation": 1200,
            "realm_index": 6,
            "inventory": {"pill_huiling_1": 2},
            "rng_seed": 42,
            "today": {"revenue": 10, "cost": 5, "deals": 1, "walked": 0},
            "totals": {"revenue": 10, "cost": 5, "deals": 1, "days": 6},
        },
    }
    var ok := GameState.from_payload(payload)
    _check(ok, "v1 旧档应能迁移")
    _check(GameState.day == 7, "v1 天数应保留")
    _check(GameState.money == 900, "v1 灵石应保留")
    _check(GameState.seed_value == 42, "v1 随机种子应迁移")
    _check(GameState.shop_level == 1, "v1 旧档默认 Lv.1")
    _check(GameState.region.get("current", "") == "region_luoxia", "v1 旧档默认落霞坊市")
    _check(GameState.time_left == 4, "v1 旧档默认 4 时辰")


func _test_v12_to_v13_migration() -> void:
    # v13 起带 tutorial 字段（M12-1）。v12 旧档缺该字段时，必须视为「已引导」，不得弹出教学。
    _check(int(SaveManager.SAVE_VERSION) == 14, "存档版本应升到 14，实际 %d" % SaveManager.SAVE_VERSION)

    var v12_payload := {
        "version": 12,
        "state": {
            "day": 40,
            "money": 6000,
            "reputation": 20,
            "cultivation": 9000,
            "realm_index": 7,
            "inventory": {"pill_huiling_1": 3},
            "totals": {"revenue": 8000, "cost": 5000, "deals": 60, "days": 39},
            "decorations": {"owned": [], "active": {}},
        },
    }
    GameState.new_game(72001)
    _check(GameState.from_payload(v12_payload), "v12 存档应能读取")
    _check(GameState.day == 40, "v12 天数应保留")
    _check(GameState.money == 6000, "v12 灵石应保留")
    _check(bool(GameState.tutorial.get("done", false)), "v12 旧档应默认已引导")
    _check(int(GameState.tutorial.get("step", -1)) == 6, "v12 旧档引导步数应为上限")
    _check(not bool(GameState.tutorial.get("skipped", true)), "v12 旧档不应标记为主动跳过")
    _check((GameState.tutorial.get("marks", {}) as Dictionary).is_empty(), "v12 旧档不应有引导标记")
    _check(not bool(TutorialSystem.status(GameState, Data.tutorial).get("active", true)), "v12 旧档不应触发引导")

    # 版本上界：大于当前版本的存档必须拒绝，避免读到未来字段。
    var future_payload := {"version": int(SaveManager.SAVE_VERSION) + 1, "state": {"day": 1, "money": 100}}
    GameState.new_game(72002)
    _check(not GameState.from_payload(future_payload), "高于当前版本的存档应拒绝读取")

    # v13 存档带 tutorial 时应完整往返。
    GameState.new_game(72003)
    GameState.tutorial = {"step": 2, "done": false, "skipped": false, "marks": {"basket_not_empty": true}}
    var v13_payload := {"version": SaveManager.SAVE_VERSION, "state": GameState.to_dict()}
    GameState.new_game(72004)
    _check(GameState.from_payload(v13_payload), "v13 存档应能读取")
    _check(int(GameState.tutorial.get("step", -1)) == 2, "v13 引导步数应往返")
    _check(bool((GameState.tutorial.get("marks", {}) as Dictionary).get("basket_not_empty", false)), "v13 引导标记应往返")


func _test_save_slots() -> void:
    var snapshot := _snapshot_saves()
    for slot in SaveManager.ALL_SLOTS:
        SaveManager.delete_slot(String(slot))
    _remove_raw(SaveManager.LEGACY_PATH)
    _remove_raw(SaveManager.LEGACY_BACKUP_PATH)

    GameState.new_game(71001, "faction_ghost", true)
    GameState.day = 4
    GameState.money = 1234
    _check(SaveManager.save_slot("slot_1", GameState.to_dict()), "手动槽应能写入")

    GameState.day = 6
    GameState.money = 2345
    _check(SaveManager.save_slot("slot_1", GameState.to_dict()), "手动槽应能覆盖写入")

    var meta := SaveManager.slot_meta("slot_1")
    _check(not bool(meta.get("empty", true)), "写入后槽位应为非空")
    _check(int(meta.get("day", 0)) == 6, "槽位摘要应显示最新天数")
    _check(String(meta.get("faction_id", "")) == "faction_ghost", "槽位摘要应带道途")
    _check(SaveManager.list_slots().size() == 4, "应列出自动档 + 3 个手动槽")

    var payload := SaveManager.load_slot("slot_1")
    _check(not payload.is_empty(), "手动槽应能读取")
    var loaded_state: Dictionary = payload.get("state", {})
    _check(int(loaded_state.get("day", 0)) == 6, "读取状态天数应为 6")
    var ok := GameState.from_payload(payload)
    _check(ok, "手动槽状态应能恢复到 GameState")
    _check(GameState.faction_id() == "faction_ghost", "读档应恢复道途")

    # 主文件损坏时回退 .bak（第二次写入会保留 day=4 的备份）。
    var path := SaveManager.slot_path("slot_1")
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file != null:
        file.store_string("{broken")
        file.close()
    var fallback := SaveManager.load_slot("slot_1")
    var fallback_state: Dictionary = fallback.get("state", {})
    _check(int(fallback_state.get("day", 0)) == 4, "主档损坏时应回退 .bak")

    SaveManager.delete_slot("slot_1")
    _check(bool(SaveManager.slot_meta("slot_1").get("empty", false)), "删除后槽位应为空")

    # v2 单槽迁移 → slot_1。
    var legacy_payload := {
        "version": 2,
        "saved_at": "2026-01-01T00:00:00",
        "state": {"day": 7, "money": 900, "inventory": {"pill_huiling_1": 2}},
    }
    _check(_write_raw(SaveManager.LEGACY_PATH, JSON.stringify(legacy_payload)), "应能写入旧版单槽存档")
    var migration := SaveManager.migrate_legacy()
    _check(bool(migration.get("migrated", false)), "v2 单槽应迁移到 slot_1")
    var migrated := SaveManager.load_slot("slot_1")
    var migrated_state: Dictionary = migrated.get("state", {})
    _check(int(migrated_state.get("day", 0)) == 7, "迁移后应保留旧档天数")
    _check(not FileAccess.file_exists(SaveManager.LEGACY_PATH), "迁移成功后旧文件应删除")

    for slot in SaveManager.ALL_SLOTS:
        SaveManager.delete_slot(String(slot))
    _remove_raw(SaveManager.LEGACY_PATH)
    _remove_raw(SaveManager.LEGACY_BACKUP_PATH)
    _restore_saves(snapshot)


func _snapshot_saves() -> Dictionary:
    var paths: Array = ["user://save_slot1.json", "user://save_slot1.legacy.json"]
    for slot in SaveManager.ALL_SLOTS:
        var path := SaveManager.slot_path(String(slot))
        paths.append(path)
        paths.append(path + ".bak")
        paths.append(path + ".tmp")
    var snapshot := {}
    for path in paths:
        snapshot[String(path)] = _read_raw(String(path))
    return snapshot


func _restore_saves(snapshot: Dictionary) -> void:
    for path in snapshot.keys():
        var text = snapshot[path]
        if text == null:
            _remove_raw(String(path))
        else:
            _write_raw(String(path), String(text))


func _read_raw(path: String):
    if not FileAccess.file_exists(path):
        return null
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return null
    var text := file.get_as_text()
    file.close()
    return text


func _write_raw(path: String, text: String) -> bool:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(text)
    file.close()
    return true


func _remove_raw(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_market_deterministic() -> void:
    var first := Economy.market_price("pill_huiling_1", 10, 777)
    var second := Economy.market_price("pill_huiling_1", 10, 777)
    _check(first == second, "同一天同种子的市价应一致")
    _check(first >= 1, "市价应至少为 1")


func _test_rng_parity() -> void:
    var rng := GameRng.new("price|pill_huiling_1|1|777")
    var expected: Array = [0.9124447412323207, 0.08350220788270235, 0.8459180118516088]
    for value in expected:
        _check(abs(rng.randf() - float(value)) < 1e-9, "Godot RNG 应与 Web mulberry32 一致")
    var event_rng := GameRng.new("events|1|777")
    _check(abs(event_rng.randf() - 0.1139998659491539) < 1e-9, "事件随机流应与 Web 一致")


func _test_auto_restock() -> void:
    GameState.new_game(60001)
    GameState.money = 10000
    GameState.inventory["pill_huiling_1"] = 0
    GameState.today["byCategory"] = {"pill": 2}
    var report := GameState.end_day()
    var spent := int(report.get("restock", 0))
    _check(spent > 0, "日结应按昨日销量自动补货")
    _check(GameState.stock_of("pill_huiling_1") > 0, "补货后丹药应有库存")
    _check(GameState.money < 10000, "补货应扣灵石")
    _check(int(GameState.last_sales.get("pill", 0)) == 2, "昨日销量应记录丹药 2 件")


func _test_upgrade() -> void:
    GameState.new_game(61001)
    GameState.money = 5000
    GameState.cultivation = 200
    var result := Economy.upgrade_shop(GameState, Data.goods.values(), Data.shop_levels)
    _check(bool(result.get("ok", false)), "灵石与修为足够时应能升级")
    _check(GameState.shop_level == 2, "升级后铺子应为 Lv.2")
    _check(GameState.cap_for() == 5, "Lv.2 库存上限应为 5")
    _check(GameState.money <= 4200, "升级应扣 800 灵石")


func _find_customer(customer_id: String) -> Dictionary:
    for customer in Data.customers:
        if customer is Dictionary and String(customer.get("id", "")) == customer_id:
            return customer
    return {}


func _test_queue_levels() -> void:
    var golden := _find_customer("cust_golden_01")
    _check(not golden.is_empty(), "应能找到金丹顾客模板")
    _check(CustomerAI.weight_at(golden, 1) == 0.0, "Lv.1 不应出现金丹客")
    _check(CustomerAI.weight_at(golden, 5) > 0.0, "Lv.5 应出现金丹客")

    var queue_lv1 := CustomerAI.build_queue(3, 90001, 1, Data.shop_levels)
    _check(queue_lv1.size() >= 3, "Lv.1 每天至少 3 位客人，实际 %d" % queue_lv1.size())
    var only_qi := true
    for guest in queue_lv1:
        if guest is Dictionary and String((guest as Dictionary).get("realm_tier", "qi")) != "qi":
            only_qi = false
    _check(only_qi, "Lv.1 客流应只有练气客")

    var queue_lv5 := CustomerAI.build_queue(3, 90001, 5, Data.shop_levels)
    _check(queue_lv5.size() >= 8, "Lv.5 每天至少 8 位客人，实际 %d" % queue_lv5.size())
    var mix := CustomerAI.crowd_mix(Data.customers, 5)
    var mix_total := int(mix.get("qi", 0)) + int(mix.get("foundation", 0)) + int(mix.get("golden", 0)) + int(mix.get("nascent", 0))
    _check(mix_total >= 99 and mix_total <= 101, "客群占比应约等于 100，实际 %d" % mix_total)


func _test_queue_region_mods() -> void:
    var base_queue := CustomerAI.build_queue(5, 91000, 1, Data.shop_levels)
    var wait_queue := CustomerAI.build_queue(5, 91000, 1, Data.shop_levels, 2)
    _check(base_queue.size() == wait_queue.size(), "伙计等待加成不应改变客人数")
    if not base_queue.is_empty() and not wait_queue.is_empty():
        _check(
            int((wait_queue[0] as Dictionary).get("wait_left", 0)) == int((base_queue[0] as Dictionary).get("wait_left", 0)) + 2,
            "每位客人等待上限应 +2",
        )

    var plain_queue := CustomerAI.build_queue(5, 91000, 1, Data.shop_levels)
    var region_queue := CustomerAI.build_queue(5, 91000, 1, Data.shop_levels, 0, {
        "customerModifier": 1.1, "budgetModifier": 1.2,
    })
    var plain_budget := 0
    for guest in plain_queue:
        plain_budget += int((guest as Dictionary).get("budget", 0))
    var region_budget := 0
    for guest in region_queue:
        region_budget += int((guest as Dictionary).get("budget", 0))
    _check(region_budget > plain_budget, "地区预算修正应提高客群预算")


func _test_restock_quote() -> void:
    GameState.new_game(62001)
    GameState.money = 50
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        if Economy.is_available(GameState, Data.get_goods(key)):
            GameState.inventory[key] = 0
    var quote := Economy.restock_quote(GameState, Data.goods.values(), Data.shop_levels)
    _check(int(quote.get("cost", -1)) <= 50, "预算不足时报价不应超过现金")
    _check(int(quote.get("fullCost", 0)) > 0, "全补满应有成本")
    _check(not bool(quote.get("affordable", true)), "50 灵石不应能全补满")


func _test_basket_trade() -> void:
    GameState.new_game(70001)
    var customer := _find_customer("cust_scattered_01").duplicate(true)
    customer["budget"] = 500
    customer["patience_left"] = 3
    customer["annoyed"] = 0
    var items: Array = [{"id": "pill_huiling_1"}, {"id": "talisman_ningshen_1"}]
    var value := Trade.basket_value(customer, items, 10)
    _check(value > 0.0, "整单心理价应大于 0")
    _check(Trade.basket_total_at_market(items, 3, 70001) > 0, "整单市价应大于 0")

    var accept := Trade.evaluate_basket(customer, items, 1, 10)
    _check(String(accept.get("result", "")) == "accept", "1 灵石应整单接受")

    var reject := Trade.evaluate_basket(customer, items, int(value * 2.0) + 100, 10)
    _check(String(reject.get("result", "")) == "reject", "远超心理价应拒绝")

    var poor := customer.duplicate(true)
    poor["budget"] = 1
    var cannot := Trade.evaluate_basket(poor, items, 1, 10)
    _check(String(cannot.get("result", "")) == "cannot_afford", "预算低于成本应买不起")

    var wrong: Array = [{"id": "weapon_qingfeng_1"}]
    var not_needed := Trade.evaluate_basket(customer, wrong, 1, 10)
    _check(String(not_needed.get("result", "")) == "not_needed", "不要的品类应拒绝")


func _test_basket_settle() -> void:
    GameState.new_game(70002)
    var money_before := GameState.money
    var stock_pill := GameState.stock_of("pill_huiling_1")
    var stock_talisman := GameState.stock_of("talisman_ningshen_1")
    var items: Array = [{"id": "pill_huiling_1"}, {"id": "talisman_ningshen_1"}]
    GameState.record_basket_deal(items, 100)
    _check(GameState.money == money_before + 100, "整单成交后灵石应增加总价")
    _check(GameState.stock_of("pill_huiling_1") == stock_pill - 1, "整单成交应扣丹药库存")
    _check(GameState.stock_of("talisman_ningshen_1") == stock_talisman - 1, "整单成交应扣符箓库存")
    _check(int(GameState.today.get("revenue", 0)) == 100, "整单营业额应等于总价")
    _check(int(GameState.today.get("deals", 0)) == 2, "整单应按件数记 2 单")


func _test_manual_restock() -> void:
    GameState.new_game(80001)
    GameState.money = 10000
    GameState.inventory["pill_huiling_1"] = 0
    var plan := {"pill_huiling_1": 2}
    var spent := Economy.restock_manual(GameState, plan, Data.goods.values(), Data.shop_levels)
    _check(GameState.stock_of("pill_huiling_1") == 2, "手动进货后库存应为 2")
    _check(spent == 2 * int(Data.get_goods("pill_huiling_1").get("cost", 0)), "进货花费应按单价计算")
    _check(GameState.money == 10000 - spent, "进货应扣灵石")

    GameState.inventory["pill_huiling_1"] = GameState.cap_for() - 1
    var capped := Economy.restock_manual(
        GameState, {"pill_huiling_1": 99}, Data.goods.values(), Data.shop_levels,
    )
    _check(GameState.stock_of("pill_huiling_1") == GameState.cap_for(), "手动进货不应超过库存上限")
    _check(capped > 0, "补最后 1 件也应花钱")


func _test_peddler_trade() -> void:
    GameState.new_game(81001)
    GameState.money = 1000
    GameState.inventory["pill_huiling_1"] = 0
    var peddler := {
        "name": "测试行商",
        "uid": "1-peddler",
        "barter": true,
        "items": [
            {"goodsId": "pill_huiling_1", "price": 10, "authenticity": "fake", "haggleTried": false},
        ],
    }
    var bought := Peddler.buy(GameState, peddler, 0)
    _check(bool(bought.get("ok", false)), "行商买货应成功")
    _check(GameState.money == 990, "买货应扣 10 灵石")
    _check(GameState.stock_of("pill_huiling_1") == 1, "买到的货应进库存")
    _check(int(GameState.suspect.get("pill_huiling_1", 0)) == 1, "买到赝品应记一次嫌疑")
    _check((peddler.get("items", []) as Array).is_empty(), "买走后行商货应减少")

    GameState.new_game(81002)
    var haggle_peddler := {
        "name": "测试行商",
        "uid": "2-peddler",
        "items": [
            {"goodsId": "pill_huiling_1", "price": 100, "authenticity": "genuine", "haggleTried": false},
        ],
    }
    var haggle_result := Peddler.haggle(GameState, haggle_peddler, 0)
    _check(bool(haggle_result.get("ok", false)) or bool(haggle_result.get("refused", false)), "砍价应给出成功或拒绝")
    var second := Peddler.haggle(GameState, haggle_peddler, 0)
    _check(not bool(second.get("ok", false)), "同一件货只能砍一次")

    GameState.new_game(81003)
    GameState.inventory["pill_huiling_1"] = 2
    var barter_peddler := {
        "name": "测试行商",
        "uid": "3-peddler",
        "items": [
            {"goodsId": "talisman_ningshen_1", "price": 1, "authenticity": "genuine", "haggleTried": false},
        ],
    }
    var barter := Peddler.apply_barter(
        GameState, barter_peddler, 0, "pill_huiling_1", Data.goods.values(),
    )
    _check(bool(barter.get("ok", false)), "以物易物应成功")
    _check(GameState.stock_of("pill_huiling_1") == 1, "换货应扣自己一件")
    _check(GameState.stock_of("talisman_ningshen_1") == 4, "换货应得对方一件")


func _test_exposure() -> void:
    GameState.new_game(82001)
    GameState.suspect["pill_huiling_1"] = 1
    var exposed := false
    for i in 50:
        var result := GameState.exposure_check("pill_huiling_1")
        if bool(result.get("exposed", false)):
            exposed = true
            break
    _check(exposed, "赝品多次报价应至少被识破一次")
    _check(GameState.reputation < 10, "识破赝品应扣声望")


func _test_employees() -> void:
    GameState.new_game(90001)
    GameState.shop_level = 2
    GameState.cultivation = 200
    GameState.money = 5000
    _check(GameState.time_slots_for() == 4, "无伙计应有 4 个时辰")
    var hire := Employees.hire(GameState, Data.get_employee("emp_clerk_01"), Data.shop_levels)
    _check(bool(hire.get("ok", false)), "Lv.2 应能雇伙计")
    _check(GameState.employees.size() == 1, "雇员数应为 1")
    _check(GameState.money == 4940, "雇伙计应扣 60 灵石")
    _check(GameState.time_slots_for() == 5, "1 名伙计应让时辰上限到 5")
    _check(GameState.time_left == 5, "雇伙计当天应多 1 个时辰")

    var guard := Employees.hire(GameState, Data.get_employee("emp_guard_01"), Data.shop_levels)
    _check(bool(guard.get("ok", false)), "Lv.2 应能雇护卫")
    var third := Employees.hire(GameState, Data.get_employee("emp_clerk_02"), Data.shop_levels)
    _check(not bool(third.get("ok", false)), "Lv.2 槽位 2 已满，不能继续雇")

    var fire := Employees.fire(GameState, "emp_clerk_01")
    _check(bool(fire.get("ok", false)), "应能解雇伙计")
    _check(int(fire.get("severance", 0)) == 25, "解雇补偿应为 1 天工资 25")
    _check(GameState.time_slots_for() == 4, "解雇后时辰上限回到 4")


func _test_employee_bonuses() -> void:
    GameState.new_game(91001)
    GameState.shop_level = 1
    GameState.money = 5000
    var high := Data.get_employee("emp_alchemist_03").duplicate(true)
    high["unlock_shop_level"] = 1
    var rejected := Employees.hire(GameState, high, Data.shop_levels, Data.employee_traits)
    _check(not bool(rejected.get("ok", true)), "修为超过铺子上限不应能雇")
    _check(String(rejected.get("reason", "")).contains("最多可招"), "修为超限应提示可招上限")

    var clerk := Employees.hire(GameState, Data.get_employee("emp_clerk_01"), Data.shop_levels, Data.employee_traits)
    _check(bool(clerk.get("ok", false)), "Lv.1 应能雇到伙计")
    var hired: Dictionary = GameState.employees[0]
    _check(int(hired.get("realm_index", -1)) == 3, "雇员应带修为索引")
    _check((hired.get("traits", []) as Array).size() == 1, "雇员特性应解析为对象")
    _check(Employees.sales_total(GameState) == 3, "伙计售卖 2 + 嘴甜 1 应为 3")
    _check(abs(Employees.sales_budget_bonus(GameState) - 0.03) < 0.0001, "售卖预算加成应为 3%")
    _check(Employees.queue_wait_bonus(GameState) == 1, "1 名伙计等待加成为 1")
    _check(GameState.time_slots_for() == 5, "Lv.1 雇伙计后时辰上限应为 5")

    GameState.new_game(91002)
    GameState.shop_level = 2
    GameState.money = 5000
    Employees.hire(GameState, Data.get_employee("emp_guard_01"), Data.shop_levels)
    var base_defense := EventsSystem.defense_score(GameState, Data.sects)
    GameState.new_game(91002)
    GameState.shop_level = 2
    GameState.money = 5000
    Employees.hire(GameState, Data.get_employee("emp_guard_01"), Data.shop_levels, Data.employee_traits)
    _check(EventsSystem.defense_score(GameState, Data.sects) == base_defense + 3, "皮糙肉厚应让护卫防御 +3")

    GameState.new_game(91003)
    GameState.shop_level = 3
    GameState.money = 20000
    Crafting.build(GameState, "alchemy", Data.buildings)
    var alchemist := Employees.hire(
        GameState, Data.get_employee("emp_alchemist_01"), Data.shop_levels, Data.employee_traits)
    _check(bool(alchemist.get("ok", false)), "Lv.3 应能雇炼丹师")
    var employee: Dictionary = alchemist.get("employee", {})
    Crafting.assign_employee(GameState, String(employee.get("id", "")), "alchemy", Data.buildings)
    var recipe: Dictionary = {}
    for item in Data.recipes:
        if item is Dictionary and String(item.get("building", "")) == "alchemy":
            recipe = item
            break
    _check(not recipe.is_empty(), "应存在炼丹配方")
    var base := float(recipe.get("success", 0.0))
    var chance := Crafting.success_chance(recipe, employee, "alchemy")
    _check(chance > base + 0.07, "炼制 3 + 手稳应把成功率提高 7.5% 以上")
    _check(abs(Crafting.extra_output_chance(employee) - 0.105) < 0.0001, "炼制 3 的额外产出概率应为 10.5%")

    GameState.new_game(91005)
    GameState.shop_level = 2
    GameState.money = 10000
    var trainee := Employees.hire(
        GameState, Data.get_employee("emp_clerk_01"), Data.shop_levels, Data.employee_traits)
    var trainee_employee: Dictionary = trainee.get("employee", {})
    _check(int(Employees.train_cost(trainee_employee, Data.employee_levels)) == 90, "1 级售卖 2 的培养费应为 90")
    var sales_before := int(trainee_employee.get("sales", 0))
    var train := Employees.train(GameState, String(trainee_employee.get("id", "")), Data.employee_levels)
    _check(bool(train.get("ok", false)), "应能培养伙计")
    _check(int(trainee_employee.get("sales", 0)) == sales_before + 1, "培养应提高主属性")
    _check(int(trainee_employee.get("exp", 0)) == 10, "培养应加 10 经验")
    _check(not bool(Employees.train(GameState, String(trainee_employee.get("id", "")), Data.employee_levels).get("ok", true)), "每人每天只能培养一次")

    trainee_employee["sales"] = 5
    trainee_employee["trainedToday"] = false
    _check(not bool(Employees.train(GameState, String(trainee_employee.get("id", "")), Data.employee_levels).get("ok", true)), "达到当前等级上限不应继续培养")

    GameState.new_game(91006)
    GameState.shop_level = 2
    GameState.money = 10000
    var leveler := Employees.hire(
        GameState, Data.get_employee("emp_clerk_01"), Data.shop_levels, Data.employee_traits)
    var level_employee: Dictionary = leveler.get("employee", {})
    level_employee["exp"] = 60
    var promotions := Employees.sync_levels(GameState, Data.employee_levels)
    _check(int(level_employee.get("level", 0)) == 3, "60 经验应升到 Lv.3")
    _check(int(level_employee.get("wage", 0)) == 31, "Lv.3 工资应为 31")
    _check(promotions.size() == 1, "升级应报告晋升")
    _check(int(Employees.level_info(level_employee, Data.employee_levels).get("attrCap", 0)) == 6, "Lv.3 属性上限应为 6")

    GameState.new_game(91007)
    GameState.shop_level = 2
    GameState.money = 10000
    var promoter := Employees.hire(
        GameState, Data.get_employee("emp_clerk_01"), Data.shop_levels, Data.employee_traits)
    var promo_employee: Dictionary = promoter.get("employee", {})
    promo_employee["exp"] = 14
    var promo_report := GameState.end_day()
    _check(int(promo_employee.get("level", 0)) == 2, "日结在岗经验应触发升级")
    _check((promo_report.get("employeePromotions", []) as Array).size() == 1, "日结报告应记录晋升")
    _check(not bool(promo_employee.get("trainedToday", true)), "日结应重置培养标记")

    GameState.new_game(91008)
    GameState.shop_level = 2
    GameState.money = 10000
    var guard_hire := Employees.hire(
        GameState, Data.get_employee("emp_guard_01"), Data.shop_levels, Data.employee_traits)
    var guard_employee: Dictionary = guard_hire.get("employee", {})
    guard_employee["level"] = 3
    _check(Employees.guard_level_defense(GameState) == 2, "护卫等级防御应为等级 - 1")

    GameState.new_game(91004)
    GameState.shop_level = 5
    GameState.money = 50000
    Employees.hire(GameState, Data.get_employee("emp_clerk_04"), Data.shop_levels, Data.employee_traits)
    var plain := CustomerAI.build_queue(3, 4242, 5, Data.shop_levels)
    var boosted := CustomerAI.build_queue(
        3, 4242, 5, Data.shop_levels, 0, {}, Employees.sales_budget_bonus(GameState))
    var plain_total := 0
    var boosted_total := 0
    for item in plain:
        if item is Dictionary:
            plain_total += int(item.get("budget", 0))
    for item in boosted:
        if item is Dictionary:
            boosted_total += int(item.get("budget", 0))
    _check(boosted_total > plain_total, "售卖加成应提高客群预算")


func _test_time_queue() -> void:
    GameState.new_game(90002)
    GameState.shop_level = 2
    GameState.cultivation = 200
    var queue := CustomerAI.build_queue(1, 90002, 2, Data.shop_levels)
    if queue.is_empty():
        _check(false, "测试队列不应为空")
        return
    var guest: Dictionary = queue[0]
    guest["wait_left"] = 1
    GameState.time_left = 1
    var result := Employees.advance_time(GameState, [guest], Data.goods.values())
    _check(bool(result.get("ok", false)), "有时辰时应能消耗")
    _check(GameState.time_left == 0, "消耗后时辰应为 0")
    _check(int(result.get("left", 0)) == 1, "没有伙计，等待归零的客人应离开")
    var again := Employees.advance_time(GameState, [], Data.goods.values())
    _check(not bool(again.get("ok", false)), "时辰用尽后不能再消耗")


func _test_wages() -> void:
    GameState.new_game(90003)
    GameState.shop_level = 2
    GameState.cultivation = 200
    GameState.money = 5000
    Employees.hire(GameState, Data.get_employee("emp_clerk_01"), Data.shop_levels)
    GameState.money = 10
    var first := GameState.end_day()
    _check(int(first.get("wages", -1)) == 0, "钱不够时工资应为 0")
    _check(int(first.get("wageShortfall", 0)) == 25, "欠薪应为 25")
    _check(int((GameState.employees[0] as Dictionary).get("unpaidDays", 0)) == 1, "欠薪天数应为 1")

    GameState.end_day()
    var third := GameState.end_day()
    _check(GameState.employees.is_empty(), "连续 3 天欠薪应离职")
    _check((third.get("quit", []) as Array).size() == 1, "日结报告应记录离职")


func _test_crafting() -> void:
    _check(String(Data.get_building("alchemy").get("name", "")) == "炼丹房", "炼丹建筑应命名为炼丹房")
    _check(String(Data.get_building("forge").get("name", "")) == "炼器房", "炼器建筑应命名为炼器房")

    GameState.new_game(100001)
    GameState.shop_level = 1
    GameState.money = 20000
    var blocked := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(not bool(blocked.get("ok", true)), "铺子 Lv.1 不应能建炼丹房")
    _check(String(blocked.get("reason", "")).contains("Lv.2"), "铺子等级不足应提示所需等级")

    GameState.shop_level = 3
    GameState.money = 100
    var poor := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(not bool(poor.get("ok", true)), "灵石不足不应能建炼丹房")

    GameState.money = 20000
    var build := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(bool(build.get("ok", false)), "Lv.3 应能建炼丹房")
    _check(int(GameState.production["alchemy"].get("level", 0)) == 1, "炼丹房应为 Lv.1")
    _check(GameState.money == 19200, "建炼丹房应扣 800")

    var juqi := Data.get_recipe("recipe_juqi_1")
    var gate := Crafting.can_start_recipe(GameState, juqi, Data.goods.values(), Data.buildings)
    _check(not bool(gate.get("ok", true)), "炼丹房 Lv.1 不应能炼聚气散")
    _check(String(gate.get("reason", "")).contains("Lv.2"), "未解锁配方应提示所需等级")

    var up2 := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(bool(up2.get("ok", false)), "炼丹房应能升到 Lv.2")
    GameState.inventory["herb_lingzhi_1"] = 2
    GameState.inventory["herb_qingxin_1"] = 2
    var unlocked := Crafting.can_start_recipe(GameState, juqi, Data.goods.values(), Data.buildings)
    _check(bool(unlocked.get("ok", false)), "炼丹房 Lv.2 应解锁聚气散")

    GameState.money = 20000
    var forge1 := Crafting.build(GameState, "forge", Data.buildings)
    var forge2 := Crafting.build(GameState, "forge", Data.buildings)
    _check(bool(forge1.get("ok", false)) and bool(forge2.get("ok", false)), "炼器房应能升到 Lv.2")
    _check(int(GameState.production["forge"].get("level", 0)) == 2, "炼器房应记录 Lv.2")
    var chitong := Data.get_recipe("recipe_chitong_1")
    GameState.inventory["material_tongjing_1"] = 4
    GameState.inventory["material_lingquan_1"] = 1
    var artifact_check := Crafting.can_start_recipe(GameState, chitong, Data.goods.values(), Data.buildings)
    _check(bool(artifact_check.get("ok", false)), "炼器房 Lv.2 应解锁赤铜小钟")
    _check(
        String(Data.get_goods(String(chitong.get("output", ""))).get("category", "")) == "artifact",
        "赤铜小钟应属于法器（法宝）品类",
    )

    GameState.shop_level = 5
    GameState.money = 500000
    var up3 := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(bool(up3.get("ok", false)), "炼丹房应能升到 Lv.3")
    var jiuzhuan := Data.get_recipe("recipe_jiuzhuan_1")
    var gate4 := Crafting.can_start_recipe(GameState, jiuzhuan, Data.goods.values(), Data.buildings)
    _check(not bool(gate4.get("ok", true)), "炼丹房 Lv.3 不应能炼九转还魂丹")
    _check(String(gate4.get("reason", "")).contains("Lv.4"), "九转还魂丹应提示需 Lv.4")

    var up4 := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(bool(up4.get("ok", false)), "炼丹房应能升到 Lv.4")
    _check(int(GameState.production["alchemy"].get("level", 0)) == 4, "炼丹房应记录 Lv.4")
    _check(Crafting.building_slots(GameState, "alchemy", Data.buildings) == 4, "Lv.4 应有 4 个生产槽")
    GameState.inventory["herb_jiuye_1"] = 1
    GameState.inventory["herb_zizhi_1"] = 1
    GameState.inventory["material_lingquan_1"] = 1
    var jiuzhuan_ok := Crafting.can_start_recipe(GameState, jiuzhuan, Data.goods.values(), Data.buildings)
    _check(bool(jiuzhuan_ok.get("ok", false)), "炼丹房 Lv.4 应解锁九转还魂丹")

    var up5 := Crafting.build(GameState, "alchemy", Data.buildings)
    _check(bool(up5.get("ok", false)), "炼丹房应能升到 Lv.5")
    _check(int(GameState.production["alchemy"].get("level", 0)) == 5, "炼丹房应记录 Lv.5")
    _check(Crafting.building_slots(GameState, "alchemy", Data.buildings) == 5, "Lv.5 应有 5 个生产槽")
    _check(Crafting.next_building_level(GameState, "alchemy", Data.buildings).is_empty(), "炼丹房 Lv.5 后应无下一级")

    var forge3 := Crafting.build(GameState, "forge", Data.buildings)
    var forge4 := Crafting.build(GameState, "forge", Data.buildings)
    _check(bool(forge3.get("ok", false)) and bool(forge4.get("ok", false)), "炼器房应能升到 Lv.4")
    _check(Crafting.building_slots(GameState, "forge", Data.buildings) == 4, "炼器房 Lv.4 应有 4 个生产槽")
    var jiuxiao := Data.get_recipe("recipe_jiuxiao_1")
    var gate5 := Crafting.can_start_recipe(GameState, jiuxiao, Data.goods.values(), Data.buildings)
    _check(not bool(gate5.get("ok", true)), "炼器房 Lv.4 不应能炼九霄环佩")

    var forge5 := Crafting.build(GameState, "forge", Data.buildings)
    _check(bool(forge5.get("ok", false)), "炼器房应能升到 Lv.5")
    _check(int(GameState.production["forge"].get("level", 0)) == 5, "炼器房应记录 Lv.5")
    _check(Crafting.building_slots(GameState, "forge", Data.buildings) == 5, "炼器房 Lv.5 应有 5 个生产槽")
    GameState.inventory["material_xingchen_1"] = 2
    GameState.inventory["material_lingquan_1"] = 4
    GameState.inventory["herb_ninglu_1"] = 2
    var jiuxiao_ok := Crafting.can_start_recipe(GameState, jiuxiao, Data.goods.values(), Data.buildings)
    _check(bool(jiuxiao_ok.get("ok", false)), "炼器房 Lv.5 应解锁九霄环佩")
    _check(
        String(Data.get_goods(String(jiuxiao.get("output", ""))).get("category", "")) == "artifact",
        "九霄环佩应属于法器（法宝）品类",
    )

    var hire := Employees.hire(GameState, Data.get_employee("emp_alchemist_01"), Data.shop_levels)
    _check(bool(hire.get("ok", false)), "Lv.3 应能雇炼丹师")
    var assign := Crafting.assign_employee(GameState, "emp_alchemist_01", "alchemy", Data.buildings)
    _check(bool(assign.get("ok", false)), "炼丹师应能派驻炼丹房")

    var recipe := {
        "id": "test_recipe", "name": "测试丹", "building": "alchemy", "level": 1,
        "inputs": {}, "output": "pill_huiling_1", "output_count": 1,
        "success": 1.0, "days": 1, "wage": 0,
    }
    GameState.inventory["pill_huiling_1"] = 0
    var start := Crafting.start_recipe(GameState, recipe, Data.goods.values(), Data.buildings)
    _check(bool(start.get("ok", false)), "材料足够时应能开工")
    _check(Crafting.slots_used(GameState, "alchemy") == 1, "开工后应占 1 个生产槽")

    var results := Crafting.advance_production(
        GameState, Data.goods.values(), Data.shop_levels, [recipe], Data.buildings,
    )
    _check(results.size() == 1, "日结应推进 1 个生产任务")
    _check(bool((results[0] as Dictionary).get("ok", false)), "成功率 100% 应出炉")
    _check(GameState.stock_of("pill_huiling_1") >= 1, "出炉后应增加成品库存")
    _check(Crafting.slots_used(GameState, "alchemy") == 0, "出炉后生产槽应释放")


func _test_sect() -> void:
    GameState.new_game(101001)
    GameState.shop_level = 3
    GameState.money = 10000
    var preview := Sect.tax_preview(GameState, Data.sects)
    _check(int(preview.get("daysLeft", 0)) == 29, "第 1 天距缴税应为 29 天")
    _check(int(preview.get("tax", 0)) > 0, "税预览应大于 0")

    GameState.day = 30
    GameState.today["revenue"] = 2000
    var settled := Sect.settle_tax(GameState, Data.goods.values(), Data.sects)
    _check(int(settled.get("taxPaid", 0)) > 0, "第 30 天应缴税")
    _check(int(GameState.sect.get("nextTaxDay", 0)) == 60, "下次缴税应推迟 30 天")
    _check(int(GameState.sect.get("monthRevenue", -1)) == 0, "缴税后月营收应清零")

    GameState.new_game(101002)
    GameState.realm_index = 15
    GameState.day = 30
    GameState.today["revenue"] = 2000
    var exempt := Sect.settle_tax(GameState, Data.goods.values(), Data.sects)
    _check(bool(exempt.get("taxExempt", false)), "元婴初期应豁免")
    _check(int(exempt.get("taxPaid", -1)) == 0, "豁免时不应扣税")

    GameState.new_game(101003)
    GameState.shop_level = 2
    GameState.money = 1000
    var switched := Sect.switch_sect(GameState, "sect_sanxiu", Data.sects)
    _check(bool(switched.get("ok", false)), "Lv.2 应能改投")
    _check(String(GameState.sect.get("id", "")) == "sect_sanxiu", "改投后宗门应变化")
    _check(GameState.money == 500, "改投应扣 500")
    var again := Sect.switch_sect(GameState, "sect_wantong", Data.sects)
    _check(not bool(again.get("ok", false)), "只能改投一次")

    GameState.new_game(101004)
    GameState.realm_index = 16
    var offer := Sect.refresh_support(GameState, Data.goods.values(), Data.sects)
    _check(not offer.is_empty(), "元婴中期应刷新宗门供货")
    GameState.money = 10000
    var stock_before := GameState.stock_of(String(offer.get("goodsId", "")))
    var bought := Sect.buy_support(GameState, Data.goods.values(), Data.shop_levels, Data.sects)
    _check(bool(bought.get("ok", false)), "宗门供货应能购买")
    _check(GameState.stock_of(String(offer.get("goodsId", ""))) == stock_before + 1, "购买后库存应 +1")

    GameState.sect["debt"] = 500
    GameState.money = 200
    var paid := Sect.pay_debt(GameState)
    _check(bool(paid.get("ok", false)), "有欠税时应能补缴")
    _check(int(GameState.sect.get("debt", 0)) == 300, "补缴后应剩 300 欠税")


func _test_events() -> void:
    GameState.new_game(102001)
    var found: Dictionary = {}
    for i in 200:
        GameState.day = i + 1
        GameState.events = {"pending": [], "history": []}
        var rolled := EventsSystem.roll_daily(GameState, Data.events, Data.shop_levels, Data.sects)
        if not rolled.is_empty():
            found = rolled[0]
            break
    _check(not found.is_empty(), "200 天内应至少触发一次骚扰事件")

    GameState.new_game(102002)
    GameState.money = 1000
    GameState.events = {
        "pending": [{
            "uid": "e1", "type": "rumor", "title": "测试流言", "desc": "",
            "severity": 1, "pay_cost_base": 100, "pay_cost_per_level": 0,
            "money_loss_base": 0, "money_loss_per_level": 0,
            "rep_loss_base": 0, "rep_loss_per_level": 0, "targetEmployeeId": "",
        }],
        "history": [],
    }
    var resolved := EventsSystem.resolve(GameState, "e1", "pay", Data.sects, Data.shop_levels)
    _check(bool(resolved.get("ok", false)), "应能花钱消灾")
    _check(GameState.money == 900, "花钱消灾应扣 100")
    _check((GameState.events.get("pending", []) as Array).is_empty(), "处理后待办应清空")
    _check((GameState.events.get("history", []) as Array).size() == 1, "应写入事件历史")

    GameState.new_game(102003)
    var low_score := EventsSystem.defense_score(GameState, Data.sects)
    GameState.shop_level = 2
    Employees.hire(GameState, Data.get_employee("emp_guard_01"), Data.shop_levels)
    var high_score := EventsSystem.defense_score(GameState, Data.sects)
    _check(high_score > low_score, "雇护卫应提高防御值")

    GameState.new_game(102004)
    var chance_low := EventsSystem.daily_chance(GameState)
    GameState.realm_index = 16
    var chance_high := EventsSystem.daily_chance(GameState)
    _check(chance_high < chance_low, "高修为应降低事件触发率")


func _test_event_catalog() -> void:
    # M13-1：事件从 4 条扩到 20 条，纯数据扩容，不新增 type（D4/D5）。
    _check(Data.events.size() == 24, "事件应为 24 条，实际 %d" % Data.events.size())

    var allowed_types := ["rumor", "pricewar", "extort", "poach"]
    var seen_ids: Dictionary = {}
    var type_count: Dictionary = {}
    var min_level_cover: Dictionary = {}
    var max_level := 0
    for row in Data.events:
        _check(row is Dictionary, "事件条目应为对象")
        if not (row is Dictionary):
            continue
        var item: Dictionary = row
        var event_id := String(item.get("id", ""))
        _check(not event_id.is_empty() and not seen_ids.has(event_id), "事件 id 应唯一且非空：%s" % event_id)
        seen_ids[event_id] = true

        var event_type := String(item.get("type", ""))
        _check(allowed_types.has(event_type), "%s 的 type 应属于现有 4 种：%s" % [event_id, event_type])
        type_count[event_type] = int(type_count.get(event_type, 0)) + 1

        _check(not String(item.get("title", "")).is_empty(), "%s 缺少标题" % event_id)
        _check(not String(item.get("desc", "")).is_empty(), "%s 缺少描述" % event_id)
        _check(int(item.get("weight", 0)) >= 1, "%s 权重应 ≥ 1" % event_id)
        _check(int(item.get("severity", 0)) >= 1 and int(item.get("severity", 0)) <= 3, "%s 严重度应在 1~3" % event_id)
        _check(int(item.get("min_shop_level", 1)) >= 1, "%s 最低店铺等级应 ≥ 1" % event_id)
        _check(int(item.get("min_shop_level", 1)) <= 5, "%s 最低店铺等级应 ≤ 5" % event_id)
        var target := String(item.get("target", "none"))
        _check(target == "none" or target == "employee", "%s 的 target 应合法：%s" % [event_id, target])

        # 每种 type 至少要有一条损失口径，否则处理失败时无效果。
        if event_type == "rumor":
            _check(int(item.get("rep_loss_base", 0)) + int(item.get("rep_loss_per_level", 0)) > 0, "%s 流言应有声望损失" % event_id)
        elif event_type == "pricewar" or event_type == "extort":
            _check(int(item.get("money_loss_base", 0)) + int(item.get("money_loss_per_level", 0)) > 0, "%s 应有金钱损失" % event_id)
        elif event_type == "poach":
            _check(target == "employee", "%s 挖角事件的 target 应为 employee" % event_id)

        var level := int(item.get("min_shop_level", 1))
        min_level_cover[level] = int(min_level_cover.get(level, 0)) + 1
        max_level = maxi(max_level, level)

    # 4 种 type 都要有扩充，避免全靠单一 type 凑数。
    for event_type in allowed_types:
        _check(int(type_count.get(event_type, 0)) >= 3, "%s 类事件应 ≥ 3 条，实际 %d" % [event_type, int(type_count.get(event_type, 0))])
    # 等级覆盖：Lv.1 要有足够多事件（新手期不空转），最高档也要有内容。
    _check(int(min_level_cover.get(1, 0)) >= 6, "Lv.1 可用事件应 ≥ 6 条，实际 %d" % int(min_level_cover.get(1, 0)))
    _check(max_level == 5, "事件应覆盖到 Lv.5，实际最高 %d" % max_level)

    # 原 4 条事件必须保留（老存档历史里引用了这些 id）。
    for legacy_id in ["evt_rumor", "evt_pricewar", "evt_extort", "evt_poach"]:
        _check(seen_ids.has(legacy_id), "原有事件 %s 应保留" % legacy_id)


func _test_auction() -> void:
    GameState.new_game(110001)
    GameState.shop_level = 4
    GameState.cultivation = 2500
    GameState.day = 30
    GameState.money = 100000
    var lots := Auction.refresh_auctions(GameState, Data.auctions, Data.goods.values(), Data.shop_levels)
    _check(lots.size() == 3, "Lv.4 第 30 天应生成 3 件拍品")

    var lot: Dictionary = GameState.auction["lots"][0]
    lot["rivalCap"] = 0
    var goods_id := String(lot.get("goodsId", ""))
    GameState.inventory[goods_id] = 0
    var bid := Auction.bid(GameState, 0, Data.goods.values(), Data.shop_levels)
    _check(bool(bid.get("won", false)), "出价高于对手上限应拍得")
    _check(String((GameState.auction["lots"][0] as Dictionary).get("status", "")) == "won", "拍得后状态应为 won")
    _check(GameState.stock_of(goods_id) == 1, "拍得后库存应 +1")
    _check(int(GameState.totals.get("auctionSpend", 0)) > 0, "应记录拍卖支出")
    _check(int(GameState.totals.get("auctionWins", 0)) == 1, "拍卖胜场应 +1")


func _test_commissions() -> void:
    GameState.new_game(110002)
    GameState.shop_level = 3
    GameState.cultivation = 700
    GameState.day = 30
    var offers := Auction.refresh_commissions(GameState, Data.commissions, Data.shop_levels)
    _check(offers.size() == 2, "第 30 天应刷新 2 个委托")
    var offer: Dictionary = GameState.commissions["available"][0]
    var uid := String(offer.get("uid", ""))
    var accepted := Auction.accept_commission(GameState, uid)
    _check(bool(accepted.get("ok", false)), "应能接取委托")
    _check((GameState.commissions.get("active", []) as Array).size() == 1, "进行中委托应为 1")

    var need: Dictionary = offer.get("need", {})
    for goods_id in need.keys():
        GameState.inventory[String(goods_id)] = int(need[goods_id])
    var delivered := Auction.deliver_commission(GameState, uid, Data.goods.values(), Data.sects)
    _check(bool(delivered.get("ok", false)), "货物齐备应能交付")
    _check((GameState.commissions.get("active", []) as Array).is_empty(), "交付后应移出进行中")
    _check(int(GameState.totals.get("commissionReward", 0)) > 0, "应记录委托报酬")


func _test_commission_restock() -> void:
    # 委托备货：只补「进行中委托」缺的货，不动常规补货（M12-2-2）。
    GameState.new_game(110010)
    GameState.shop_level = 3
    GameState.money = 5000
    GameState.day = 30

    # 无委托时计划为空。
    var empty_plan := Economy.commission_restock_plan(GameState, Data.goods.values(), Data.shop_levels)
    _check((empty_plan.get("plan", {}) as Dictionary).is_empty(), "无委托时备货计划应为空")
    _check(int(empty_plan.get("spent", -1)) == 0, "无委托时花费应为 0")

    # 接一个委托，把该货清空，计划应只补这一件到需求量。
    GameState.commissions["active"] = [{
        "uid": "test-1", "title": "测试委托",
        "need": {"pill_juqi_1": 3}, "daysLeft": 5,
        "reward": 600, "favor": 8, "penaltyFavor": 4, "penaltyRep": 2,
        "status": "active",
    }]
    GameState.inventory["pill_juqi_1"] = 0
    var plan := Economy.commission_restock_plan(GameState, Data.goods.values(), Data.shop_levels)
    _check(int((plan.get("plan", {}) as Dictionary).get("pill_juqi_1", 0)) == 3, "应按委托缺口补 3 件")
    _check((plan.get("plan", {}) as Dictionary).size() == 1, "不应补非委托货品")
    var unit_cost := int(Data.get_goods("pill_juqi_1").get("cost", 0))
    _check(int(plan.get("spent", 0)) == unit_cost * 3, "花费应为单价 × 缺口")
    _check((plan.get("shortIds", []) as Array).is_empty(), "钱够时不应有缺口")

    # 已有库存时只补差额。
    GameState.inventory["pill_juqi_1"] = 2
    plan = Economy.commission_restock_plan(GameState, Data.goods.values(), Data.shop_levels)
    _check(int((plan.get("plan", {}) as Dictionary).get("pill_juqi_1", 0)) == 1, "已有 2 件应只补 1 件")

    # 钱不够时按比例少补，并报出缺口货品。
    GameState.inventory["pill_juqi_1"] = 0
    GameState.money = unit_cost
    plan = Economy.commission_restock_plan(GameState, Data.goods.values(), Data.shop_levels)
    _check(int(plan.get("spent", 0)) <= unit_cost, "不应超出现金")
    _check((plan.get("shortIds", []) as Array).has("pill_juqi_1"), "补不齐应报缺口")

    # 多个委托合并需求。
    GameState.money = 5000
    GameState.commissions["active"] = [
        {"uid": "a", "need": {"pill_juqi_1": 2}, "daysLeft": 5, "status": "active"},
        {"uid": "b", "need": {"pill_juqi_1": 3}, "daysLeft": 5, "status": "active"},
    ]
    GameState.inventory["pill_juqi_1"] = 1
    plan = Economy.commission_restock_plan(GameState, Data.goods.values(), Data.shop_levels)
    _check(int((plan.get("plan", {}) as Dictionary).get("pill_juqi_1", 0)) == 4, "多委托应合并需求（5 需 - 1 有 = 4）")

    # 接单可行性判断：机器人接单前用它决定接不接。
    GameState.money = 5000
    GameState.inventory["pill_juqi_1"] = 0
    _check(Economy.can_fulfill_commission(GameState, {"need": {"pill_juqi_1": 3}}, Data.goods.values()), "钱够货可买应判为可完成")
    _check(not Economy.can_fulfill_commission(GameState, {"need": {"pill_juqi_1": 999}}, Data.goods.values()), "超出库存上限应判为不可完成")
    _check(not Economy.can_fulfill_commission(GameState, {"need": {"pill_nonexistent": 1}}, Data.goods.values()), "不存在的货品应判为不可完成")
    GameState.money = 0
    _check(not Economy.can_fulfill_commission(GameState, {"need": {"pill_juqi_1": 3}}, Data.goods.values()), "没钱买应判为不可完成")


func _test_restock_reserve() -> void:
    # 保留金计算（M12-2-3，D8=A）：max(当日房租 + 当日工资, 固定下限 500)。
    GameState.new_game(110020)
    GameState.shop_level = 3
    GameState.money = 100000
    GameState.employees = [{"id": "e1", "name": "伙计甲", "wage": 120, "role": "clerk"}]
    GameState.region["rent"] = 40

    var reserve := Economy.restock_reserve(GameState)
    _check(int(reserve.get("rent", -1)) == 40, "保留金应含当日房租")
    _check(int(reserve.get("wages", -1)) == 120, "保留金应含当日工资")
    _check(int(reserve.get("floor", -1)) == 500, "保留金下限应为 500")
    _check(int(reserve.get("total", -1)) == 500, "房租 + 工资 160 < 500，应取 500")

    # 房租 + 工资 高于下限时取实际值。
    GameState.region["rent"] = 600
    GameState.employees = [{"id": "e1", "name": "伙计甲", "wage": 300, "role": "clerk"}]
    reserve = Economy.restock_reserve(GameState)
    _check(int(reserve.get("total", -1)) == 900, "房租 600 + 工资 300 应取 900")

    # 无雇员无房租时取下限。
    GameState.region["rent"] = 0
    GameState.employees = []
    _check(int(Economy.restock_reserve(GameState).get("total", -1)) == 500, "无房租无工资时应取下限 500")

    # 关键回归：保留金不得介入自动补货预算。
    # 实测（2026-12-17）把它当补货上限会让 100 天现金 72,465 → 17,474、成交 -40%，
    # 因此保留金只作为诊断/提示能力保留，自动补货仍按全额现金分配（见 REVIEW-2026-12-17-m12-2-3）。
    GameState.money = 520
    var info := Economy.plan_auto_restock(GameState, Data.goods.values(), Data.shop_levels)
    _check(int(info.get("spent", 0)) > 0, "现金 520 时自动补货应能花钱（不受保留金限制）")
    _check(int(info.get("spent", 0)) <= 520, "补货花费不应超过现金")

    GameState.money = 300
    info = Economy.plan_auto_restock(GameState, Data.goods.values(), Data.shop_levels)
    _check(int(info.get("spent", 0)) <= 300, "现金 300 时补货花费不应超过现金")


func _test_consignment() -> void:
    GameState.new_game(110003)
    GameState.inventory["pill_huiling_1"] = 2
    var listed := Auction.list_consignment(GameState, "pill_huiling_1", 1.0, Data.goods.values())
    _check(bool(listed.get("ok", false)), "应能上架寄卖")
    _check(GameState.stock_of("pill_huiling_1") == 1, "寄卖应从库存扣 1")
    var uid := String((listed.get("consignment", {}) as Dictionary).get("uid", ""))
    var withdrawn := Auction.withdraw_consignment(GameState, uid, Data.goods.values(), Data.shop_levels)
    _check(bool(withdrawn.get("ok", false)), "应能撤回寄卖")
    _check(GameState.stock_of("pill_huiling_1") == 2, "撤回后库存应恢复")


func _test_travel() -> void:
    GameState.new_game(110004)
    GameState.shop_level = 3
    GameState.cultivation = 700
    GameState.realm_index = 9
    GameState.money = 5000
    var locked := Regions.travel(GameState, "region_chisha", Data.regions, Data.shop_levels)
    _check(not bool(locked.get("ok", false)), "Lv.3 不应能去赤砂城")

    var moved := Regions.travel(GameState, "region_yunhai", Data.regions, Data.shop_levels)
    _check(bool(moved.get("ok", false)), "Lv.3 + 筑基应能去云海渡")
    _check(String(GameState.region.get("current", "")) == "region_yunhai", "迁店后地区应变化")
    _check(GameState.money == 4200, "迁店应扣路费 800")
    _check(int(GameState.region.get("rent", 0)) == 30, "云海渡日租应为 30")
    _check(GameState.time_left == 0, "迁店当天应歇业")

    var same := Regions.travel(GameState, "region_yunhai", Data.regions, Data.shop_levels)
    _check(not bool(same.get("ok", false)), "同地区不应重复迁店")


func _test_ui_basket() -> void:
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)
    main._on_next_customer()
    _check(not (main.current as Dictionary).is_empty(), "点下一位客人后应有当前客人")

    var guest: Dictionary = main.current
    var wanted_id := ""
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        if Trade.wants(guest, key) and GameState.stock_of(key) > 0:
            wanted_id = key
            break
    _check(wanted_id != "", "应能找到客人想要且有库存的货")
    if wanted_id != "":
        main._on_goods_pressed(wanted_id)
        _check(main.basket.size() == 1, "点货品应把 1 件加入篮子")
        main._on_remove_basket(0)
        _check(main.basket.is_empty(), "篮子里的货应能移除")

    main._on_customer_leave()
    _check(main.current.is_empty(), "送客后柜台应清空")
    main.queue_free()


func _test_ui_tutorial() -> void:
    # 新档进入引导：底栏显示老周提示条与跳过按钮，非目标入口置灰。
    GameState.new_game(68001)
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)
    main._refresh_all()

    var bar = main.bottom_bar
    _check(bar.tutorial_hint.visible, "引导期间底栏应显示提示条")
    _check(bar.tutorial_hint.text.contains("老周"), "提示条应带 NPC 名")
    _check(bar.btn_skip_tutorial.visible, "引导期间应显示跳过按钮")
    _check(bar.btn_close.disabled, "第 1 步应置灰结账收店")
    _check(not bar.btn_next.disabled, "第 1 步应保持下一位客人可用")

    # 跳过：提示条消失，按钮恢复可用。
    main._on_skip_tutorial()
    _check(not bar.tutorial_hint.visible, "跳过后提示条应隐藏")
    _check(not bar.btn_skip_tutorial.visible, "跳过后跳过按钮应隐藏")
    _check(bool(GameState.tutorial.get("done", false)), "跳过应写入完成标记")

    # 老档：不显示引导。
    GameState.new_game(68002)
    GameState.tutorial = {"step": 6, "done": true, "skipped": false, "marks": {}}
    main._refresh_all()
    _check(not bar.tutorial_hint.visible, "老档不应显示引导提示条")

    main.queue_free()


func _test_ui_peddler() -> void:
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)
    GameState.money = 1000
    GameState.inventory["pill_huiling_1"] = 0
    main.peddler = {
        "name": "测试行商",
        "uid": "ui-peddler",
        "barter": true,
        "items": [
            {"goodsId": "pill_huiling_1", "price": 1, "authenticity": "genuine", "haggleTried": false},
        ],
    }
    main._on_call_peddler()
    _check(String(main.phase) == "peddler", "接待行商后应进入行商阶段")
    main._on_peddler_buy(0)
    _check(GameState.stock_of("pill_huiling_1") == 1, "UI 买货应进库存")
    _check(main.peddler.is_empty(), "买走最后一件后行商应离开")
    main.queue_free()


func _test_ui_manage() -> void:
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)
    GameState.shop_level = 2
    GameState.cultivation = 200
    GameState.money = 5000
    main._on_hire_employee("emp_clerk_01")
    _check(GameState.employees.size() == 1, "UI 招聘应增加雇员")
    _check(not main.manage_panel.visible, "管理面板默认应关闭")
    main._on_manage()
    _check(main.manage_panel.visible, "点店铺应打开管理面板")
    main._on_manage_close()
    _check(not main.manage_panel.visible, "关闭后管理面板应隐藏")

    GameState.shop_level = 3
    GameState.cultivation = 700
    GameState.money = 20000
    main._on_build_crafting("alchemy")
    _check(int(GameState.production["alchemy"].get("level", 0)) == 1, "UI 建造炼丹房应生效")
    main._on_manage()
    _check(main.manage_panel._tabs.has("alchemy"), "管理面板应有炼丹房标签")
    _check(main.manage_panel._tabs.has("forge"), "管理面板应有炼器房标签")
    _check(not main.manage_panel._tabs.has("crafting"), "不应再有炼丹炼器合并标签")
    main.manage_panel._on_tab_requested("alchemy")
    var alchemy_text := _panel_text(main.manage_panel)
    _check(alchemy_text.contains("配方"), "炼丹房页应显示配方")
    _check(alchemy_text.contains("【需 Lv.2】"), "未解锁配方应标注所需等级")
    _check(alchemy_text.contains("下一级解锁：聚气散"), "升级区应提示下一级解锁内容")
    main.manage_panel._on_tab_requested("forge")
    var forge_text := _panel_text(main.manage_panel)
    _check(forge_text.contains("青锋剑胚"), "炼器房页应显示炼器配方")
    GameState.production["alchemy"]["level"] = 5
    main.manage_panel._on_tab_requested("alchemy")
    var max_text := _panel_text(main.manage_panel)
    _check(max_text.contains("已是最高等级"), "炼丹房 Lv.5 应提示已是最高等级")
    main.manage_panel._on_tab_requested("sect")
    main._on_manage_close()
    main.queue_free()


func _panel_text(panel) -> String:
    var parts: Array = []
    _collect_labels(panel._body, parts)
    return "\n".join(parts)


func _collect_labels(node: Node, parts: Array) -> void:
    for child in node.get_children():
        if child is Label:
            parts.append((child as Label).text)
        _collect_labels(child, parts)


func _test_ui_faction() -> void:
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)
    _check(main.title_screen.visible, "启动后应显示标题界面")
    main._on_title_new_game()
    _check(main.faction_picker.visible, "新游戏应打开道途选择")
    _check(not main.title_screen.visible, "新游戏后标题应隐藏")
    main.faction_picker.close()
    main.manage_panel._tab = "faction"
    main._on_manage()
    _check(main.manage_panel.visible, "道途页应能打开")
    main._on_manage_close()
    main.save_slot_panel.open("save")
    _check(main.save_slot_panel.visible, "手动存档槽面板应能打开")
    main.save_slot_panel.close()
    main.queue_free()


func _test_ui_faction_flow() -> void:
    var snapshot := _snapshot_saves()
    var scene = load("res://scenes/main.tscn")
    var main = scene.instantiate()
    add_child(main)

    main._on_title_new_game()
    main._on_faction_chosen("faction_demon")
    _check(GameState.faction_id() == "faction_demon", "新游戏选择血河道后应写入状态")
    _check(main._session_active, "选择道途后应进入正式游戏")
    _check(not main.title_screen.visible, "选择道途后标题应隐藏")
    _check(SaveManager.has_slot(SaveManager.AUTO_SLOT), "正式开局应写自动档")

    main.save_slot_panel.mode = "save"
    main._on_slot_selected("slot_2")
    _check(SaveManager.has_slot("slot_2"), "手动存档应写入所选槽位")

    GameState.new_game(2, "", false)
    GameState.day = 12
    SaveManager.save_slot("slot_3", GameState.to_dict())
    main._on_load_slot_requested("slot_3")
    _check(main.faction_picker.visible, "旧档缺道途时应弹出补选")
    main._on_faction_chosen("faction_ghost")
    _check(GameState.faction_id() == "faction_ghost", "补选后应写入幽都道")
    _check(GameState.day == 12, "补选后应保留旧档天数")
    _check(GameState.owner_cast() == "owner_ghost", "补选后店主形象应刷新")

    main.queue_free()
    for slot in SaveManager.ALL_SLOTS:
        SaveManager.delete_slot(String(slot))
    _remove_raw(SaveManager.LEGACY_PATH)
    _remove_raw(SaveManager.LEGACY_BACKUP_PATH)
    _restore_saves(snapshot)


func _test_art() -> void:
    var casts := ["owner", "scattered", "alchemist", "sword", "artificer", "yao",
        "owner_immortal", "owner_demon", "owner_ghost"]
    var portraits_ok := true
    for cast_key in casts:
        for mood in GameArt.MOODS:
            var key := String(cast_key)
            var mood_key := String(mood)
            var tex := GameArt.portrait_texture(key, mood_key, 1.0)
            var source := GameArt.portrait_source(key, mood_key)
            var ok := tex != null and tex.get_width() > 0 and tex.get_height() > 0
            if source == "svg" and ok:
                ok = tex.get_width() == 240 and tex.get_height() == 300
            if not ok:
                portraits_ok = false
    _check(portraits_ok, "9 套立绘 × 5 表情都应取到纹理（外部 PNG 或 SVG 回退 240×300）")

    var shops_ok := true
    for level in range(1, 6):
        var tex := GameArt.shop_texture(level, 1.0)
        var external := GameArt.has_external(GameArt.shop_path(level))
        var ok := tex != null and tex.get_width() > 0 and tex.get_height() > 0
        if not external and ok:
            ok = tex.get_width() == 720 and tex.get_height() == 300
        if not ok:
            shops_ok = false
    _check(shops_ok, "店铺 5 档背景都应取到纹理（外部 PNG 或 SVG 回退 720×300）")

    var categories := ["pill", "talisman", "weapon", "artifact", "manual", "puppet", "herb", "material", "beast"]
    var rarities := ["common", "fine", "rare", "epic", "legend"]
    var icons_ok := true
    for category in categories:
        for rarity in rarities:
            var key := String(category)
            var tier := String(rarity)
            var tex := GameArt.goods_icon_texture(key, tier, 1.0)
            var external := GameArt.has_external(GameArt.icon_path(key, tier))
            var ok := tex != null and tex.get_width() > 0 and tex.get_height() > 0
            if not external and ok:
                ok = tex.get_width() == 40 and tex.get_height() == 40
            if not ok:
                icons_ok = false
    _check(icons_ok, "9 类 × 5 稀有度图标都应取到纹理（外部 PNG 或 SVG 回退 40×40）")

    _check(GameArt.has_external(GameArt.portrait_path("owner", "happy")) == ResourceLoader.exists(GameArt.portrait_path("owner", "happy")),
        "外部资源探测应与 ResourceLoader 一致")

    # M16-1：外部素材只提供 happy 一套，其余表情应回退到同一张 happy PNG，不再落回 SVG。
    var fallback_ok := true
    for cast_key in casts:
        for mood in GameArt.MOODS:
            var mood_key := String(mood)
            if mood_key == "happy":
                continue
            if GameArt.portrait_source(String(cast_key), mood_key) != "happy":
                fallback_ok = false
    _check(fallback_ok, "9 套立绘的非 happy 表情应回退到 happy PNG")

    var shared_ok := true
    for cast_key in casts:
        if GameArt.portrait_texture(String(cast_key), "angry", 1.0) != GameArt.portrait_texture(String(cast_key), "happy", 1.0):
            shared_ok = false
    _check(shared_ok, "回退后的非 happy 表情应与 happy 共用同一纹理实例")

    _check(GameArt.goods_icon_texture("unknown", "unknown", 1.0) != null, "未知品类/稀有度应回退到默认图标")
    _check(GameArt.portrait_texture("owner", "happy", 1.0) == GameArt.portrait_texture("owner", "happy", 1.0),
        "立绘纹理应命中缓存并复用同一实例")
    _check(GameArt.has_cached("portrait"), "缓存应按类型记录")
    _check(GameArt.cast_for_role("guard") == "sword", "护卫应映射剑修立绘")
    _check(GameArt.cast_for_role("alchemist") == "alchemist", "炼丹师应用丹师立绘")
    _check(GameArt.portrait_svg("owner", "happy").contains("</svg>"), "立绘 SVG 应完整闭合")
    _check(GameArt.shop_svg(5).contains("#D9A441"), "5 级店铺应用金色招牌")

    # 已入库的外部 PNG 素材应全部就位；缺失时能回退，但这里要求素材完整。
    var portraits_ready := true
    for cast_key in casts:
        if not GameArt.has_external(GameArt.portrait_path(String(cast_key), "happy")):
            portraits_ready = false
    _check(portraits_ready, "9 套立绘的 happy 表情应有外部 PNG")

    var shops_ready := true
    for level in range(1, 6):
        if not GameArt.has_external(GameArt.shop_path(level)):
            shops_ready = false
    _check(shops_ready, "店铺 5 档应有外部 PNG 背景")

    var icons_ready := true
    for category in categories:
        for rarity in rarities:
            if not GameArt.has_external(GameArt.icon_path(String(category), String(rarity))):
                icons_ready = false
    _check(icons_ready, "9 类 × 5 稀有度货品图标应有外部 PNG")