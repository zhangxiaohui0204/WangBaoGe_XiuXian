class_name Economy
extends RefCounted
## 行情与经营规则：基础价 × 灵气潮汐 × 当日浮动；
## 店铺等级、库存上限、补货与升级。纯函数，按日期定种，同存档同一天结果一致。


static func tide_factor(day: int, seed_value: int) -> float:
    var rng := Rules.rng_for("tide|%d|%d" % [day, seed_value])
    var phase := float(day % 7) / 7.0 * TAU
    var factor := 1.0 + sin(phase) * float(Rules.RULES["tideAmplitude"]) + (rng.randf() - 0.5) * float(Rules.RULES["tideJitter"])
    return factor


static func market_price(goods_id: String, day: int, seed_value: int) -> int:
    var item: Dictionary = Data.get_goods(goods_id)
    var base := float(item.get("base_price", 10))
    var rng := Rules.rng_for("price|%s|%d|%d" % [goods_id, day, seed_value])
    var daily := float(Rules.RULES["priceJitterMin"]) + rng.randf() * float(Rules.RULES["priceJitterRange"])
    var price := int(round(base * tide_factor(day, seed_value) * daily))
    if price < 1:
        price = 1
    return price


static func level_info_for_level(level: int, shop_levels: Array) -> Dictionary:
    for item in shop_levels:
        if item is Dictionary and int(item.get("level", 0)) == level:
            return item
    if not shop_levels.is_empty() and shop_levels[0] is Dictionary:
        return shop_levels[0]
    return {
        "level": 1, "name": "破铺", "cost": 0, "cultivation": 0,
        "customers_per_day": 3, "stock_cap": 3, "employee_slots": 1,
        "budget_scale": 1.0, "peddler_chance": 0.12,
    }


static func level_info(state, shop_levels: Array) -> Dictionary:
    return level_info_for_level(int(state.shop_level), shop_levels)


static func next_level_info(state, shop_levels: Array) -> Dictionary:
    for item in shop_levels:
        if item is Dictionary and int(item.get("level", 0)) == int(state.shop_level) + 1:
            return item
    return {}


static func cap_for(state, shop_levels: Array) -> int:
    var info := level_info(state, shop_levels)
    return max(1, int(info.get("stock_cap", 3)))


static func is_unlocked(goods: Dictionary, shop_level: int) -> bool:
    return int(goods.get("unlock_level", 1)) <= shop_level


static func faction_id_of(state) -> String:
    var info = state.faction
    if info is Dictionary:
        return String((info as Dictionary).get("id", ""))
    return ""


static func faction_allows(goods: Dictionary, faction_id: String) -> bool:
    var list = goods.get("factions", [])
    if not (list is Array) or (list as Array).is_empty():
        return true
    return (list as Array).has(faction_id)


## 可售判定：等级解锁 + 本道途专属。共享货无 factions 字段，任何道途都可用。
static func is_available(state, goods: Dictionary) -> bool:
    if goods.is_empty():
        return false
    return is_unlocked(goods, int(state.shop_level)) and faction_allows(goods, faction_id_of(state))


## 配方势力过滤（M13-4-2）：只用于列表展示；炼制队列按 id 查找，不受此限制。
static func recipe_allowed(state, recipe: Dictionary) -> bool:
    if recipe.is_empty():
        return false
    return faction_allows(recipe, faction_id_of(state))


static func available_goods(state, goods_list: Array) -> Array:
    var result: Array = []
    for goods in goods_list:
        if goods is Dictionary and is_available(state, goods):
            result.append(goods)
    return result


static func unlocked_goods(state, goods_list: Array) -> Array:
    return available_goods(state, goods_list)


static func locked_goods(state, goods_list: Array) -> Array:
    var result: Array = []
    var faction_id := faction_id_of(state)
    for goods in goods_list:
        if not (goods is Dictionary):
            continue
        if not faction_allows(goods, faction_id):
            continue
        if not is_unlocked(goods, int(state.shop_level)):
            result.append(goods)
    return result


# ────────────────────────── 补货 ──────────────────────────

## 补货保留金：自动补货后必须留下的现金（M12-2-3，D8=A）。
## 取「当日房租 + 当日工资」与固定下限 500 的较大值。
static func restock_reserve(state) -> Dictionary:
    var rent: int = max(0, int((state.region as Dictionary).get("rent", 0)))
    var wages: int = 0
    if state.employees is Array:
        for item in state.employees:
            if item is Dictionary:
                wages += max(0, int((item as Dictionary).get("wage", 0)))
    var floor_value := int(Rules.RULES["restockReserveFloor"])
    var total: int = maxi(rent + wages, floor_value)
    return {"rent": rent, "wages": wages, "floor": floor_value, "total": total}


static func restock_needs(state, goods_list: Array, shop_levels: Array) -> Dictionary:
    var cap := cap_for(state, shop_levels)
    var needs: Array = []
    var full_cost := 0
    for goods in goods_list:
        if not (goods is Dictionary):
            continue
        var goods_id := String(goods.get("id", ""))
        if not is_available(state, goods):
            continue
        var have: int = min(int(state.stock_of(goods_id)), cap)
        var gap := cap - have
        var cost: int = max(0, int(goods.get("cost", 0)))
        if gap > 0:
            needs.append({"id": goods_id, "gap": gap, "cost": cost})
            full_cost += gap * cost
    return {"cap": cap, "needs": needs, "fullCost": full_cost}


static func restock_quote(state, goods_list: Array, shop_levels: Array) -> Dictionary:
    var info := restock_needs(state, goods_list, shop_levels)
    var needs: Array = info.get("needs", [])
    var gap_count := 0
    for need in needs:
        gap_count += int(need.get("gap", 0))
    var full_cost := int(info.get("fullCost", 0))
    return {
        "cost": min(int(state.money), full_cost),
        "fullCost": full_cost,
        "gapCount": gap_count,
        "affordable": int(state.money) >= full_cost,
    }


static func allocate_plan(needs: Array, money: int) -> Dictionary:
    var plan: Dictionary = {}
    var full_cost := 0
    for need in needs:
        full_cost += int(need.get("gap", 0)) * int(need.get("cost", 0))
    if needs.is_empty():
        return {"plan": plan, "spent": 0, "fullCost": 0}

    if money >= full_cost:
        for need in needs:
            plan[String(need.get("id", ""))] = int(need.get("gap", 0))
        return {"plan": plan, "spent": full_cost, "fullCost": full_cost}

    var ratio := 0.0
    if full_cost > 0:
        ratio = float(money) / float(full_cost)
    var leftover: int = money

    for need in needs:
        var gap := int(need.get("gap", 0))
        var buy: int = min(gap, int(floor(float(gap) * ratio)))
        if buy > 0:
            plan[String(need.get("id", ""))] = buy
            leftover -= buy * int(need.get("cost", 0))

    var ordered: Array = needs.duplicate()
    ordered.sort_custom(func(a, b): return int(a.get("cost", 0)) < int(b.get("cost", 0)))
    var progressed := true
    while progressed and leftover > 0:
        progressed = false
        for need in ordered:
            var goods_id := String(need.get("id", ""))
            var count: int = int(plan.get(goods_id, 0))
            var gap := int(need.get("gap", 0))
            var cost := int(need.get("cost", 0))
            if count < gap and cost <= leftover:
                plan[goods_id] = count + 1
                leftover -= cost
                progressed = true

    return {"plan": plan, "spent": money - leftover, "fullCost": full_cost}


## 全补满：按当前等级库存上限补齐
static func plan_restock(state, goods_list: Array, shop_levels: Array) -> Dictionary:
    var info := restock_needs(state, goods_list, shop_levels)
    return allocate_plan(info.get("needs", []), int(state.money))


## 按昨日销量补货：每类目标 = 昨日该类成交 + 2，摊到该类已解锁货品，每种至少 1
static func plan_auto_restock(state, goods_list: Array, shop_levels: Array) -> Dictionary:
    var cap := cap_for(state, shop_levels)
    var last_sales: Dictionary = state.last_sales if state.last_sales is Dictionary else {}
    var groups: Dictionary = {}

    for goods in goods_list:
        if not (goods is Dictionary):
            continue
        if not is_available(state, goods):
            continue
        var category := String(goods.get("category", "other"))
        if not groups.has(category):
            groups[category] = []
        (groups[category] as Array).append(goods)

    var needs: Array = []
    for category in groups.keys():
        var items: Array = groups[category]
        if items.is_empty():
            continue
        var sold: int = max(0, int(last_sales.get(category, 0)))
        var target_total: int = min(items.size() * cap, max(items.size(), sold + 2))
        var base: int = int(floor(float(target_total) / float(items.size())))
        var extra: int = target_total % items.size()
        var ordered: Array = items.duplicate()
        ordered.sort_custom(func(a, b):
            var diff := int(a.get("cost", 0)) - int(b.get("cost", 0))
            if diff != 0:
                return diff < 0
            return String(a.get("id", "")) < String(b.get("id", ""))
        )
        for index in ordered.size():
            var goods: Dictionary = ordered[index]
            var target: int = min(cap, base + (1 if index < extra else 0))
            var goods_id := String(goods.get("id", ""))
            var have: int = min(int(state.stock_of(goods_id)), cap)
            var gap := target - have
            if gap > 0:
                needs.append({"id": goods_id, "gap": gap, "cost": max(0, int(goods.get("cost", 0)))})

    return allocate_plan(needs, int(state.money))


static func restock(state, goods_list: Array, shop_levels: Array) -> int:
    var cap := cap_for(state, shop_levels)
    for goods in goods_list:
        if not (goods is Dictionary):
            continue
        var goods_id := String(goods.get("id", ""))
        if int(state.stock_of(goods_id)) > cap:
            state.inventory[goods_id] = cap

    var info := plan_auto_restock(state, goods_list, shop_levels)
    var plan: Dictionary = info.get("plan", {})
    var spent := 0
    for goods_id in plan.keys():
        var count := int(plan[goods_id])
        var goods: Dictionary = Data.get_goods(String(goods_id))
        if goods.is_empty():
            continue
        var cost: int = count * max(0, int(goods.get("cost", 0)))
        if cost > int(state.money):
            continue
        state.money -= cost
        spent += cost
        state.inventory[String(goods_id)] = int(state.stock_of(String(goods_id))) + count

    state.totals["restock"] = int(state.totals.get("restock", 0)) + spent
    return spent


## 玩家手动进货：plan = { goodsId: 数量 }
static func restock_manual(state, plan: Dictionary, goods_list: Array, shop_levels: Array) -> int:
    var cap := cap_for(state, shop_levels)
    var spent := 0
    for goods_id in plan.keys():
        var goods: Dictionary = Data.get_goods(String(goods_id))
        if goods.is_empty() or not is_available(state, goods):
            continue
        var unit_cost: int = max(0, int(goods.get("cost", 0)))
        var room: int = max(0, cap - int(state.stock_of(String(goods_id))))
        var affordable: int = room
        if unit_cost > 0:
            affordable = int(floor(float(state.money) / float(unit_cost)))
        var count: int = min(room, max(0, int(plan[goods_id])))
        count = min(count, affordable)
        if count <= 0:
            continue
        var cost := count * unit_cost
        state.money -= cost
        spent += cost
        state.inventory[String(goods_id)] = int(state.stock_of(String(goods_id))) + count

    state.totals["restock"] = int(state.totals.get("restock", 0)) + spent
    return spent


static func shortage_ids(state, goods_list: Array, shop_levels: Array) -> Array:
    var result: Array = []
    for goods in goods_list:
        if not (goods is Dictionary):
            continue
        if not is_available(state, goods):
            continue
        var goods_id := String(goods.get("id", ""))
        if int(state.stock_of(goods_id)) <= 0:
            result.append(goods_id)
    return result


# ────────────────────────── 委托备货（M12-2-2）──────────────────────────

## 汇总进行中委托的货品需求（多单合并）。
static func commission_needs(state) -> Dictionary:
    var needs: Dictionary = {}
    var active = state.commissions.get("active", [])
    if not (active is Array):
        return needs
    for item in active:
        if not (item is Dictionary):
            continue
        var need = (item as Dictionary).get("need", {})
        if not (need is Dictionary):
            continue
        for goods_id in (need as Dictionary).keys():
            var key := String(goods_id)
            needs[key] = int(needs.get(key, 0)) + max(0, int((need as Dictionary)[goods_id]))
    return needs


## 按委托缺口生成补货计划：只补委托缺的货，不动常规补货口径。
## 返回 plan{id: 数量} / spent 总花费 / shortIds 补不齐的货品。
static func commission_restock_plan(state, goods_list: Array, shop_levels: Array) -> Dictionary:
    var needs := commission_needs(state)
    var plan: Dictionary = {}
    var short_ids: Array = []
    var spent := 0
    if needs.is_empty():
        return {"plan": plan, "spent": 0, "shortIds": short_ids, "fullCost": 0}

    var cap := cap_for(state, shop_levels)
    var room_total := 0
    var gaps: Array = []
    for goods_id in needs.keys():
        var key := String(goods_id)
        var item: Dictionary = {}
        for goods in goods_list:
            if goods is Dictionary and String((goods as Dictionary).get("id", "")) == key:
                item = goods
                break
        if item.is_empty() or not is_available(state, item):
            short_ids.append(key)
            continue
        var want := int(needs[key])
        var have := int(state.stock_of(key))
        # 库存上限是硬约束：买不进上限之外的货。
        var gap: int = min(want - have, max(0, cap - have))
        var cost: int = max(0, int(item.get("cost", 0)))
        if gap <= 0:
            if have < want:
                short_ids.append(key)
            continue
        gaps.append({"id": key, "gap": gap, "cost": cost})
        room_total += gap

    var full_cost := 0
    for gap in gaps:
        full_cost += int(gap.get("gap", 0)) * int(gap.get("cost", 0))

    var money: int = max(0, int(state.money))
    if gaps.is_empty():
        return {"plan": plan, "spent": 0, "shortIds": short_ids, "fullCost": 0}

    if money >= full_cost:
        for gap in gaps:
            plan[String(gap.get("id", ""))] = int(gap.get("gap", 0))
        spent = full_cost
    else:
        # 钱不够：按比例少补，优先保证便宜的货，剩余额度逐件补齐。
        var ratio := float(money) / float(max(1, full_cost))
        var leftover := money
        for gap in gaps:
            var gap_count := int(gap.get("gap", 0))
            var cost := int(gap.get("cost", 0))
            var buy: int = min(gap_count, int(floor(float(gap_count) * ratio)))
            if buy > 0:
                plan[String(gap.get("id", ""))] = buy
                leftover -= buy * cost
                spent += buy * cost
        var ordered: Array = gaps.duplicate()
        ordered.sort_custom(func(a, b): return int(a.get("cost", 0)) < int(b.get("cost", 0)))
        var progressed := true
        while progressed and leftover > 0:
            progressed = false
            for gap in ordered:
                var key := String(gap.get("id", ""))
                var bought := int(plan.get(key, 0))
                if bought >= int(gap.get("gap", 0)):
                    continue
                var cost := int(gap.get("cost", 0))
                if cost <= 0 or leftover >= cost:
                    plan[key] = bought + 1
                    leftover -= cost
                    spent += cost
                    progressed = true

    for gap in gaps:
        var key := String(gap.get("id", ""))
        if int(plan.get(key, 0)) < int(gap.get("gap", 0)):
            short_ids.append(key)
    return {"plan": plan, "spent": spent, "shortIds": short_ids, "fullCost": full_cost}


## 接单可行性：现有库存 + 可买入量（受现金与库存上限约束）能否凑齐这一单。
static func can_fulfill_commission(state, commission, goods_list: Array) -> bool:
    if not (commission is Dictionary):
        return false
    var need = (commission as Dictionary).get("need", {})
    if not (need is Dictionary) or (need as Dictionary).is_empty():
        return false
    var cap := cap_for(state, Data.shop_levels)
    var budget: int = max(0, int(state.money))
    for goods_id in (need as Dictionary).keys():
        var key := String(goods_id)
        var want: int = max(0, int((need as Dictionary)[key]))
        var have := int(state.stock_of(key))
        if have >= want:
            continue
        var item: Dictionary = {}
        for goods in goods_list:
            if goods is Dictionary and String((goods as Dictionary).get("id", "")) == key:
                item = goods
                break
        if item.is_empty() or not is_available(state, item):
            return false
        var cost: int = max(0, int(item.get("cost", 0)))
        # 买不满上限之外的量，也不算可完成。
        var buyable: int = min(want - have, max(0, cap - have))
        if buyable < want - have:
            return false
        if buyable * cost > budget:
            return false
        budget -= buyable * cost
    return true


# ────────────────────────── 店铺升级 ──────────────────────────

static func upgrade_shop(state, goods_list: Array, shop_levels: Array) -> Dictionary:
    var next := next_level_info(state, shop_levels)
    if next.is_empty():
        return {"ok": false, "reason": "已经是最高等级"}
    if int(state.cultivation) < int(next.get("cultivation", 0)):
        return {"ok": false, "reason": "修为不足，需 %d" % int(next.get("cultivation", 0))}
    if int(state.money) < int(next.get("cost", 0)):
        return {"ok": false, "reason": "灵石不足，需 %d" % int(next.get("cost", 0))}

    state.money -= int(next.get("cost", 0))
    state.shop_level = int(next.get("level", state.shop_level))
    var spent := 0
    if bool(state.auto_restock):
        spent = restock(state, goods_list, shop_levels)
    return {"ok": true, "level": next, "spent": spent}