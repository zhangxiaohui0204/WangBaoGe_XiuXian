class_name Decorations
extends RefCounted
## 装修：一次性购买、永久生效的店铺陈设。
## 只影响客群预算 / 客流 / 等待 / 声望，不改价格公式。

const STYLES := [
    {"id": "classic", "name": "古木", "desc": "原木与青砖，最稳妥的铺面。"},
    {"id": "crimson", "name": "朱漆", "desc": "朱漆梁柱，气派但不便宜。"},
    {"id": "jade", "name": "青玉", "desc": "青玉点缀，清淡雅致。"},
]


static func default_decorations() -> Dictionary:
    return {"owned": [], "style": "classic"}


static func _style_ids() -> Array:
    var ids: Array = []
    for style in STYLES:
        ids.append(String((style as Dictionary).get("id", "")))
    return ids


static func sanitize_decorations(raw) -> Dictionary:
    var deco := default_decorations()
    if not (raw is Dictionary):
        return deco
    var source: Dictionary = raw
    var owned: Array = []
    var seen: Dictionary = {}
    for item in source.get("owned", []):
        var key := ""
        if item is String:
            key = String(item).strip_edges()
        elif item is Dictionary:
            key = String((item as Dictionary).get("id", "")).strip_edges()
        if key.is_empty() or seen.has(key):
            continue
        seen[key] = true
        owned.append(key)
    deco["owned"] = owned
    var style := String(source.get("style", "classic"))
    deco["style"] = style if _style_ids().has(style) else "classic"
    return deco


static func ensure(state) -> Dictionary:
    if not (state.decorations is Dictionary):
        state.decorations = default_decorations()
    var deco: Dictionary = state.decorations
    if not (deco.get("owned", []) is Array):
        deco["owned"] = []
    if not _style_ids().has(String(deco.get("style", "classic"))):
        deco["style"] = "classic"
    return deco


static func decoration_list(data) -> Array:
    var result: Array = []
    if not (data is Array):
        return result
    for item in data:
        if item is Dictionary:
            result.append(item)
    return result


static func status(state, data) -> Array:
    var deco := ensure(state)
    var result: Array = []
    for item in decoration_list(data):
        var id := String((item as Dictionary).get("id", ""))
        result.append({
            "id": id,
            "name": String((item as Dictionary).get("name", "")),
            "desc": String((item as Dictionary).get("desc", "")),
            "category": String((item as Dictionary).get("category", "陈设")),
            "cost": max(0, int((item as Dictionary).get("cost", 0))),
            "requiredLevel": max(1, int((item as Dictionary).get("required_level", 1))),
            "effects": (item as Dictionary).get("effects", {}),
            "owned": (deco.get("owned", []) as Array).has(id),
        })
    return result


static func _sum(state, data, key: String) -> float:
    var deco := ensure(state)
    var total := 0.0
    for item in decoration_list(data):
        if not (deco.get("owned", []) as Array).has(String((item as Dictionary).get("id", ""))):
            continue
        var effects = (item as Dictionary).get("effects", {})
        if effects is Dictionary:
            total += float((effects as Dictionary).get(key, 0.0))
    return total


static func budget_bonus(state, data) -> float:
    return min(0.2, _sum(state, data, "budget_bonus"))


static func customer_bonus(state, data) -> int:
    return min(2, int(floor(_sum(state, data, "customer_bonus"))))


static func wait_bonus(state, data) -> int:
    return min(3, int(floor(_sum(state, data, "wait_bonus"))))


static func reputation_bonus(state, data) -> int:
    return min(20, int(floor(_sum(state, data, "reputation"))))


static func summary(state, data) -> Dictionary:
    var list := status(state, data)
    var owned_count := 0
    for item in list:
        if bool((item as Dictionary).get("owned", false)):
            owned_count += 1
    return {
        "list": list,
        "ownedCount": owned_count,
        "budgetBonus": budget_bonus(state, data),
        "customerBonus": customer_bonus(state, data),
        "waitBonus": wait_bonus(state, data),
        "reputationBonus": reputation_bonus(state, data),
        "style": String(ensure(state).get("style", "classic")),
    }


static func buy(state, decoration_id: String, data) -> Dictionary:
    var deco := ensure(state)
    var target: Dictionary = {}
    for item in decoration_list(data):
        if String((item as Dictionary).get("id", "")) == decoration_id:
            target = item
            break
    if target.is_empty():
        return {"ok": false, "reason": "没有这套装修"}
    if (deco.get("owned", []) as Array).has(decoration_id):
        return {"ok": false, "reason": "已经买过了"}
    var level := int(state.shop_level)
    if level < int(target.get("required_level", 1)):
        return {"ok": false, "reason": "需铺子 Lv.%d" % int(target.get("required_level", 1))}
    var cost: int = max(0, int(target.get("cost", 0)))
    if int(state.money) < cost:
        return {"ok": false, "reason": "灵石不足，需 %d" % cost}
    state.money = int(state.money) - cost
    var owned: Array = deco.get("owned", [])
    owned.append(decoration_id)
    deco["owned"] = owned
    return {"ok": true, "decoration": target, "cost": cost}


static func set_style(state, style_id: String) -> Dictionary:
    var deco := ensure(state)
    if not _style_ids().has(style_id):
        return {"ok": false, "reason": "没有这种风格"}
    deco["style"] = style_id
    return {"ok": true, "style": style_id}