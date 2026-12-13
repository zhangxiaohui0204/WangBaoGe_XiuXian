class_name Crafting
extends RefCounted
## 炼丹房 / 炼器房：建造升级、岗位分配、配方排队、日结出炉。

const EmployeesSystem = preload("res://scripts/systems/employees.gd")


static func building_def(buildings: Array, building_id: String) -> Dictionary:
    for item in buildings:
        if item is Dictionary and String(item.get("id", "")) == building_id:
            return item
    return {}


static func building_level_info(state, building_id: String, buildings: Array) -> Dictionary:
    var def := building_def(buildings, building_id)
    var level := int(state.production.get(building_id, {}).get("level", 0))
    for item in def.get("levels", []):
        if item is Dictionary and int(item.get("level", 0)) == level:
            return item
    return {}


static func building_slots(state, building_id: String, buildings: Array) -> int:
    return max(0, int(building_level_info(state, building_id, buildings).get("slots", 0)))


static func next_building_level(state, building_id: String, buildings: Array) -> Dictionary:
    var def := building_def(buildings, building_id)
    var current := int(state.production.get(building_id, {}).get("level", 0))
    for item in def.get("levels", []):
        if item is Dictionary and int(item.get("level", 0)) == current + 1:
            return item
    return {}


static func build(state, building_id: String, buildings: Array) -> Dictionary:
    var def := building_def(buildings, building_id)
    if def.is_empty():
        return {"ok": false, "reason": "没有这个建筑"}
    var next := next_building_level(state, building_id, buildings)
    if next.is_empty():
        return {"ok": false, "reason": "已经是最高等级"}
    if int(state.shop_level) < int(next.get("shop_level", 1)):
        return {"ok": false, "reason": "需铺子 Lv.%d" % int(next.get("shop_level", 1))}
    var cost: int = max(0, int(next.get("cost", 0)))
    if int(state.money) < cost:
        return {"ok": false, "reason": "灵石不足，需 %d" % cost}

    state.money -= cost
    state.production[building_id]["level"] = int(next.get("level", 1))
    EventBus.production_changed.emit(building_id)
    return {"ok": true, "level": next, "cost": cost}


static func craft_employee(state, building_id: String) -> Dictionary:
    var employee_id := String(state.production.get(building_id, {}).get("employeeId", ""))
    for employee in state.employees:
        if employee is Dictionary and String(employee.get("id", "")) == employee_id:
            return employee
    return {}


static func assign_employee(state, employee_id: String, building_id: String, buildings: Array) -> Dictionary:
    var employee: Dictionary = {}
    for item in state.employees:
        if item is Dictionary and String(item.get("id", "")) == employee_id:
            employee = item
            break
    if employee.is_empty():
        return {"ok": false, "reason": "没有这名雇员"}
    var def := building_def(buildings, building_id)
    if def.is_empty():
        return {"ok": false, "reason": "没有这个建筑"}
    if int(state.production.get(building_id, {}).get("level", 0)) <= 0:
        return {"ok": false, "reason": "先建造建筑"}
    if String(employee.get("role", "")) != String(def.get("role", "")):
        return {"ok": false, "reason": "岗位不符"}

    Employees.detach_employee(state, employee_id)
    state.production[building_id]["employeeId"] = employee_id
    EventBus.production_changed.emit(building_id)
    return {"ok": true, "employee": employee, "buildingId": building_id}


static func unassign_employee(state, building_id: String) -> Dictionary:
    if not state.production.has(building_id):
        return {"ok": false, "reason": "没有这个建筑"}
    state.production[building_id]["employeeId"] = ""
    EventBus.production_changed.emit(building_id)
    return {"ok": true, "buildingId": building_id}


static func slots_used(state, building_id: String) -> int:
    var queue = state.production.get(building_id, {}).get("queue", [])
    return (queue as Array).size() if queue is Array else 0


static func success_chance(recipe: Dictionary, employee: Dictionary, building_id: String = "") -> float:
    var building := building_id if not building_id.is_empty() else String(recipe.get("building", ""))
    var craft: int = max(0, int(employee.get("craft", employee.get("skill", 0))))
    var chance := float(recipe.get("success", 0.0)) + float(craft) * 0.025
    chance += EmployeesSystem.trait_value(employee, "craft_success")
    if building == "alchemy":
        chance += EmployeesSystem.trait_value(employee, "alchemy_success")
    if building == "forge":
        chance += EmployeesSystem.trait_value(employee, "forge_success")
    var capped: float = min(0.98, chance)
    return clamp(max(capped, float(recipe.get("success", 0.0))), 0.0, 1.0)


static func extra_output_chance(employee: Dictionary) -> float:
    var craft: int = max(0, int(employee.get("craft", employee.get("skill", 0))))
    return clamp(float(craft) * 0.035, 0.0, 0.2)


static func can_start_recipe(state, recipe: Dictionary, goods_list: Array, buildings: Array) -> Dictionary:
    var building_id := String(recipe.get("building", ""))
    if building_id == "":
        return {"ok": false, "reason": "配方无效"}
    var building = state.production.get(building_id, {})
    if int(building.get("level", 0)) < int(recipe.get("level", 1)):
        return {
            "ok": false,
            "reason": "需%s Lv.%d" % [
                String(building_def(buildings, building_id).get("name", "建筑")),
                int(recipe.get("level", 1)),
            ],
        }
    if slots_used(state, building_id) >= building_slots(state, building_id, buildings):
        return {"ok": false, "reason": "生产槽已满"}

    var output := String(recipe.get("output", ""))
    if Data.get_goods(output).is_empty():
        return {"ok": false, "reason": "产出货品不存在"}
    if not Economy.is_available(state, Data.get_goods(output)):
        return {"ok": false, "reason": "产出货品不属于当前道途"}

    var inputs: Dictionary = recipe.get("inputs", {})
    for goods_id in inputs.keys():
        var need: int = max(0, int(inputs[goods_id]))
        if int(state.stock_of(String(goods_id))) < need:
            var goods: Dictionary = Data.get_goods(String(goods_id))
            return {"ok": false, "reason": "材料不足：%s" % String(goods.get("name", goods_id))}
    var wage: int = max(0, int(recipe.get("wage", 0)))
    if int(state.money) < wage:
        return {"ok": false, "reason": "灵石不足，需 %d" % wage}
    return {"ok": true}


static func start_recipe(state, recipe: Dictionary, goods_list: Array, buildings: Array) -> Dictionary:
    var check := can_start_recipe(state, recipe, goods_list, buildings)
    if not bool(check.get("ok", false)):
        return check

    var building_id := String(recipe.get("building", ""))
    var inputs: Dictionary = recipe.get("inputs", {})
    for goods_id in inputs.keys():
        var need: int = max(0, int(inputs[goods_id]))
        state.inventory[String(goods_id)] = max(0, int(state.stock_of(String(goods_id))) - need)
    var wage: int = max(0, int(recipe.get("wage", 0)))
    state.money -= wage

    state.craft_seq += 1
    var job := {
        "uid": "%s-%d" % [building_id, state.craft_seq],
        "recipeId": String(recipe.get("id", "")),
        "daysLeft": max(1, int(recipe.get("days", 1))),
        "employeeId": String(state.production.get(building_id, {}).get("employeeId", "")),
    }
    var queue: Array = state.production.get(building_id, {}).get("queue", [])
    queue.append(job)
    state.production[building_id]["queue"] = queue
    EventBus.production_changed.emit(building_id)
    return {"ok": true, "job": job, "wage": wage, "buildingId": building_id}


static func advance_production(state, goods_list: Array, shop_levels: Array, recipes: Array, buildings: Array) -> Array:
    var results: Array = []
    for building_id in ["alchemy", "forge"]:
        var building: Dictionary = state.production.get(building_id, {})
        if int(building.get("level", 0)) <= 0:
            continue
        var def := building_def(buildings, building_id)
        var remaining: Array = []
        var queue: Array = building.get("queue", [])
        for job in queue:
            if not (job is Dictionary):
                continue
            job["daysLeft"] = max(0, int(job.get("daysLeft", 0)) - 1)
            if int(job.get("daysLeft", 0)) > 0:
                remaining.append(job)
                continue

            var recipe: Dictionary = {}
            for item in recipes:
                if item is Dictionary and String(item.get("id", "")) == String(job.get("recipeId", "")):
                    recipe = item
                    break
            if recipe.is_empty():
                results.append({
                    "ok": false, "building": String(def.get("name", building_id)),
                    "name": "未知配方", "reason": "配方丢失",
                })
                continue

            var employee: Dictionary = {}
            for item in state.employees:
                if item is Dictionary and String(item.get("id", "")) == String(job.get("employeeId", "")):
                    employee = item
                    break
            var chance := success_chance(recipe, employee, building_id)
            var rng := Rules.rng_for("craft|%s|%s|%d|%d" % [
                building_id, String(job.get("uid", "")), int(state.day), int(state.seed_value),
            ])

            if rng.randf() < chance:
                var bonus := 1 if rng.randf() < extra_output_chance(employee) else 0
                var want: int = max(1, int(recipe.get("output_count", 1))) + bonus
                var cap := Economy.cap_for(state, shop_levels)
                var output := String(recipe.get("output", ""))
                var before: int = min(cap, int(state.stock_of(output)))
                var after: int = min(cap, before + want)
                var gained: int = max(0, after - before)
                state.inventory[output] = after
                state.totals["crafted"] = int(state.totals.get("crafted", 0)) + gained
                state.today["crafted"] = int(state.today.get("crafted", 0)) + gained
                if not employee.is_empty():
                    EmployeesSystem.add_exp(employee, 2)
                results.append({
                    "ok": true,
                    "building": String(def.get("name", building_id)),
                    "name": String(recipe.get("name", recipe.get("id", ""))),
                    "output": String(Data.get_goods(output).get("name", output)),
                    "count": gained,
                    "overflow": max(0, want - gained),
                })
            else:
                results.append({
                    "ok": false,
                    "building": String(def.get("name", building_id)),
                    "name": String(recipe.get("name", recipe.get("id", ""))),
                    "reason": "炸炉/炼废，材料没了",
                })
        state.production[building_id]["queue"] = remaining
    return results