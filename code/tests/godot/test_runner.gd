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