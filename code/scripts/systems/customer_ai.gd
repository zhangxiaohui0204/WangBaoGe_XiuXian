class_name CustomerAI
extends RefCounted
## 顾客生成：从身份模板池按等级权重抽取，预算按店铺等级与地区缩放。
## 同一天同一存档客流可复现。


## 按等级权重取值；给了 faction_id 时再乘该道途的偏好系数（M13-4-1）。
## faction_weights 缺失 = 所有道途 1.0（向后兼容）。
static func weight_at(customer: Dictionary, shop_level: int, faction_id: String = "") -> float:
    var table = customer.get("weight_by_level", [])
    var base := 0.0
    if table is Array and not (table as Array).is_empty():
        var index := shop_level - 1
        if index >= 0 and index < (table as Array).size():
            base = max(0.0, float((table as Array)[index]))
    elif int(customer.get("min_shop_level", 1)) <= shop_level:
        base = 1.0
    if base <= 0.0:
        return 0.0
    return base * _faction_multiplier(customer, faction_id)


## 道途偏好系数：缺字段或未选道途时恒为 1.0。
static func _faction_multiplier(customer: Dictionary, faction_id: String) -> float:
    if faction_id.is_empty():
        return 1.0
    var weights = customer.get("faction_weights", null)
    if not (weights is Dictionary):
        return 1.0
    if not (weights as Dictionary).has(faction_id):
        return 1.0
    return clamp(float((weights as Dictionary)[faction_id]), 0.4, 2.0)


## 本店客群构成（按大境界占比），用于顶栏提示；faction_id 让提示与实际客群一致（M13-4-1）。
static func crowd_mix(customers: Array, shop_level: int, faction_id: String = "") -> Dictionary:
    var mix := {"qi": 0, "foundation": 0, "golden": 0, "nascent": 0}
    var total := 0.0
    for customer in customers:
        if not (customer is Dictionary):
            continue
        var weight := weight_at(customer, shop_level, faction_id)
        if weight <= 0.0:
            continue
        var tier := String((customer as Dictionary).get("realm_tier", "qi"))
        mix[tier] = float(mix.get(tier, 0.0)) + weight
        total += weight
    if total <= 0.0:
        return mix
    for key in mix.keys():
        mix[key] = int(round(float(mix[key]) / total * 100.0))
    return mix


static func build_queue(day: int, seed_value: int, shop_level: int, shop_levels: Array,
        wait_bonus: int = 0, region_mods: Dictionary = {}, budget_bonus: float = 0.0,
        customer_bonus: int = 0, faction_id: String = "") -> Array:
    var queue: Array = []
    var templates: Array = Data.customers
    if templates.is_empty():
        push_error("顾客模板为空，检查 code/data/customers.json")
        return queue

    var pool: Array = []
    var total_weight := 0.0
    # 道途偏好只影响权重分布；两处 weight_at 必须传同一 faction_id，否则轮盘赌会偏移（M13-4-1）。
    for template in templates:
        if not (template is Dictionary):
            continue
        var weight := weight_at(template, shop_level, faction_id)
        if weight > 0.0:
            pool.append(template)
            total_weight += weight
    if pool.is_empty():
        return queue

    var rng := Rules.rng_for("queue|%d|%d" % [day, seed_value])
    var info := Economy.level_info_for_level(shop_level, shop_levels)
    var base_count: int = max(1, int(info.get("customers_per_day", 3)) + (1 if rng.randf() < 0.35 else 0))
    var customer_modifier: float = max(0.1, float(region_mods.get("customerModifier", 1.0)))
    var count: int = max(1, int(floor(float(base_count) * customer_modifier)) + clampi(customer_bonus, 0, 2))
    var budget_scale: float = float(info.get("budget_scale", 1.0)) * max(0.1, float(region_mods.get("budgetModifier", 1.0))) * (1.0 + clamp(budget_bonus, 0.0, 0.15))

    for i in count:
        var roll := rng.randf() * total_weight
        var template: Dictionary = pool[pool.size() - 1]
        for candidate in pool:
            roll -= weight_at(candidate, shop_level, faction_id)
            if roll <= 0.0:
                template = candidate
                break

        var customer: Dictionary = (template as Dictionary).duplicate(true)
        var budget_range = customer.get("budget", [50, 200])
        var low := 50.0
        var high := 50.0
        if budget_range is Array and (budget_range as Array).size() >= 2:
            low = float((budget_range as Array)[0])
            high = float((budget_range as Array)[1])
        customer["budget"] = int(round((low + rng.randf() * (high - low)) * budget_scale))

        customer["patience_left"] = int(max(1, int(customer.get("patience", 3))))
        var wait_base: int = int(max(4, int(customer.get("wait_tolerance", customer.get("patience", 3)))))
        customer["wait_left"] = wait_base + max(0, wait_bonus)
        customer["annoyed"] = 0

        var want_range = customer.get("want_count", [1, 1])
        var want_low := 1
        var want_high := 1
        if want_range is Array and (want_range as Array).size() >= 2:
            want_low = int(max(1, int((want_range as Array)[0])))
            want_high = int(max(want_low, int((want_range as Array)[1])))
        customer["want_count"] = want_low + int(floor(rng.randf() * float(want_high - want_low + 1)))

        customer["uid"] = "%d-%d" % [day, i]
        queue.append(customer)
    return queue