extends Node
## Godot 经营模拟（G4-1：时辰接待 + 雇员 + 补货 + 升级 + 主线 + 份额 + 结局）。
## 仅用于平衡观察，不做断言。
## 运行（默认 100 天；DAYS=160 跑终局）：
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/sim_100.tscn

const EndingsSystem = preload("res://scripts/systems/endings.gd")
const DailySystem = preload("res://scripts/systems/daily_tasks.gd")
const DecorationSystem = preload("res://scripts/systems/decorations.gd")

var travels := 0
var traveled_yunhai := false
var traveled_chisha := false
var faction_id := ""
var seed_value := 777
var story_timeline: Array = []
var market_marks: Dictionary = {}
var curve_marks: Dictionary = {}


func _ready() -> void:
    faction_id = String(OS.get_environment("FACTION")).strip_edges()
    var seed_env := String(OS.get_environment("SEED")).strip_edges()
    if seed_env.is_valid_int():
        seed_value = int(seed_env)
    var total_days := 100
    var days_env := String(OS.get_environment("DAYS")).strip_edges()
    if days_env.is_valid_int():
        total_days = max(1, int(days_env))
    GameState.new_game(seed_value, faction_id, not faction_id.is_empty())
    var deals := 0
    var walked := 0
    var served_by_clerk := 0
    var crafted := 0
    var upgrades: Array = []

    for day_index in total_days:
        if _try_travel():
            var travel_report := GameState.end_day()
            walked += int(travel_report.get("leftUnserved", 0))
            _try_breakthrough()
            _track_day(day_index + 1)
            continue

        Auction.refresh_auctions(GameState, Data.auctions, Data.goods.values(), Data.shop_levels)
        Auction.refresh_commissions(GameState, Data.commissions, Data.shop_levels)
        GameState.events["pending"] = EventsSystem.roll_daily(
            GameState, Data.events, Data.shop_levels, Data.sects,
        )
        _resolve_events()
        _try_craft_setup()
        _handle_commissions()
        _try_craft()
        _handle_auction()
        _handle_consignment()
        var queue := CustomerAI.build_queue(
            GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
            Employees.queue_wait_bonus(GameState) + DecorationSystem.wait_bonus(GameState, Data.decorations), GameState.region,
            Employees.sales_budget_bonus(GameState) + DecorationSystem.budget_bonus(GameState, Data.decorations),
            DecorationSystem.customer_bonus(GameState, Data.decorations),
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
                if not Economy.is_available(GameState, item):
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

        _try_daily_claims()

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
        _try_buy_decor()
        _try_train()
        _try_breakthrough()
        _track_day(day_index + 1)
    var final_ending := EndingsSystem.status(GameState, Data.endings)
    var chosen_ending := ""
    if int(GameState.story.get("step", 0)) >= Data.story.size():
        chosen_ending = _choose_ending(final_ending)

    var summary := {
        "day": GameState.day,
        "faction": faction_id if not faction_id.is_empty() else "none",
        "seed": seed_value,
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
        "alchemy": int(GameState.production.get("alchemy", {}).get("level", 0)),
        "forge": int(GameState.production.get("forge", {}).get("level", 0)),
        "auctionSpend": GameState.totals.get("auctionSpend", 0),
        "commissionReward": GameState.totals.get("commissionReward", 0),
        "consignment": GameState.totals.get("consignment", 0),
        "rent": GameState.totals.get("rent", 0),
        "region": GameState.region.get("current", ""),
        "reputation": GameState.reputation,
        "realmIndex": GameState.realm_index,
        "travels": travels,
        "upgrades": upgrades,
        "storyStep": int(GameState.story.get("step", 0)),
        "storyCompleted": (GameState.story.get("completed", []) as Array).size(),
        "storyFlags": (GameState.story.get("flags", []) as Array).size(),
        "sectFavor": int(GameState.sect.get("favor", 0)),
        "auctionWins": int(GameState.totals.get("auctionWins", 0)),
        "marketShare": int(GameState.market.get("share", 0)),
        "marketBest": int(GameState.market.get("best", 0)),
        "marketDays": (GameState.market.get("history", []) as Array).size(),
        "ending": chosen_ending,
        "endingUnlocked": int(final_ending.get("unlockedCount", 0)),
        "seenEndings": (GameState.legacy.get("endings", []) as Array).size(),
        "legacyRuns": int(GameState.legacy.get("runs", 0)),
        "achievements": (GameState.achievements.get("unlocked", []) as Array).size(),
        "achievementMilestones": (GameState.achievements.get("milestones", []) as Array).size(),
        "decorations": (GameState.decorations.get("owned", []) as Array).size(),
    }
    print("GODOT SIM %dD: " % total_days, summary)
    print("STORY_TIMELINE ", story_timeline)
    print("MARKET_MARKS ", market_marks)
    print("CURVE_MARKS ", curve_marks)
    get_tree().quit(0)


func _try_hire() -> void:
    _hire_by_role("clerk", min(2, max(1, GameState.shop_level)))
    _hire_by_role("guard", 1)
    if int(GameState.production.get("alchemy", {}).get("level", 0)) > 0:
        _hire_by_role("alchemist", 1)
    if int(GameState.production.get("forge", {}).get("level", 0)) > 0:
        _hire_by_role("forge", 1)


func _hire_by_role(role: String, want_count: int) -> void:
    var current := 0
    for employee in GameState.employees:
        if employee is Dictionary and String(employee.get("role", "")) == role:
            current += 1
    if current >= want_count:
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
        var already := false
        for employee in GameState.employees:
            if employee is Dictionary and String(employee.get("id", "")) == String(template.get("id", "")):
                already = true
        if already:
            continue
        if GameState.money < int(template.get("hire_cost", 0)) + 200:
            continue
        candidates.append(template)
    candidates.sort_custom(func(a, b): return int(a.get("level", 1)) > int(b.get("level", 1)))
    if candidates.is_empty():
        return
    Employees.hire(GameState, candidates[0], Data.shop_levels, Data.employee_traits)


func _try_buy_decor() -> void:
    for item in Data.decorations:
        if not (item is Dictionary):
            continue
        var id := String((item as Dictionary).get("id", ""))
        if (GameState.decorations.get("owned", []) as Array).has(id):
            continue
        if int(GameState.shop_level) < int((item as Dictionary).get("required_level", 1)):
            continue
        if int(GameState.money) < int((item as Dictionary).get("cost", 0)) + 45000:
            continue
        DecorationSystem.buy(GameState, id, Data.decorations)


func _try_train() -> void:
    if int(GameState.money) < 6000:
        return
    for employee in GameState.employees:
        if not (employee is Dictionary):
            continue
        if bool((employee as Dictionary).get("trainedToday", false)):
            continue
        var info := Employees.level_info(employee, Data.employee_levels)
        var stat := Employees.train_stat(employee)
        if not stat.is_empty() and int((employee as Dictionary).get(stat, 0)) >= int(info.get("attrCap", 5)):
            continue
        var cost := Employees.train_cost(employee, Data.employee_levels)
        if int(GameState.money) < cost + 5000:
            continue
        Employees.train(GameState, String((employee as Dictionary).get("id", "")), Data.employee_levels)


func _try_daily_claims() -> void:
    var info := DailySystem.status(GameState, Data.daily_tasks)
    for task in info.get("tasks", []):
        if not (task is Dictionary):
            continue
        if bool((task as Dictionary).get("claimed", false)):
            continue
        if int((task as Dictionary).get("current", 0)) < int((task as Dictionary).get("target", 1)):
            continue
        DailySystem.claim(GameState, String((task as Dictionary).get("id", "")), Data.daily_tasks)


func _resolve_events() -> void:
    for event in (GameState.events.get("pending", []) as Array).duplicate():
        if not (event is Dictionary):
            continue
        var cost := EventsSystem.pay_cost(GameState, event)
        var score := EventsSystem.defense_score(GameState, Data.sects)
        var difficulty := int(Rules.RULES["eventDifficultyBase"]) \
            + int((event as Dictionary).get("severity", 1)) * 3 \
            + int(GameState.shop_level) * 2
        if score >= difficulty:
            EventsSystem.resolve(GameState, String(event.get("uid", "")), "stand", Data.sects, Data.shop_levels)
        elif GameState.guard_count() > 0 and score + int(Rules.RULES["eventGuardBonus"]) >= difficulty:
            EventsSystem.resolve(GameState, String(event.get("uid", "")), "guard", Data.sects, Data.shop_levels)
        elif GameState.money > cost + 300:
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
    elif int(GameState.shop_level) >= 4 and alchemy == 2 and GameState.money > 15000:
        Crafting.build(GameState, "alchemy", Data.buildings)
    elif int(GameState.shop_level) >= 5 and alchemy == 3 and GameState.money > 32000:
        Crafting.build(GameState, "alchemy", Data.buildings)
    elif int(GameState.shop_level) >= 5 and alchemy == 4 and GameState.money > 75000:
        Crafting.build(GameState, "alchemy", Data.buildings)
    if int(GameState.shop_level) >= 3 and forge == 0 and GameState.money > 2000:
        Crafting.build(GameState, "forge", Data.buildings)
    elif int(GameState.shop_level) >= 4 and forge == 1 and GameState.money > 5000:
        Crafting.build(GameState, "forge", Data.buildings)
    elif int(GameState.shop_level) >= 4 and forge == 2 and GameState.money > 15000:
        Crafting.build(GameState, "forge", Data.buildings)
    elif int(GameState.shop_level) >= 5 and forge == 3 and GameState.money > 32000:
        Crafting.build(GameState, "forge", Data.buildings)
    elif int(GameState.shop_level) >= 5 and forge == 4 and GameState.money > 75000:
        Crafting.build(GameState, "forge", Data.buildings)

    if alchemy > 0:
        _assign_building("alchemy")
    if forge > 0:
        _assign_building("forge")


func _assign_building(building_id: String) -> void:
    var assigned := Crafting.craft_employee(GameState, building_id)
    if not assigned.is_empty():
        return
    for employee in GameState.employees:
        if not (employee is Dictionary):
            continue
        if String(employee.get("role", "")) == String(Data.get_building(building_id).get("role", "")):
            Crafting.assign_employee(GameState, String(employee.get("id", "")), building_id, Data.buildings)
            break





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
                if not Economy.is_available(GameState, Data.get_goods(String(recipe.get("output", "")))):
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
        Auction.accept_commission(GameState, String(offer.get("uid", "")))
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
        var lot: Dictionary = lots[index]
        if String(lot.get("status", "")) != "open":
            continue
        var current_bid := int(lot.get("currentBid", 1))
        var next_bid: int = int(round(float(current_bid) * (1.0 + float(Rules.RULES["auctionBidStep"]))))
        var total: int = int(round(float(next_bid) * (1.0 + float(Rules.RULES["auctionBuyerPremium"]))))
        if GameState.money < total + 3000:
            continue
        if GameState.stock_of(String(lot.get("goodsId", ""))) >= GameState.cap_for():
            continue
        Auction.bid(GameState, index, Data.goods.values(), Data.shop_levels)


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
        if not Economy.is_available(GameState, Data.get_goods(key)):
            continue
        if crafting_inputs.has(key):
            continue
        if GameState.stock_of(key) < 3:
            continue
        candidates.append(key)
    if candidates.is_empty():
        return
    candidates.sort_custom(func(a, b): return GameState.stock_of(String(b)) > GameState.stock_of(String(a)))
    Auction.list_consignment(GameState, String(candidates[0]), 1.0, Data.goods.values())


func _track_day(processed_day: int) -> void:
    var step := int(GameState.story.get("step", 0))
    if story_timeline.is_empty() or int((story_timeline[story_timeline.size() - 1] as Dictionary).get("step", -1)) != step:
        story_timeline.append({"day": processed_day, "step": step})
    var share := int(GameState.market.get("share", 0))
    for mark in [40, 60, 80]:
        var key := str(mark)
        if share >= int(mark) and not market_marks.has(key):
            market_marks[key] = processed_day
    if int(GameState.realm_index) >= 15 and not curve_marks.has("realm15"):
        curve_marks["realm15"] = processed_day
    if int(GameState.realm_index) >= 16 and not curve_marks.has("realm16"):
        curve_marks["realm16"] = processed_day
    if int(GameState.cultivation) >= 250000 and not curve_marks.has("cultivation250k"):
        curve_marks["cultivation250k"] = processed_day
    if int(GameState.cultivation) >= 350000 and not curve_marks.has("cultivation350k"):
        curve_marks["cultivation350k"] = processed_day
    if int(GameState.totals.get("revenue", 0)) >= 2000000 and not curve_marks.has("revenue2m"):
        curve_marks["revenue2m"] = processed_day
    if int(GameState.totals.get("commissionReward", 0)) >= 6000 and not curve_marks.has("commission6000"):
        curve_marks["commission6000"] = processed_day
    for checkpoint in [100, 120, 140, 150]:
        var key := "days%d" % checkpoint
        if processed_day >= checkpoint and not curve_marks.has(key):
            curve_marks[key] = processed_day


func _choose_ending(status: Dictionary) -> String:
    var entries: Array = status.get("endings", [])
    var preferred := ""
    for entry in entries:
        if entry is Dictionary and String(entry.get("id", "")) == "ending_merchant" and bool(entry.get("unlocked", false)):
            preferred = "ending_merchant"
            break
    if preferred.is_empty():
        for entry in entries:
            if entry is Dictionary and bool(entry.get("unlocked", false)):
                preferred = String(entry.get("id", ""))
                break
    if preferred.is_empty():
        return ""
    var picked := EndingsSystem.choose(GameState, preferred, Data.endings)
    return preferred if bool(picked.get("ok", false)) else ""