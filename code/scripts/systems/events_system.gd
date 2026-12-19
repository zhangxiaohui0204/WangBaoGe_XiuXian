class_name EventsSystem
extends RefCounted
## 日常骚扰事件：触发概率、修为威慑、防御值、处理选项与损失。

const EmployeesSystem = preload("res://scripts/systems/employees.gd")


static func chance_factor(state) -> float:
    var raw := 1.0 - float(state.realm_index) * float(Rules.RULES["eventRealmReduction"])
    return clamp(raw, 1.0 - float(Rules.RULES["eventMaxReduction"]), 1.0)


static func daily_chance(state) -> float:
    var level := int(state.shop_level)
    var base := float(Rules.RULES["eventBaseChance"]) + float(level) * float(Rules.RULES["eventChancePerLevel"])
    var risk: float = max(0.1, float(state.region.get("risk", 1.0)))
    var chance: float = clamp(base * chance_factor(state) * risk, 0.0, 0.9)
    # 气运悟性降低事件概率（M14-2）。
    var reduction: float = InsightSystem.bonus(state, Data.insights, "event_reduction")
    return clamp(chance * (1.0 - reduction), 0.0, 0.9)


static func defense_score(state, sects: Array) -> int:
    var sect_def := Sect.info(state, sects)
    var protect := 0
    if not Sect.support_locked(state):
        protect = int(round(float(sect_def.get("protect", 0.0)) * 100.0))
    return int(state.realm_index) * 2 + int(floor(float(state.reputation) / 10.0)) + int(state.guard_count()) * int(Rules.RULES["eventGuardDefense"]) + EmployeesSystem.guard_trait_defense(state) + EmployeesSystem.guard_level_defense(state) + protect


static func pay_cost(state, event: Dictionary) -> int:
    var level := int(state.shop_level)
    var base := int(event.get("pay_cost_base", 100)) + int(event.get("pay_cost_per_level", 0)) * level
    if String(event.get("type", "")) == "poach" and String(event.get("targetEmployeeId", "")) != "":
        for employee in state.employees:
            if employee is Dictionary and String(employee.get("id", "")) == String(event.get("targetEmployeeId", "")):
                return max(base, int(floor(float(employee.get("wage", 0)) * 5.0)))
    return base


static func _difficulty(state, event: Dictionary) -> int:
    return int(Rules.RULES["eventDifficultyBase"]) + int(event.get("severity", 1)) * 3 + int(state.shop_level) * 2


## 每天开门掷 0~2 个事件；已有未处理事件则沿用
static func roll_daily(state, templates: Array, shop_levels: Array, sects: Array) -> Array:
    var box: Dictionary = state.events
    if not (box.get("pending", []) as Array).is_empty():
        return box.get("pending", [])

    var level := int(state.shop_level)
    var chance := daily_chance(state)
    var rng := Rules.rng_for("events|%d|%d" % [int(state.day), int(state.seed_value)])
    if rng.randf() >= chance:
        return []

    var count := 2 if rng.randf() < float(Rules.RULES["eventSecondChance"]) else 1
    var faction_id := Economy.faction_id_of(state)
    var pool: Array = []
    for item in templates:
        if not (item is Dictionary):
            continue
        if int(item.get("min_shop_level", 1)) > level:
            continue
        if String(item.get("target", "none")) == "employee" and state.employees.is_empty():
            continue
        # 势力专属事件只在对应道途出现；缺字段 = 通用（M13-4-4）。
        if not Economy.faction_allows(item, faction_id):
            continue
        pool.append(item)
    if pool.is_empty():
        # 兜底：若势力过滤后无候选，退回全量通用池，避免当天无事件可抽。
        for item in templates:
            if item is Dictionary and int((item as Dictionary).get("min_shop_level", 1)) <= level:
                pool.append(item)
    if pool.is_empty():
        return []

    var total_weight := 0.0
    for item in pool:
        total_weight += max(0.0, float(item.get("weight", 1)))
    var pending: Array = []
    for i in count:
        var roll := rng.randf() * total_weight
        var template: Dictionary = pool[pool.size() - 1]
        for item in pool:
            roll -= max(0.0, float(item.get("weight", 1)))
            if roll <= 0.0:
                template = item
                break
        var event := {
            "uid": "evt-%d-%d" % [int(state.day), i],
            "eventId": String(template.get("id", "")),
            "type": String(template.get("type", "")),
            "title": String(template.get("title", "")),
            "desc": String(template.get("desc", "")),
            "severity": int(template.get("severity", 1)),
            "pay_cost_base": int(template.get("pay_cost_base", 100)),
            "pay_cost_per_level": int(template.get("pay_cost_per_level", 0)),
            "money_loss_base": int(template.get("money_loss_base", 0)),
            "money_loss_per_level": int(template.get("money_loss_per_level", 0)),
            "rep_loss_base": int(template.get("rep_loss_base", 0)),
            "rep_loss_per_level": int(template.get("rep_loss_per_level", 0)),
            "targetEmployeeId": "",
        }
        if String(template.get("target", "none")) == "employee" and not state.employees.is_empty():
            var target: Dictionary = state.employees[int(floor(rng.randf() * float(state.employees.size())))]
            event["targetEmployeeId"] = String(target.get("id", ""))
        pending.append(event)

    box["pending"] = pending
    EventBus.events_changed.emit(pending)
    return pending


static func _apply_loss(state, event: Dictionary, sects: Array, shop_levels: Array) -> Dictionary:
    var level := int(state.shop_level)
    var factor := chance_factor(state)
    var detail := {}
    var event_type := String(event.get("type", ""))
    if event_type == "rumor":
        var loss: int = max(1, int(round(
            float(int(event.get("rep_loss_base", 0)) + int(event.get("rep_loss_per_level", 0)) * level) * factor
        )))
        state.reputation = clampi(int(state.reputation) - loss, -100, 100)
        detail["repLoss"] = loss
    elif event_type == "pricewar" or event_type == "extort":
        var loss: int = max(1, int(round(
            float(int(event.get("money_loss_base", 0)) + int(event.get("money_loss_per_level", 0)) * level) * factor
        )))
        var paid: int = min(int(state.money), loss)
        state.money -= paid
        detail["moneyLoss"] = paid
        if event_type == "extort":
            state.reputation = clampi(int(state.reputation) - 2, -100, 100)
            detail["repLoss"] = 2
    elif event_type == "poach" and String(event.get("targetEmployeeId", "")) != "":
        var employee_id := String(event.get("targetEmployeeId", ""))
        var remaining: Array = []
        for employee in state.employees:
            if not (employee is Dictionary):
                continue
            if String(employee.get("id", "")) == employee_id:
                detail["employeeLeft"] = String(employee.get("name", "雇员"))
                Employees.detach_employee(state, employee_id)
                continue
            remaining.append(employee)
        state.employees = remaining
    return detail


## 处理事件：pay / stand / guard / sect
static func resolve(state, event_uid: String, choice: String, sects: Array, shop_levels: Array) -> Dictionary:
    var box: Dictionary = state.events
    var pending: Array = box.get("pending", [])
    var event: Dictionary = {}
    for item in pending:
        if item is Dictionary and String(item.get("uid", "")) == event_uid:
            event = item
            break
    if event.is_empty():
        return {"ok": false, "reason": "这件事已经处理过了"}

    var outcome := ""
    var detail := {}
    if choice == "pay":
        var cost := pay_cost(state, event)
        if int(state.money) < cost:
            return {"ok": false, "reason": "灵石不足，需 %d" % cost}
        state.money -= cost
        outcome = "paid"
        detail = {"moneyPaid": cost}
    elif choice == "sect":
        if Sect.support_locked(state):
            return {"ok": false, "reason": "欠税未清，宗门不出面"}
        var sect: Dictionary = state.sect
        if int(sect.get("favor", 0)) < int(Rules.RULES["eventSectFavorCost"]):
            return {"ok": false, "reason": "好感不足，需 %d" % int(Rules.RULES["eventSectFavorCost"])}
        sect["favor"] = int(sect.get("favor", 0)) - int(Rules.RULES["eventSectFavorCost"])
        outcome = "sect"
        detail = {"favorCost": int(Rules.RULES["eventSectFavorCost"])}
    elif choice == "stand" or choice == "guard":
        if choice == "guard" and int(state.guard_count()) <= 0:
            return {"ok": false, "reason": "没有护卫"}
        var score := defense_score(state, sects)
        if choice == "guard":
            score += int(Rules.RULES["eventGuardBonus"])
        var difficulty := _difficulty(state, event)
        var rng := Rules.rng_for("event_resolve|%s|%s|%d" % [
            event_uid, choice, int(state.seed_value),
        ])
        if float(score) + rng.randf() * 10.0 >= float(difficulty):
            state.reputation = clampi(int(state.reputation) + 2, -100, 100)
            outcome = "guarded" if choice == "guard" else "stood"
            detail = {"score": score, "difficulty": difficulty}
            for item in state.employees:
                if item is Dictionary and String((item as Dictionary).get("role", "")) == "guard":
                    EmployeesSystem.add_exp(item, 2)
                    break
        else:
            detail = _apply_loss(state, event, sects, shop_levels)
            detail["score"] = score
            detail["difficulty"] = difficulty
            outcome = "failed"
    else:
        return {"ok": false, "reason": "未知处理方式"}

    var rest: Array = []
    for item in pending:
        if item is Dictionary and String(item.get("uid", "")) == event_uid:
            continue
        rest.append(item)
    box["pending"] = rest
    var history: Array = box.get("history", [])
    history.append({
        "day": int(state.day),
        "eventId": String(event.get("eventId", "")),
        "title": String(event.get("title", "")),
        "choice": choice,
        "outcome": outcome,
        "detail": detail,
    })
    if history.size() > 50:
        history = history.slice(history.size() - 50, history.size())
    box["history"] = history
    state.today["eventsHandled"] = int(state.today.get("eventsHandled", 0)) + 1
    EventBus.events_changed.emit(rest)
    return {"ok": true, "outcome": outcome, "detail": detail, "event": event}