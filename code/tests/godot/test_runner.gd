extends Node
## Godot headless 冒烟测试：数据表 / 新档 / 交易 / 境界 / 日结 / 存档迁移。
## 运行：
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/test_scene.tscn

var passed := 0
var failures := 0


func _ready() -> void:
    _test_data()
    _test_new_game()
    _test_deal()
    _test_realm()
    _test_end_day()
    _test_save_roundtrip()
    _test_v1_migration()
    _test_market_deterministic()
    _test_auto_restock()
    _test_upgrade()
    _test_queue_levels()
    _test_restock_quote()
    _test_basket_trade()
    _test_basket_settle()
    _test_manual_restock()
    _test_peddler_trade()
    _test_exposure()
    _test_ui_basket()
    _test_ui_peddler()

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
    _check(Data.goods.size() == 45, "货品应为 45 件，实际 %d" % Data.goods.size())
    _check(Data.customers.size() == 7, "顾客模板应为 7 个，实际 %d" % Data.customers.size())
    _check(Data.shop_levels.size() == 5, "店铺等级应为 5 级")
    _check(Data.employees.size() == 10, "雇员模板应为 10 名")
    _check(Data.regions.size() == 3, "地区应为 3 个")
    _check(Data.recipes.size() == 6, "配方应为 6 个")
    _check(Data.sects.size() == 3, "宗门应为 3 家")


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


func _test_market_deterministic() -> void:
    var first := Economy.market_price("pill_huiling_1", 10, 777)
    var second := Economy.market_price("pill_huiling_1", 10, 777)
    _check(first == second, "同一天同种子的市价应一致")
    _check(first >= 1, "市价应至少为 1")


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


func _test_restock_quote() -> void:
    GameState.new_game(62001)
    GameState.money = 50
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        if Economy.is_unlocked(Data.get_goods(key), 1):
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