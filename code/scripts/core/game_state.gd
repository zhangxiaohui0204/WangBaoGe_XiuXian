extends Node
## 全局游戏状态：日历 / 灵石 / 修为 / 库存 / 雇员 / 宗门 / 生产 / 拍卖 / 地区。
## 数值变更统一走这里；规则计算在 systems/，UI 只读状态与发指令。

const StorySystem = preload("res://scripts/systems/story.gd")
const MarketSystem = preload("res://scripts/systems/market.gd")
const EndingsSystem = preload("res://scripts/systems/endings.gd")
const EmployeesSystem = preload("res://scripts/systems/employees.gd")
const AchievementsSystem = preload("res://scripts/systems/achievements.gd")
const DailySystem = preload("res://scripts/systems/daily_tasks.gd")
const DecorationSystem = preload("res://scripts/systems/decorations.gd")

var day := 1
var month := 1
var shop_level := 1
var money := 500
var reputation := 10
var cultivation := 0
var realm_index := 0
var seed_value := 0

var inventory: Dictionary = {}
var today: Dictionary = {}
var totals: Dictionary = {}
var queue: Array = []
var time_left := 0
var employees: Array = []
var production: Dictionary = {}
var craft_seq := 0
var faction: Dictionary = {}
var sect: Dictionary = {}
var events: Dictionary = {}
var auction: Dictionary = {}
var consignments: Array = []
var commissions: Dictionary = {}
var region: Dictionary = {}
var auto_restock := true
var suspect: Dictionary = {}
var suspect_checks := 0
var stolen_heat := 0
var last_sales: Dictionary = {}
var story: Dictionary = {}
var market: Dictionary = {}
var ending: Dictionary = {}
var legacy: Dictionary = {}
var achievements: Dictionary = {}
var daily: Dictionary = {}
var decorations: Dictionary = {}
var tutorial: Dictionary = {}
var insight: Dictionary = {}
## 历史最高修为：主线修为类目标按此判定，避免参悟消耗导致进度倒退（M14-2）。
var cultivation_peak := 0


func _ready() -> void:
    pass


# ────────────────────────── 新档与默认结构 ──────────────────────────

func _default_today() -> Dictionary:
    return {
        "revenue": 0, "cost": 0, "deals": 0, "walked": 0,
        "left": 0, "autoServed": 0, "crafted": 0, "eventsHandled": 0,
        "byCategory": {},
    }


func _default_totals() -> Dictionary:
    return {
        "revenue": 0, "cost": 0, "deals": 0, "days": 0, "restock": 0, "wages": 0,
        "left": 0, "autoServed": 0, "crafted": 0, "tax": 0, "rent": 0,
        "auctionSpend": 0, "auctionWins": 0, "consignment": 0, "commissionReward": 0,
    }


func _default_production() -> Dictionary:
    return {
        "alchemy": {"level": 0, "queue": [], "employeeId": ""},
        "forge": {"level": 0, "queue": [], "employeeId": ""},
    }


func _default_sect() -> Dictionary:
    return {
        "id": "sect_taixu", "favor": 0, "debt": 0, "debtMonths": 0,
        "nextTaxDay": 30, "monthRevenue": 0, "switched": false, "supportOffer": null,
    }


func _default_faction() -> Dictionary:
    return {"id": "", "chosen": false}


func _default_region() -> Dictionary:
    return {
        "current": "region_luoxia", "unlocked": ["region_luoxia"],
        "rent": 0, "taxModifier": 1.0, "risk": 1.0,
        "customerModifier": 1.0, "budgetModifier": 1.0,
    }


func _default_tutorial() -> Dictionary:
    # 新手引导状态：step 0~6（6 即走完），done 完成后不再触发，skipped 为主动跳过；
    # marks 记录 UI 侧上报的一次性判定键（篮子 / 主线弹窗）。
    return {"step": 0, "done": false, "skipped": false, "marks": {}}


func _default_insight() -> Dictionary:
    # 悟性：元婴中期封顶后用富余修为换取（M14-2）。
    return {"points": 0, "total": 0, "allocated": {}}


func _apply_defaults(new_seed: int) -> void:
    day = 1
    month = 1
    shop_level = int(Rules.RULES["startShopLevel"])
    money = int(Rules.RULES["startMoney"])
    reputation = int(Rules.RULES["startReputation"])
    cultivation = 0
    realm_index = 0
    seed_value = new_seed
    inventory = {}
    today = _default_today()
    totals = _default_totals()
    queue = []
    employees = []
    production = _default_production()
    craft_seq = 0
    faction = _default_faction()
    sect = _default_sect()
    events = {"pending": [], "history": []}
    auction = {"nextDay": 30, "lots": []}
    consignments = []
    commissions = {"nextDay": 30, "available": [], "active": []}
    region = _default_region()
    auto_restock = true
    suspect = {}
    suspect_checks = 0
    stolen_heat = 0
    last_sales = {}
    story = StorySystem.default_story()
    market = MarketSystem.empty_market()
    ending = EndingsSystem.default_ending()
    legacy = EndingsSystem.default_legacy()
    achievements = AchievementsSystem.default_achievements()
    daily = DailySystem.empty_daily()
    decorations = DecorationSystem.default_decorations()
    tutorial = _default_tutorial()
    insight = _default_insight()
    cultivation_peak = 0
    time_left = time_slots_for()


func new_game(new_seed: int = 0, faction_id: String = "", faction_chosen: bool = false, carried_legacy: Dictionary = {}) -> void:
    if new_seed == 0:
        new_seed = int(Time.get_unix_time_from_system())
    _apply_defaults(new_seed)
    legacy = EndingsSystem.sanitize_legacy(carried_legacy)
    if int(legacy.get("runs", 0)) > 0:
        reputation += int(Rules.RULES["legacyReputationBonus"])
    var chosen := faction_chosen or not faction_id.is_empty()
    faction = {"id": String(faction_id), "chosen": chosen}
    var cap := cap_for()
    for goods_id in Data.goods_ids():
        var item: Dictionary = Data.get_goods(String(goods_id))
        inventory[String(goods_id)] = cap if Economy.is_available(self, item) else 0
    # 二周目新档默认跳过引导（docs/M12_PLAN.md §3.3）。
    if int(legacy.get("runs", 0)) > 0:
        tutorial = {"step": int((Data.tutorial.get("steps", []) as Array).size()), "done": true, "skipped": false}
    time_left = time_slots_for()


func faction_id() -> String:
    return String(faction.get("id", ""))


func has_faction() -> bool:
    return bool(faction.get("chosen", false)) and not faction_id().is_empty()


func owner_cast() -> String:
    var info := Data.get_faction(faction_id())
    if info.is_empty():
        return "owner"
    return String(info.get("owner_cast", "owner"))


# ────────────────────────── 等级与时辰 ──────────────────────────

func level_info() -> Dictionary:
    return Economy.level_info(self, Data.shop_levels)


func next_level_info() -> Dictionary:
    return Economy.next_level_info(self, Data.shop_levels)


func cap_for() -> int:
    return Economy.cap_for(self, Data.shop_levels)


func clerk_count() -> int:
    var count := 0
    for item in employees:
        if item is Dictionary and String(item.get("role", "")) == "clerk":
            count += 1
    return count


func guard_count() -> int:
    var count := 0
    for item in employees:
        if item is Dictionary and String(item.get("role", "")) == "guard":
            count += 1
    return count


func employee_slots() -> int:
    var info := level_info()
    return max(1, int(info.get("employee_slots", 1)))


func employee_realm_cap() -> int:
    var info := level_info()
    return max(0, int(info.get("employee_realm_cap", 10)))


func time_slots_for() -> int:
    return max(1, int(Rules.RULES["baseTimeSlots"]) + clerk_count())


func employee_wage_total() -> int:
    var total := 0
    for item in employees:
        if item is Dictionary:
            total += max(0, int(item.get("wage", 0)))
    return total


# ────────────────────────── 库存与数值 ──────────────────────────

func stock_of(goods_id: String) -> int:
    return max(0, int(inventory.get(goods_id, 0)))


func take_stock(goods_id: String, count: int = 1) -> void:
    inventory[goods_id] = max(0, stock_of(goods_id) - count)


func add_stock(goods_id: String, count: int) -> void:
    inventory[goods_id] = max(0, stock_of(goods_id) + count)


func add_money(delta: int) -> void:
    money = max(0, money + delta)
    EventBus.money_changed.emit(money, delta)


func add_reputation(delta: int) -> void:
    reputation = clampi(reputation + delta, -100, 100)
    EventBus.reputation_changed.emit(reputation, delta)


func add_cultivation(delta: int) -> void:
    cultivation = max(0, cultivation + delta)
    cultivation_peak = maxi(cultivation_peak, cultivation)
    EventBus.cultivation_changed.emit(cultivation, realm_name())


# ────────────────────────── 悟性（M14-2）──────────────────────────

## 是否可参悟：需元婴中期封顶 + 修为达到单次消耗。
func can_insight() -> Dictionary:
    var max_index := Rules.REALMS.size() - 1
    if realm_index < max_index:
        return {"ok": false, "reason": "需先至%s" % Rules.realm_name_at(max_index), "cost": InsightSystem.COST}
    if cultivation < InsightSystem.COST:
        return {"ok": false, "reason": "修为不足，需 %d" % InsightSystem.COST, "cost": InsightSystem.COST}
    return {"ok": true, "reason": "", "cost": InsightSystem.COST}


## 参悟一次：扣修为、加一点可用悟性。
func insight_once(_insights: Array = []) -> Dictionary:
    var check := can_insight()
    if not bool(check.get("ok", false)):
        return check
    cultivation = max(0, cultivation - InsightSystem.COST)
    var info := _default_insight()
    if insight is Dictionary:
        info = (insight as Dictionary).duplicate(true)
        if not (info.get("allocated") is Dictionary):
            info["allocated"] = {}
    info["points"] = int(info.get("points", 0)) + 1
    info["total"] = int(info.get("total", 0)) + 1
    insight = info
    EventBus.cultivation_changed.emit(cultivation, realm_name())
    return {"ok": true, "insight": info.duplicate(true), "cost": InsightSystem.COST}


## 分配一点悟性到指定条目。
func allocate_insight(insights: Array, insight_id: String) -> Dictionary:
    return InsightSystem.allocate(self, insights, insight_id)


# ────────────────────────── 境界与突破 ──────────────────────────

func realm_name() -> String:
    return Rules.realm_name_at(realm_index)


func next_realm_need() -> int:
    return Rules.next_realm_need(realm_index)


func next_realm_info() -> Dictionary:
    return Rules.next_realm_info(realm_index)


func can_breakthrough() -> Dictionary:
    var next := Rules.next_realm_info(realm_index)
    if next.is_empty():
        return {"ok": false, "reason": "已至最高境界", "next": {}, "cost": 0}
    var need := int(next.get("need", 0))
    var cost := int(next.get("cost", 0))
    if cultivation < need:
        return {"ok": false, "reason": "修为不足，需 %d" % need, "next": next, "cost": cost}
    if money < cost:
        return {"ok": false, "reason": "灵石不足，需 %d" % cost, "next": next, "cost": cost}
    return {"ok": true, "reason": "", "next": next, "cost": cost}


func breakthrough() -> Dictionary:
    var check := can_breakthrough()
    if not bool(check.get("ok", false)):
        return check
    money = max(0, money - int(check.get("cost", 0)))
    realm_index = Rules.clamp_realm_index(realm_index) + 1
    EventBus.cultivation_changed.emit(cultivation, realm_name())
    EventBus.realm_advanced.emit(realm_name())
    return {"ok": true, "realm": Rules.REALMS[realm_index], "cost": int(check.get("cost", 0))}


# ────────────────────────── 交易 ──────────────────────────

func record_deal(goods_id: String, price: int) -> void:
    var item: Dictionary = Data.get_goods(goods_id)
    var cost := int(item.get("cost", 0))
    var profit := price - cost
    var category := String(item.get("category", ""))

    today["revenue"] = int(today.get("revenue", 0)) + price
    today["cost"] = int(today.get("cost", 0)) + cost
    today["deals"] = int(today.get("deals", 0)) + 1
    if not (today.get("byCategory") is Dictionary):
        today["byCategory"] = {}
    var by_category: Dictionary = today["byCategory"]
    by_category[category] = int(by_category.get(category, 0)) + 1

    totals["revenue"] = int(totals.get("revenue", 0)) + price
    totals["cost"] = int(totals.get("cost", 0)) + cost
    totals["deals"] = int(totals.get("deals", 0)) + 1

    take_stock(goods_id, 1)
    add_money(price)

    var insight: int = max(1, int(round(float(profit) * float(Rules.RULES["insightRate"]))))
    add_cultivation(insight)
    EventBus.deal_closed.emit(String(item.get("name", goods_id)), price, profit)


## 整单成交：按基础价权重把总价摊到每件货，再逐件记成交
func record_basket_deal(items: Array, total_price: int) -> Array:
    var base_sum := 0
    for item in items:
        if item is Dictionary:
            var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
            base_sum += max(1, int(goods.get("base_price", 1)))
    var total: int = max(0, total_price)
    var allocated := 0
    var results: Array = []
    for index in items.size():
        var item: Dictionary = items[index]
        var goods_id := String(item.get("id", ""))
        var goods: Dictionary = Data.get_goods(goods_id)
        var weight: int = max(1, int(goods.get("base_price", 1)))
        var share := total - allocated
        if index < items.size() - 1:
            share = int(round(float(total) * float(weight) / float(base_sum)))
        allocated += share
        record_deal(goods_id, share)
        results.append({"id": goods_id, "price": share})
    return results


func record_walkaway() -> void:
    today["walked"] = int(today.get("walked", 0)) + 1
    add_reputation(-1)


## 卖赝品被当场识破：返回是否识破（会扣声望、消耗一次嫌疑）
func exposure_check(goods_id: String) -> Dictionary:
    var count := int(suspect.get(goods_id, 0))
    if count <= 0:
        return {"exposed": false, "left": 0}
    suspect_checks += 1
    var rng := Rules.rng_for("suspect|%d|%d|%s" % [suspect_checks, seed_value, goods_id])
    # 神识悟性降低识破概率（M14-2）；随机数调用次数不变，parity 安全。
    var reduction := InsightSystem.bonus(self, Data.insights, "expose_reduction")
    var chance := clampf(float(Rules.RULES["fakeExposeChance"]) * (1.0 - reduction), 0.0, 1.0)
    var exposed := rng.randf() < chance
    if exposed:
        suspect[goods_id] = max(0, count - 1)
        add_reputation(-8)
        return {"exposed": true, "left": count - 1}
    return {"exposed": false, "left": count}


# ────────────────────────── 日结（G0：保留 M0 行为）──────────────────────────

func end_day() -> Dictionary:
    add_cultivation(int(Rules.RULES["meditateGain"]))

    var closed := Employees.close_queue(self, queue, Data.goods.values())
    var crafted := Crafting.advance_production(
        self, Data.goods.values(), Data.shop_levels, Data.recipes, Data.buildings,
    )
    var consignment_results := Auction.process_consignments(self, Data.goods.values(), Data.shop_levels)
    var commission_results := Auction.process_commissions(self, Data.sects)

    var rent: int = max(0, int(region.get("rent", 0)))
    var paid_rent: int = min(money, rent)
    money -= paid_rent
    totals["rent"] = int(totals.get("rent", 0)) + paid_rent

    var profit := int(today.get("revenue", 0)) - int(today.get("cost", 0))
    var report := {
        "day": day,
        "revenue": int(today.get("revenue", 0)),
        "cost": int(today.get("cost", 0)),
        "profit": profit,
        "deals": int(today.get("deals", 0)),
        "walked": int(today.get("walked", 0)),
        "leftUnserved": int(closed.get("left", 0)),
        "autoServed": int(closed.get("served", 0)),
        "crafted": crafted,
        "consignments": consignment_results,
        "commissions": commission_results,
        "rent": paid_rent,
        "meditate": int(Rules.RULES["meditateGain"]),
        "level": shop_level,
        "tax": 0,
        "taxPaid": 0,
        "taxDebt": 0,
        "taxExempt": false,
        "supportOffer": false,
        "wages": 0,
        "wageShortfall": 0,
        "employeePromotions": [],
        "achievements": [],
        "achievementMilestones": [],
        "quit": [],
        "restock": 0,
    }

    for employee in employees:
        if employee is Dictionary:
            EmployeesSystem.add_exp(employee, int(Rules.RULES["employeeDailyExp"]))
    report["employeePromotions"] = EmployeesSystem.sync_levels(self, Data.employee_levels)

    # 工资：按顺序支付；付不起的累计欠薪，连续 3 天离职
    var wage_total := employee_wage_total()
    var remaining := money
    var paid := 0
    for employee in employees:
        if not (employee is Dictionary):
            continue
        var wage: int = max(0, int(employee.get("wage", 0)))
        if remaining >= wage:
            remaining -= wage
            paid += wage
            employee["unpaidDays"] = 0
        else:
            employee["unpaidDays"] = int(employee.get("unpaidDays", 0)) + 1
    money = remaining
    totals["wages"] = int(totals.get("wages", 0)) + paid
    report["wages"] = paid
    report["wageShortfall"] = max(0, wage_total - paid)

    var quitters: Array = []
    var kept: Array = []
    for employee in employees:
        if not (employee is Dictionary):
            continue
        if int(employee.get("unpaidDays", 0)) >= int(Rules.RULES["unpaidQuitDays"]):
            quitters.append(employee)
        else:
            kept.append(employee)
    if not quitters.is_empty():
        employees = kept
        var quit_names: Array = []
        for employee in quitters:
            Employees.detach_employee(self, String(employee.get("id", "")))
            quit_names.append(String(employee.get("name", "雇员")))
        report["quit"] = quit_names

    var tax_result := Sect.settle_tax(self, Data.goods.values(), Data.sects)
    report["tax"] = int(tax_result.get("tax", 0))
    report["taxPaid"] = int(tax_result.get("taxPaid", 0))
    report["taxDebt"] = int(tax_result.get("taxDebt", 0))
    report["taxExempt"] = bool(tax_result.get("taxExempt", false))
    report["supportOffer"] = bool(tax_result.get("supportOffer", false))

    if stolen_heat > 0:
        var stolen_rng := Rules.rng_for("stolen|%d|%d" % [day, seed_value])
        if stolen_rng.randf() < float(Rules.RULES["stolenInvestigateChance"]):
            var penalty := 200 + int(round(stolen_rng.randf() * 300.0))
            money = max(0, money - penalty)
            add_reputation(-8)
            stolen_heat = 0
            report["stolenPenalty"] = penalty
        else:
            stolen_heat = max(0, stolen_heat - 1)

    last_sales = {}
    if today.get("byCategory") is Dictionary:
        last_sales = (today["byCategory"] as Dictionary).duplicate()

    MarketSystem.record_market_day(self, Data.rivals)
    totals["days"] = int(totals.get("days", 0)) + 1
    day += 1
    month = int(floor(float(day - 1) / 30.0)) + 1
    today = _default_today()
    daily = DailySystem.generate(self, Data.daily_tasks)
    queue = []
    time_left = time_slots_for()
    for employee in employees:
        if employee is Dictionary:
            employee["servedToday"] = 0
            employee["trainedToday"] = false

    if auto_restock:
        report["restock"] = Economy.restock(self, Data.goods.values(), Data.shop_levels)

    report["achievements"] = AchievementsSystem.sync(self, Data.achievements)
    report["achievementMilestones"] = AchievementsSystem.grant_milestones(self, Data.achievement_milestones)
    report["story"] = StorySystem.sync(self, Data.story, Data.endings).get("advanced", [])
    EventBus.day_ended.emit(report)
    return report


# ────────────────────────── 存档 ──────────────────────────

func to_dict() -> Dictionary:
    return {
        "day": day,
        "month": month,
        "shop_level": shop_level,
        "money": money,
        "reputation": reputation,
        "cultivation": cultivation,
        "realm_index": realm_index,
        "seed": seed_value,
        "inventory": inventory.duplicate(true),
        "today": today.duplicate(true),
        "totals": totals.duplicate(true),
        "queue": queue.duplicate(true),
        "time_left": time_left,
        "employees": employees.duplicate(true),
        "production": production.duplicate(true),
        "craft_seq": craft_seq,
        "faction": faction.duplicate(true),
        "sect": sect.duplicate(true),
        "events": events.duplicate(true),
        "auction": auction.duplicate(true),
        "consignments": consignments.duplicate(true),
        "commissions": commissions.duplicate(true),
        "region": region.duplicate(true),
        "auto_restock": auto_restock,
        "suspect": suspect.duplicate(true),
        "suspect_checks": suspect_checks,
        "stolen_heat": stolen_heat,
        "last_sales": last_sales.duplicate(true),
        "story": story.duplicate(true),
        "market": market.duplicate(true),
        "ending": ending.duplicate(true),
        "legacy": legacy.duplicate(true),
        "achievements": achievements.duplicate(true),
        "daily": daily.duplicate(true),
        "decorations": decorations.duplicate(true),
        "tutorial": tutorial.duplicate(true),
        "insight": insight.duplicate(true),
        "cultivationPeak": cultivation_peak,
    }


func from_payload(payload: Dictionary) -> bool:
    if payload.is_empty():
        return false
    var version := _to_int(payload.get("version", 0), 0)
    if version < 1 or version > int(SaveManager.SAVE_VERSION):
        return false
    var raw = payload.get("state", {})
    if not (raw is Dictionary) or (raw as Dictionary).is_empty():
        return false

    var raw_dict: Dictionary = raw
    var old_seed := _to_int(raw_dict.get("seed", raw_dict.get("rng_seed", 0)), 0)
    _apply_defaults(old_seed)

    day = max(1, _to_int(raw_dict.get("day", 1), 1))
    month = int(floor(float(day - 1) / 30.0)) + 1
    money = max(0, _to_int(raw_dict.get("money", int(Rules.RULES["startMoney"])), int(Rules.RULES["startMoney"])))
    reputation = clampi(_to_int(raw_dict.get("reputation", int(Rules.RULES["startReputation"])), int(Rules.RULES["startReputation"])), -100, 100)
    cultivation = max(0, _to_int(raw_dict.get("cultivation", 0), 0))
    realm_index = Rules.clamp_realm_index(_to_int(raw_dict.get("realm_index", 0), 0))
    auto_restock = bool(raw_dict.get("auto_restock", true))
    suspect_checks = max(0, _to_int(raw_dict.get("suspect_checks", 0), 0))
    stolen_heat = max(0, _to_int(raw_dict.get("stolen_heat", 0), 0))
    craft_seq = max(0, _to_int(raw_dict.get("craft_seq", 0), 0))

    if version >= 2:
        shop_level = max(1, _to_int(raw_dict.get("shop_level", 1), 1))

    faction = _sanitize_faction(raw_dict.get("faction", {}))

    var raw_inv = raw_dict.get("inventory", {})
    inventory = {}
    for goods_id in Data.goods_ids():
        var key := String(goods_id)
        var raw_value = 0
        if raw_inv is Dictionary:
            raw_value = (raw_inv as Dictionary).get(key, 0)
        inventory[key] = max(0, _to_int(raw_value, 0))

    today = _sanitize_today(raw_dict.get("today", {}))
    totals = _sanitize_totals(raw_dict.get("totals", {}))
    queue = _sanitize_array(raw_dict.get("queue", []))
    employees = _sanitize_employees(raw_dict.get("employees", []))
    production = _sanitize_production(raw_dict.get("production", {}))
    sect = _merge_default(_default_sect(), raw_dict.get("sect", {}))
    events = _sanitize_events(raw_dict.get("events", {}))
    auction = _sanitize_auction(raw_dict.get("auction", {}))
    consignments = _sanitize_array(raw_dict.get("consignments", []))
    commissions = _sanitize_commissions(raw_dict.get("commissions", {}))
    region = _sanitize_region(raw_dict.get("region", {}))
    suspect = _sanitize_int_map(raw_dict.get("suspect", {}))
    last_sales = _sanitize_int_map(raw_dict.get("last_sales", {}))
    story = StorySystem.sanitize_story(raw_dict.get("story", {}))
    market = MarketSystem.sanitize_market(raw_dict.get("market", {}))
    ending = EndingsSystem.sanitize_ending(raw_dict.get("ending", {}))
    legacy = EndingsSystem.sanitize_legacy(raw_dict.get("legacy", {}))
    achievements = AchievementsSystem.sanitize_achievements(raw_dict.get("achievements", {}))
    daily = DailySystem.sanitize_daily(raw_dict.get("daily", {}))
    decorations = DecorationSystem.sanitize_decorations(raw_dict.get("decorations", {}))
    tutorial = _sanitize_tutorial(raw_dict.get("tutorial", null))
    insight = _sanitize_insight(raw_dict.get("insight", null))
    # 旧档缺 cultivationPeak：回退到当前修为，保证主线判定不倒退。
    cultivation_peak = maxi(
        max(0, _to_int(raw_dict.get("cultivationPeak", 0), 0)),
        cultivation,
    )

    var slots := time_slots_for()
    time_left = clampi(_to_int(raw_dict.get("time_left", slots), slots), 0, slots)
    return true


func _sanitize_today(source) -> Dictionary:
    var result := _default_today()
    if not (source is Dictionary):
        return result
    for key in ["revenue", "cost", "deals", "walked", "left", "autoServed", "crafted", "eventsHandled"]:
        result[key] = max(0, _to_int((source as Dictionary).get(key, 0), 0))
    var raw_cat = (source as Dictionary).get("byCategory", {})
    var by_category := {}
    if raw_cat is Dictionary:
        for key in (raw_cat as Dictionary).keys():
            by_category[String(key)] = max(0, _to_int((raw_cat as Dictionary)[key], 0))
    result["byCategory"] = by_category
    return result


func _sanitize_totals(source) -> Dictionary:
    var result := _default_totals()
    if source is Dictionary:
        for key in result.keys():
            result[key] = max(0, _to_int((source as Dictionary).get(key, 0), 0))
    return result


func _sanitize_tutorial(source) -> Dictionary:
    # 步数上限由数据表决定，不在脚本写死（DEV_CONVENTIONS §二.1）。
    var max_step := maxi(int((Data.tutorial.get("steps", []) as Array).size()), 1)
    # 字段缺失或类型不对即旧档：默认已引导，老玩家不被强制教学（docs/M12_PLAN.md §3.5）。
    if not (source is Dictionary):
        return {"step": max_step, "done": true, "skipped": false, "marks": {}}
    var raw: Dictionary = source
    var step := clampi(_to_int(raw.get("step", 0), 0), 0, max_step)
    var done := _to_bool(raw.get("done", false))
    var skipped := _to_bool(raw.get("skipped", false))
    var marks := _sanitize_marks(raw.get("marks", {}))
    # 跳过视为完成；完成即走满上限步，保证状态自洽。
    if skipped:
        done = true
    if done:
        step = max_step
    return {"step": step, "done": done, "skipped": skipped, "marks": marks}


## 引导标记：只保留值为真的字符串键，避免脏存档把任意数据带进状态。
func _sanitize_marks(source) -> Dictionary:
    var result := {}
    if not (source is Dictionary):
        return result
    for key in (source as Dictionary).keys():
        var name := String(key)
        if name.is_empty():
            continue
        if _to_bool((source as Dictionary)[key]):
            result[name] = true
    return result


func _sanitize_insight(source) -> Dictionary:
    # 字段缺失或类型不对即旧档：全部归零（M14-2）。
    if not (source is Dictionary):
        return _default_insight()
    var raw: Dictionary = source
    var allocated := {}
    var raw_allocated = raw.get("allocated", {})
    if raw_allocated is Dictionary:
        for key in (raw_allocated as Dictionary).keys():
            var name: String = String(key)
            if name.is_empty():
                continue
            var used: int = max(0, _to_int((raw_allocated as Dictionary)[key], 0))
            if used > 0:
                allocated[name] = used
    return {
        "points": max(0, _to_int(raw.get("points", 0), 0)),
        "total": max(0, _to_int(raw.get("total", 0), 0)),
        "allocated": allocated,
    }


func _to_bool(value) -> bool:
    # 布尔归一：真值按 bool / 非零数 / 非空串处理，其余为假。
    if value is bool:
        return value
    if value is int or value is float:
        return value != 0
    if value is String:
        return not String(value).is_empty()
    return false


func _sanitize_employees(source) -> Array:
    var result: Array = []
    if not (source is Array):
        return result
    for item in source:
        if not (item is Dictionary):
            continue
        var raw: Dictionary = item
        if String(raw.get("id", "")) == "":
            continue
        var legacy_level: int = max(1, _to_int(raw.get("level", 1), 1))
        var legacy_skill := clampi(_to_int(raw.get("skill", 0), 0), 0, 5)
        var has_growth := raw.has("exp") or raw.has("base_wage")
        result.append({
            "id": String(raw.get("id", "")),
            "name": String(raw.get("name", "雇员")),
            "role": String(raw.get("role", "clerk")),
            "realm_index": clampi(_to_int(raw.get("realm_index", (legacy_level - 1) * 2 + 2), 0), 0, 16),
            "craft": clampi(_to_int(raw.get("craft", legacy_skill), 0), 0, 8),
            "sales": clampi(_to_int(raw.get("sales", legacy_skill), 0), 0, 8),
            "wage": max(0, _to_int(raw.get("wage", 0), 0)),
            "base_wage": max(0, _to_int(raw.get("base_wage", raw.get("wage", 0)), 0)),
            "exp": max(0, _to_int(raw.get("exp", 0), 0)),
            "level": clampi(_to_int(raw.get("level", 1), 1), 1, 5) if has_growth else 1,
            "trainedToday": bool(raw.get("trainedToday", false)),
            "auto_serve_limit": max(0, _to_int(raw.get("auto_serve_limit", 1), 1)),
            "traits": EmployeesSystem.sanitize_traits(raw.get("traits", [])),
            "servedToday": max(0, _to_int(raw.get("servedToday", 0), 0)),
            "unpaidDays": max(0, _to_int(raw.get("unpaidDays", 0), 0)),
        })
    return result


func _sanitize_production(source) -> Dictionary:
    var result := _default_production()
    if not (source is Dictionary):
        return result
    for building_id in ["alchemy", "forge"]:
        var raw_building = (source as Dictionary).get(building_id, {})
        if raw_building is Dictionary:
            var merged := _merge_default(result[building_id], raw_building)
            merged["level"] = max(0, _to_int(merged.get("level", 0), 0))
            merged["employeeId"] = String(merged.get("employeeId", ""))
            merged["queue"] = _sanitize_array(merged.get("queue", []))
            result[building_id] = merged
    return result


func _sanitize_events(source) -> Dictionary:
    var result := {"pending": [], "history": []}
    if source is Dictionary:
        result["pending"] = _sanitize_array((source as Dictionary).get("pending", []))
        result["history"] = _sanitize_array((source as Dictionary).get("history", []))
    return result


func _sanitize_auction(source) -> Dictionary:
    var result := {"nextDay": 30, "lots": []}
    if source is Dictionary:
        result["nextDay"] = max(0, _to_int((source as Dictionary).get("nextDay", 30), 30))
        result["lots"] = _sanitize_array((source as Dictionary).get("lots", []))
    return result


func _sanitize_commissions(source) -> Dictionary:
    var result := {"nextDay": 30, "available": [], "active": []}
    if source is Dictionary:
        result["nextDay"] = max(0, _to_int((source as Dictionary).get("nextDay", 30), 30))
        result["available"] = _sanitize_array((source as Dictionary).get("available", []))
        result["active"] = _sanitize_array((source as Dictionary).get("active", []))
    return result


func _sanitize_region(source) -> Dictionary:
    var result := _default_region()
    if not (source is Dictionary):
        return result
    var region_dict: Dictionary = source
    result["current"] = String(region_dict.get("current", "region_luoxia"))
    var unlocked = region_dict.get("unlocked", ["region_luoxia"])
    if unlocked is Array:
        var cleaned: Array = []
        for item in unlocked:
            cleaned.append(String(item))
        if cleaned.is_empty():
            cleaned.append("region_luoxia")
        result["unlocked"] = cleaned
    result["rent"] = max(0, _to_int(region_dict.get("rent", 0), 0))
    result["taxModifier"] = max(0.1, _to_float(region_dict.get("taxModifier", 1.0), 1.0))
    result["risk"] = max(0.1, _to_float(region_dict.get("risk", 1.0), 1.0))
    result["customerModifier"] = max(0.1, _to_float(region_dict.get("customerModifier", 1.0), 1.0))
    result["budgetModifier"] = max(0.1, _to_float(region_dict.get("budgetModifier", 1.0), 1.0))
    return result


func _sanitize_int_map(source) -> Dictionary:
    var result := {}
    if source is Dictionary:
        for key in (source as Dictionary).keys():
            var value := _to_int((source as Dictionary)[key], 0)
            if value > 0:
                result[String(key)] = value
    return result


func _sanitize_faction(source) -> Dictionary:
    var result := _default_faction()
    if source is Dictionary:
        var raw_id := String((source as Dictionary).get("id", ""))
        result["id"] = raw_id
        result["chosen"] = bool((source as Dictionary).get("chosen", false)) or not raw_id.is_empty()
    return result


func _sanitize_array(source) -> Array:
    if source is Array:
        return (source as Array).duplicate(true)
    return []


func _merge_default(defaults: Dictionary, source) -> Dictionary:
    var result := defaults.duplicate(true)
    if source is Dictionary:
        for key in (source as Dictionary).keys():
            result[key] = (source as Dictionary)[key]
    return result


func _to_int(value, fallback: int) -> int:
    if value is int:
        return value
    if value is float:
        return int(value)
    if value is bool:
        return 1 if value else 0
    if value is String and String(value).is_valid_int():
        return int(value)
    return fallback


func _to_float(value, fallback: float) -> float:
    if value is float:
        return value
    if value is int:
        return float(value)
    if value is String and String(value).is_valid_float():
        return float(value)
    return fallback