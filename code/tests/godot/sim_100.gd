extends Node
## Godot 100 天经营模拟（G4-1：时辰接待 + 雇员 + 补货 + 升级）。
## 仅用于平衡观察，不做断言。
## 运行：
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/sim_100.tscn

func _ready() -> void:
    GameState.new_game(777)
    var deals := 0
    var walked := 0
    var served_by_clerk := 0
    var upgrades: Array = []

    for day_index in 100:
        var queue := CustomerAI.build_queue(
            GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
        )
        while GameState.time_left > 0 and not queue.is_empty():
            var raw_guest = queue.pop_front()
            if not (raw_guest is Dictionary):
                continue
            var guest: Dictionary = raw_guest
            var time := Employees.advance_time(GameState, queue, Data.goods.values())
            queue = time.get("queue", [])
            served_by_clerk += int(time.get("served", 0))
            walked += int(time.get("left", 0))
            var candidates: Array = []
            for goods_id in Data.goods_ids():
                var key := String(goods_id)
                var item: Dictionary = Data.get_goods(key)
                if not Economy.is_unlocked(item, GameState.shop_level):
                    continue
                if GameState.stock_of(key) <= 0:
                    continue
                if not Trade.wants(guest, key):
                    continue
                var price := Economy.market_price(key, GameState.day, GameState.seed_value)
                var budget := int(guest.get("budget", 0))
                if budget > 0 and price > budget:
                    continue
                candidates.append({"id": key, "base": int(item.get("base_price", 0)), "price": price})
            if candidates.is_empty():
                continue
            candidates.sort_custom(func(a, b): return int(a.get("base", 0)) > int(b.get("base", 0)))
            var pick: Dictionary = candidates[0]
            var result := Trade.evaluate(guest, String(pick["id"]), int(pick["price"]), GameState.reputation)
            var outcome := String(result.get("result", "reject"))
            if outcome == "accept":
                GameState.record_deal(String(pick["id"]), int(pick["price"]))
                deals += 1
            elif outcome == "counter":
                GameState.record_deal(String(pick["id"]), int(result.get("counter", 0)))
                deals += 1
            else:
                walked += 1

        var report := GameState.end_day()
        walked += int(report.get("leftUnserved", 0))
        while true:
            var up := Economy.upgrade_shop(GameState, Data.goods.values(), Data.shop_levels)
            if not bool(up.get("ok", false)):
                break
            upgrades.append([GameState.day, GameState.shop_level])
        _try_hire()

    var summary := {
        "day": GameState.day,
        "money": GameState.money,
        "level": GameState.shop_level,
        "realm": GameState.realm_name(),
        "cultivation": GameState.cultivation,
        "deals": deals,
        "walked": walked,
        "clerkServed": served_by_clerk,
        "employees": GameState.employees.size(),
        "revenue": GameState.totals.get("revenue", 0),
        "cost": GameState.totals.get("cost", 0),
        "restock": GameState.totals.get("restock", 0),
        "wages": GameState.totals.get("wages", 0),
        "upgrades": upgrades,
    }
    print("GODOT SIM 100D: ", summary)
    get_tree().quit(0)


func _try_hire() -> void:
    if GameState.employees.size() >= GameState.employee_slots():
        return
    var wanted_roles: Array = ["clerk"]
    if GameState.shop_level >= 2:
        wanted_roles.append("guard")
    for role in wanted_roles:
        var candidates: Array = []
        for template in Data.employees:
            if not (template is Dictionary):
                continue
            if String(template.get("role", "")) != role:
                continue
            if int(template.get("unlock_shop_level", 1)) > GameState.shop_level:
                continue
            var already := false
            for employee in GameState.employees:
                if employee is Dictionary and String(employee.get("id", "")) == String(template.get("id", "")):
                    already = true
            if already:
                continue
            candidates.append(template)
        candidates.sort_custom(func(a, b): return int(a.get("level", 1)) < int(b.get("level", 1)))
        if candidates.is_empty():
            continue
        var template: Dictionary = candidates[0]
        if GameState.money < int(template.get("hire_cost", 0)) + 200:
            continue
        Employees.hire(GameState, template, Data.shop_levels)
        if GameState.employees.size() >= GameState.employee_slots():
            return