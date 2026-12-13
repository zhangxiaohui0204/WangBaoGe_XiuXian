class_name Employees
extends RefCounted
## 雇员：招聘 / 解雇 / 时辰 / 等待流失 / 伙计代接 / 工资。


static func hire(state, template: Dictionary, shop_levels: Array, traits_data: Array = []) -> Dictionary:
    if template.is_empty() or String(template.get("id", "")) == "":
        return {"ok": false, "reason": "没有这名雇员"}
    var employees: Array = state.employees
    for item in employees:
        if item is Dictionary and String(item.get("id", "")) == String(template.get("id", "")):
            return {"ok": false, "reason": "已经雇过这名雇员"}
    if employees.size() >= int(state.employee_slots()):
        return {"ok": false, "reason": "雇员槽已满（%d）" % int(state.employee_slots())}

    var unlock := int(template.get("unlock_shop_level", 1))
    if int(state.shop_level) < unlock:
        return {"ok": false, "reason": "需铺子 Lv.%d 才能雇" % unlock}
    var realm_index := clampi(int(template.get("realm_index", 0)), 0, 16)
    var realm_cap := int(state.employee_realm_cap())
    if realm_index > realm_cap:
        return {"ok": false, "reason": "铺子等级不足，最多可招%s" % Rules.realm_name_at(realm_cap)}
    var cost: int = max(0, int(template.get("hire_cost", 0)))
    if int(state.money) < cost:
        return {"ok": false, "reason": "灵石不足，需 %d" % cost}

    state.money -= cost
    var role := String(template.get("role", "clerk"))
    if not ["clerk", "guard", "alchemist", "forge"].has(role):
        role = "clerk"
    var employee := {
        "id": String(template.get("id", "")),
        "name": String(template.get("name", "伙计")),
        "role": role,
        "realm_index": realm_index,
        "craft": clampi(int(template.get("craft", 0)), 0, 5),
        "sales": clampi(int(template.get("sales", 0)), 0, 5),
        "wage": max(0, int(template.get("wage", 0))),
        "auto_serve_limit": max(0, int(template.get("auto_serve_limit", 1))),
        "traits": resolve_traits(template.get("traits", []), traits_data),
        "servedToday": 0,
        "unpaidDays": 0,
    }
    state.employees = employees + [employee]
    if role == "clerk":
        state.time_left = min(int(state.time_slots_for()), int(state.time_left) + 1)
    EventBus.employee_changed.emit(state.employees)
    return {"ok": true, "employee": employee, "cost": cost}


static func fire(state, employee_id: String) -> Dictionary:
    var employees: Array = state.employees
    var target: Dictionary = {}
    for item in employees:
        if item is Dictionary and String(item.get("id", "")) == employee_id:
            target = item
            break
    if target.is_empty():
        return {"ok": false, "reason": "没有这名雇员"}

    var severance: int = max(0, int(target.get("wage", 0)))
    if int(state.money) < severance:
        return {"ok": false, "reason": "解雇补偿不足，需 %d" % severance}

    state.money -= severance
    var remaining: Array = []
    for item in employees:
        if item is Dictionary and String(item.get("id", "")) == employee_id:
            continue
        remaining.append(item)
    state.employees = remaining
    detach_employee(state, employee_id)
    EventBus.employee_changed.emit(state.employees)
    return {"ok": true, "name": String(target.get("name", "雇员")), "severance": severance}


static func detach_employee(state, employee_id: String) -> void:
    if not (state.production is Dictionary):
        return
    for building_id in state.production.keys():
        var building = state.production[building_id]
        if building is Dictionary and String(building.get("employeeId", "")) == employee_id:
            building["employeeId"] = ""


static func resolve_traits(ids, traits_data: Array) -> Array:
    var result: Array = []
    if not (ids is Array):
        return result
    for id in ids:
        var wanted := String(id)
        for trait_def in traits_data:
            if not (trait_def is Dictionary):
                continue
            if String((trait_def as Dictionary).get("id", "")) != wanted:
                continue
            result.append({
                "id": wanted,
                "name": String((trait_def as Dictionary).get("name", wanted)),
                "desc": String((trait_def as Dictionary).get("desc", "")),
                "effect": String((trait_def as Dictionary).get("effect", "")),
                "value": float((trait_def as Dictionary).get("value", 0.0)),
            })
            break
    return result


static func sanitize_traits(raw) -> Array:
    var result: Array = []
    if not (raw is Array):
        return result
    for item in raw:
        if not (item is Dictionary):
            continue
        result.append({
            "id": String((item as Dictionary).get("id", "")),
            "name": String((item as Dictionary).get("name", (item as Dictionary).get("id", ""))),
            "desc": String((item as Dictionary).get("desc", "")),
            "effect": String((item as Dictionary).get("effect", "")),
            "value": float((item as Dictionary).get("value", 0.0)),
        })
    return result


static func trait_value(employee, effect: String) -> float:
    var total := 0.0
    if not (employee is Dictionary):
        return total
    var traits = (employee as Dictionary).get("traits", [])
    if not (traits is Array):
        return total
    for trait_def in traits:
        if trait_def is Dictionary and String((trait_def as Dictionary).get("effect", "")) == effect:
            total += float((trait_def as Dictionary).get("value", 0.0))
    return total


static func guard_trait_defense(state) -> int:
    var total := 0
    for item in state.employees:
        if item is Dictionary and String((item as Dictionary).get("role", "")) == "guard":
            total += int(trait_value(item, "guard_defense"))
    return total


static func clerk_sales(employee) -> int:
    if not (employee is Dictionary):
        return 0
    return max(0, int((employee as Dictionary).get("sales", 0))) + int(trait_value(employee, "sales"))


static func sales_total(state) -> int:
    var total := 0
    for item in state.employees:
        if item is Dictionary and String((item as Dictionary).get("role", "")) == "clerk":
            total += clerk_sales(item)
    return total


static func max_sales(state) -> int:
    var best := 0
    for item in state.employees:
        if item is Dictionary and String((item as Dictionary).get("role", "")) == "clerk":
            best = max(best, clerk_sales(item))
    return best


static func sales_budget_bonus(state) -> float:
    return min(0.15, float(sales_total(state)) * 0.01)


static func queue_wait_bonus(state) -> int:
    return int(state.clerk_count()) + int(floor(float(sales_total(state)) / 5.0))


static func auto_budget_cap(state) -> int:
    return int(Rules.RULES["autoServeBudgetCap"]) + sales_total(state) * 30


static func can_auto_serve(state, customer: Dictionary) -> bool:
    var budget := int(customer.get("budget", 0))
    return String(customer.get("realm_tier", "qi")) == "qi" and budget > 0 and budget <= auto_budget_cap(state)


static func _auto_serve_customer(state, customer: Dictionary, goods_list: Array) -> Dictionary:
    var clerk: Dictionary = {}
    for item in state.employees:
        if not (item is Dictionary):
            continue
        if String(item.get("role", "")) != "clerk":
            continue
        if int(item.get("servedToday", 0)) < int(item.get("auto_serve_limit", 1)):
            clerk = item
            break
    if clerk.is_empty() or not can_auto_serve(state, customer):
        return {}

    var budget := int(customer.get("budget", 0))
    var price_factor: float = min(
        1.0,
        float(Rules.RULES["autoServePriceFactor"])
            + float(max(0, int(clerk.get("sales", 0)))) * 0.01
            + trait_value(clerk, "auto_serve_price")
    )
    var candidates: Array = []
    for goods in goods_list:
        if not (goods is Dictionary):
            continue
        var goods_id := String(goods.get("id", ""))
        if not Economy.is_available(state, goods):
            continue
        if not Trade.wants(customer, goods_id):
            continue
        if int(state.stock_of(goods_id)) <= 0:
            continue
        if int(state.suspect.get(goods_id, 0)) > 0:
            continue
        var price: int = max(1, int(round(
            float(Economy.market_price(goods_id, int(state.day), int(state.seed_value)))
            * price_factor
        )))
        if price > budget:
            continue
        candidates.append({"id": goods_id, "price": price, "base": int(goods.get("base_price", 0))})

    if candidates.is_empty():
        return {}
    candidates.sort_custom(func(a, b): return int(a.get("base", 0)) > int(b.get("base", 0)))
    var pick: Dictionary = candidates[0]
    state.record_deal(String(pick.get("id", "")), int(pick.get("price", 0)))
    clerk["servedToday"] = int(clerk.get("servedToday", 0)) + 1
    state.today["autoServed"] = int(state.today.get("autoServed", 0)) + 1
    state.totals["autoServed"] = int(state.totals.get("autoServed", 0)) + 1
    return {"goods": pick.get("id", ""), "price": int(pick.get("price", 0))}


static func tick_queue(state, queue: Array, goods_list: Array) -> Dictionary:
    var remaining: Array = []
    var served := 0
    var left := 0
    for customer in queue:
        if not (customer is Dictionary):
            continue
        customer["wait_left"] = max(0, int(customer.get("wait_left", 0)) - 1)
        if int(customer.get("wait_left", 0)) > 0:
            remaining.append(customer)
            continue
        var result := _auto_serve_customer(state, customer, goods_list)
        if not result.is_empty():
            served += 1
        else:
            left += 1
            state.today["left"] = int(state.today.get("left", 0)) + 1
            state.totals["left"] = int(state.totals.get("left", 0)) + 1
    return {"queue": remaining, "served": served, "left": left}


static func close_queue(state, queue: Array, goods_list: Array) -> Dictionary:
    var served := 0
    var left := 0
    for customer in queue:
        if not (customer is Dictionary):
            continue
        var result := _auto_serve_customer(state, customer, goods_list)
        if not result.is_empty():
            served += 1
        else:
            left += 1
            state.today["left"] = int(state.today.get("left", 0)) + 1
            state.totals["left"] = int(state.totals.get("left", 0)) + 1
    return {"served": served, "left": left}


static func advance_time(state, queue: Array, goods_list: Array) -> Dictionary:
    if int(state.time_left) <= 0:
        return {"ok": false, "queue": queue, "served": 0, "left": 0}
    state.time_left = max(0, int(state.time_left) - 1)
    var result := tick_queue(state, queue, goods_list)
    state.queue = result.get("queue", [])
    EventBus.time_changed.emit(int(state.time_left), int(state.time_slots_for()))
    return {
        "ok": true,
        "queue": result.get("queue", []),
        "served": int(result.get("served", 0)),
        "left": int(result.get("left", 0)),
    }