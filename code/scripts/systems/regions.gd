class_name Regions
extends RefCounted
## 三地区：解锁、迁店、日租 / 税 / 风险 / 客流 / 预算修正。


static func info(state, regions: Array) -> Dictionary:
    var current := String(state.region.get("current", "region_luoxia"))
    for item in regions:
        if item is Dictionary and String(item.get("id", "")) == current:
            return item
    if not regions.is_empty() and regions[0] is Dictionary:
        return regions[0]
    return {
        "id": "region_luoxia", "name": "落霞坊市", "unlock_shop_level": 1,
        "unlock_realm_index": 0, "travel_cost": 0, "rent": 0,
        "tax_modifier": 1.0, "risk": 1.0, "customer_modifier": 1.0, "budget_modifier": 1.0,
    }


static func lock_reason(state, region: Dictionary) -> String:
    if int(state.shop_level) < int(region.get("unlock_shop_level", 1)):
        return "需铺子 Lv.%d" % int(region.get("unlock_shop_level", 1))
    if int(state.realm_index) < int(region.get("unlock_realm_index", 0)):
        return "需修为 %s" % Rules.realm_name_at(int(region.get("unlock_realm_index", 0)))
    return ""


static func _apply(state, region: Dictionary) -> void:
    state.region["current"] = String(region.get("id", "region_luoxia"))
    var unlocked: Array = state.region.get("unlocked", [])
    if not unlocked.has(String(region.get("id", ""))):
        unlocked.append(String(region.get("id", "")))
    state.region["unlocked"] = unlocked
    state.region["rent"] = max(0, int(region.get("rent", 0)))
    state.region["taxModifier"] = max(0.1, float(region.get("tax_modifier", 1.0)))
    state.region["risk"] = max(0.1, float(region.get("risk", 1.0)))
    state.region["customerModifier"] = max(0.1, float(region.get("customer_modifier", 1.0)))
    state.region["budgetModifier"] = max(0.1, float(region.get("budget_modifier", 1.0)))


static func travel(state, region_id: String, regions: Array, shop_levels: Array) -> Dictionary:
    var target: Dictionary = {}
    for item in regions:
        if item is Dictionary and String(item.get("id", "")) == region_id:
            target = item
            break
    if target.is_empty():
        return {"ok": false, "reason": "没有这个地区"}
    if String(target.get("id", "")) == String(state.region.get("current", "")):
        return {"ok": false, "reason": "已经在本地区"}
    var locked := lock_reason(state, target)
    if locked != "":
        return {"ok": false, "reason": locked}
    if not (state.queue as Array).is_empty():
        return {"ok": false, "reason": "先接待完门口的客人"}
    if not (state.events.get("pending", []) as Array).is_empty():
        return {"ok": false, "reason": "先处理门外的事"}

    var cost: int = max(0, int(target.get("travel_cost", 0)))
    if int(state.money) < cost:
        return {"ok": false, "reason": "灵石不足，需 %d" % cost}
    state.money -= cost
    _apply(state, target)
    state.time_left = 0
    state.queue = []
    EventBus.region_changed.emit(state.region)
    return {"ok": true, "region": target, "cost": cost}