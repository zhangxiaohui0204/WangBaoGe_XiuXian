extends Node
## Godot 100 天经营模拟（G4-1：时辰接待 + 雇员 + 补货 + 升级）。
## 仅用于平衡观察，不做断言。
## 运行：
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/sim_100.tscn

var travels := 0
var traveled_yunhai := false
var traveled_chisha := false


func _ready() -> void:
    GameState.new_game(777)
    var deals := 0
    var walked := 0
    var served_by_clerk := 0
    var crafted := 0
    var upgrades: Array = []

    for day_index in 100:
        if _try_travel():
            var travel_report := GameState.end_day()
            walked += int(travel_report.get("leftUnserved", 0))
            _try_breakthrough()
            continue

        Auction.refresh_auctions(GameState, Data.auctions, Data.goods.values(), Data.shop_levels)
        Auction.refresh_commissions(GameState, Data.commissions, Data.shop_levels)
        GameState.events["pending"] = EventsSystem.roll_daily(
            GameState, Data.events, Data.shop_levels, Data.sects,
        )
        _resolve_events()
        _try_craft_setup()
        _try_craft()
        _handle_commissions()
        _handle_auction()
        _handle_consignment()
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

        _deliver_commissions()
        var report := GameState.end_day()
        walked += int(report.get("leftUnserved", 0))
        if report.get("crafted", []) is Array:
            for craft in report.get("crafted", []):
                if craft is Dictionary and bool(craft.get("ok", false)):
                    crafted += int(craft.get("count", 0))
        while true:
            var up := Economy.upgrade_shop(GameState, Data.goods.values(), Data.shop_levels)
            if not bool(up.get("ok", false)):
                break
            upgrades.append([GameState.day, GameState.shop_level])
        _try_hire()
        _try_breakthrough()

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
        "tax": GameState.totals.get("tax", 0),
        "crafted": crafted,
        "auctionSpend": GameState.totals.get("auctionSpend", 0),
        "commissionReward": GameState.totals.get("commissionReward", 0),
        "consignment": GameState.totals.get("consignment", 0),
        "rent": GameState.totals.get("rent", 0),
        "region": GameState.region.get("current", ""),
        "realmIndex": GameState.realm_index,
        "travels": travels,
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


func _resolve_events() -> void:
    for event in (GameState.events.get("pending", []) as Array).duplicate():
        if not (event is Dictionary):
            continue
        var cost := EventsSystem.pay_cost(GameState, event)
        if GameState.money > cost + 300:
            EventsSystem.resolve(GameState, String(event.get("uid", "")), "pay", Data.sects, Data.shop_levels)
        elif GameState.guard_count() > 0:
            EventsSystem.resolve(GameState, String(event.get("uid", "")), "guard", Data.sects, Data.shop_levels)
        elif int(GameState.sect.get("favor", 0)) >= int(Rules.RULES["eventSectFavorCost"]):
            EventsSystem.resolve(GameState, String(event.get("uid", "")), "sect", Data.sects, Data.shop_levels)
        else:
            EventsSystem.resolve(GameState, String(event.get("uid", "")), "stand", Data.sects, Data.shop_levels)


func _try_craft_setup() -> void:
    var alchemy := int(GameState.production.get("alchemy", {}).get("level", 0))
    var forge := int(GameState.production.get("forge", {}).get("level", 0))
    if int(GameState.shop_level) >= 2 and alchemy == 0 and GameState.money > 2000:
        Crafting.build(GameState, "alchemy", Data.buildings)
    elif int(GameState.shop_level) >= 3 and alchemy == 1 and GameState.money > 5000:
        Crafting.build(GameState, "alchemy", Data.buildings)
    if int(GameState.shop_level) >= 3 and forge == 0 and GameState.money > 2000:
        Crafting.build(GameState, "forge", Data.buildings)
    elif int(GameState.shop_level) >= 4 and forge == 1 and GameState.money > 5000:
        Crafting.build(GameState, "forge", Data.buildings)

    _hire_role_if_needed("alchemist", alchemy)
    _hire_role_if_needed("forge", forge)

    for building_id in ["alchemy", "forge"]:
        if int(GameState.production.get(building_id, {}).get("level", 0)) <= 0:
            continue
        var assigned := Crafting.craft_employee(GameState, building_id)
        if not assigned.is_empty():
            continue
        for employee in GameState.employees:
            if not (employee is Dictionary):
                continue
            if String(employee.get("role", "")) == String(Data.get_building(building_id).get("role", "")):
                Crafting.assign_employee(GameState, String(employee.get("id", "")), building_id, Data.buildings)
                break


func _hire_role_if_needed(role: String, building_level: int) -> void:
    if building_level <= 0:
        return
    for employee in GameState.employees:
        if employee is Dictionary and String(employee.get("role", "")) == role:
            return
    if GameState.employees.size() >= GameState.employee_slots():
        return
    var candidates: Array = []
    for template in Data.employees:
        if not (template is Dictionary):
            continue
        if String(template.get("role", "")) != role:
            continue
        if int(template.get("unlock_shop_level", 1)) > GameState.shop_level:
            continue
        candidates.append(template)
    candidates.sort_custom(func(a, b): return int(a.get("level", 1)) < int(b.get("level", 1)))
    if candidates.is_empty():
        return
    var template: Dictionary = candidates[0]
    if GameState.money < int(template.get("hire_cost", 0)) + 300:
        return
    Employees.hire(GameState, template, Data.shop_levels)


func _try_craft() -> void:
    for building_id in ["alchemy", "forge"]:
        var building: Dictionary = GameState.production.get(building_id, {})
        var level := int(building.get("level", 0))
        if level <= 0:
            continue
        var slots := Crafting.building_slots(GameState, building_id, Data.buildings)
        var guard := 0
        while Crafting.slots_used(GameState, building_id) < slots and guard < 3:
            guard += 1
            var candidates: Array = []
            for recipe in Data.recipes:
                if not (recipe is Dictionary):
                    continue
                if String(recipe.get("building", "")) != building_id:
                    continue
                if int(recipe.get("level", 1)) > level:
                    continue
                if GameState.stock_of(String(recipe.get("output", ""))) >= GameState.cap_for():
                    continue
                candidates.append(recipe)
            candidates.sort_custom(func(a, b):
                var value_a := int(Data.get_goods(String(a.get("output", ""))).get("base_price", 0)) * int(a.get("output_count", 1))
                var value_b := int(Data.get_goods(String(b.get("output", ""))).get("base_price", 0)) * int(b.get("output_count", 1))
                return value_b > value_a
            )
            if candidates.is_empty():
                break
            var recipe: Dictionary = candidates[0]
            if not _procure(recipe):
                break
            var result := Crafting.start_recipe(GameState, recipe, Data.goods.values(), Data.buildings)
            if not bool(result.get("ok", false)):
                break


func _procure(recipe: Dictionary) -> bool:
    var plan: Dictionary = {}
    var cost := 0
    var inputs: Dictionary = recipe.get("inputs", {})
    for goods_id in inputs.keys():
        var need: int = max(0, int(inputs[goods_id]) - GameState.stock_of(String(goods_id)))
        if need > 0:
            plan[String(goods_id)] = need
            cost += need * int(Data.get_goods(String(goods_id)).get("cost", 0))
    if cost > GameState.money - int(recipe.get("wage", 0)) - 200:
        return false
    if not plan.is_empty():
        Economy.restock_manual(GameState, plan, Data.goods.values(), Data.shop_levels)
    return true


func _try_travel() -> bool:
    if not traveled_yunhai and GameState.shop_level >= 3 and GameState.realm_index >= 9 and String(GameState.region.get("current", "")) != "region_yunhai":
        var result := Regions.travel(GameState, "region_yunhai", Data.regions, Data.shop_levels)
        if bool(result.get("ok", false)):
            traveled_yunhai = true
            travels += 1
            return true
    if not traveled_chisha and GameState.shop_level >= 4 and GameState.realm_index >= 12 and String(GameState.region.get("current", "")) != "region_chisha":
        var result := Regions.travel(GameState, "region_chisha", Data.regions, Data.shop_levels)
        if bool(result.get("ok", false)):
            traveled_chisha = true
            travels += 1
            return true
    return false


func _try_breakthrough() -> void:
    var check := GameState.can_breakthrough()
    if not bool(check.get("ok", false)):
        return
    var cost := int(check.get("cost", 0))
    if cost == 0 or GameState.money >= cost + 500:
        GameState.breakthrough()


func _commission_ready(need: Dictionary) -> bool:
    for goods_id in need.keys():
        if GameState.stock_of(String(goods_id)) < int(need[goods_id]):
            return false
    return true


func _handle_commissions() -> void:
    for offer in (GameState.commissions.get("available", []) as Array).duplicate():
        if not (offer is Dictionary):
            continue
        if (GameState.commissions.get("active", []) as Array).size() >= 2:
            break
        if not _commission_ready(offer.get("need", {})):
            continue
        Auction.accept_commission(GameState, String(offer.get("uid", "")))


func _deliver_commissions() -> void:
    for offer in (GameState.commissions.get("active", []) as Array).duplicate():
        if not (offer is Dictionary):
            continue
        if _commission_ready(offer.get("need", {})):
            Auction.deliver_commission(GameState, String(offer.get("uid", "")), Data.goods.values(), Data.sects)


func _handle_auction() -> void:
    if int(GameState.shop_level) < int(Rules.RULES["auctionUnlockLevel"]):
        return
    var lots: Array = GameState.auction.get("lots", [])
    for index in lots.size():
        for round_index in 4:
            var lot: Dictionary = GameState.auction["lots"][index]
            if String(lot.get("status", "")) != "open":
                break
            var current_bid := int(lot.get("currentBid", 1))
            var next_bid: int = max(current_bid + 1, int(round(float(current_bid) * (1.0 + float(Rules.RULES["auctionBidStep"])))))
            var total: int = int(round(float(next_bid) * (1.0 + float(Rules.RULES["auctionBuyerPremium"]))))
            if GameState.money < total + 3000:
                break
            if GameState.stock_of(String(lot.get("goodsId", ""))) >= GameState.cap_for():
                break
            var result := Auction.bid(GameState, index, Data.goods.values(), Data.shop_levels)
            if not bool(result.get("ok", false)) or bool(result.get("won", false)):
                break


func _handle_consignment() -> void:
    if GameState.consignments.size() >= int(Rules.RULES["consignmentMax"]):
        return
    var crafting_inputs: Dictionary = {}
    for recipe in Data.recipes:
        if not (recipe is Dictionary):
            continue
        for goods_id in (recipe.get("inputs", {}) as Dictionary).keys():
            crafting_inputs[String(goods_id)] = true
    var candidates: Array = []
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        if crafting_inputs.has(key):
            continue
        if GameState.stock_of(key) < 3:
            continue
        candidates.append(key)
    if candidates.is_empty():
        return
    candidates.sort_custom(func(a, b): return GameState.stock_of(String(b)) > GameState.stock_of(String(a)))
    Auction.list_consignment(GameState, String(candidates[0]), 1.0, Data.goods.values())