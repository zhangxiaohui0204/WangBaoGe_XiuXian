class_name Achievements
extends RefCounted
## 成就：跨系统长期目标。数据源 data/achievements.json，只读游戏状态。
## 解锁后写入 state.achievements.unlocked，不改经济；进度由当前存档实时计算。

const StorySystem = preload("res://scripts/systems/story.gd")


static func default_achievements() -> Dictionary:
    return {"unlocked": [], "milestones": []}


static func _unique_unlocked(values) -> Array:
    var result: Array = []
    var seen: Dictionary = {}
    if not (values is Array):
        return result
    for item in values:
        var id := ""
        var day := 0
        if item is String:
            id = item.strip_edges()
        elif item is Dictionary:
            id = String((item as Dictionary).get("id", "")).strip_edges()
            day = max(0, int((item as Dictionary).get("day", 0)))
        if id.is_empty() or seen.has(id):
            continue
        seen[id] = true
        result.append({"id": id, "day": day})
    return result


static func _unique_milestones(values) -> Array:
    var result: Array = []
    if not (values is Array):
        return result
    for value in values:
        var count: int = max(0, int(value))
        if count > 0 and not result.has(count):
            result.append(count)
    result.sort()
    return result


static func ensure_achievements(state) -> Dictionary:
    if not (state.achievements is Dictionary):
        state.achievements = default_achievements()
    state.achievements["unlocked"] = _unique_unlocked(state.achievements.get("unlocked", []))
    state.achievements["milestones"] = _unique_milestones(state.achievements.get("milestones", []))
    return state.achievements


static func sanitize_achievements(raw) -> Dictionary:
    var box := default_achievements()
    if not (raw is Dictionary):
        return box
    box["unlocked"] = _unique_unlocked((raw as Dictionary).get("unlocked", []))
    box["milestones"] = _unique_milestones((raw as Dictionary).get("milestones", []))
    return box


static func achievements_list(data) -> Array:
    var result: Array = []
    if not (data is Array):
        return result
    for item in data:
        if item is Dictionary:
            result.append(item)
    return result


static func _employee_max(state, key: String) -> int:
    var best := 0
    for employee in state.employees:
        if employee is Dictionary:
            best = max(best, int((employee as Dictionary).get(key, 0)))
    return best


static func _role_count(state, role: String) -> int:
    var count := 0
    for employee in state.employees:
        if employee is Dictionary and String((employee as Dictionary).get("role", "")) == role:
            count += 1
    return count


static func _unique_role_count(state) -> int:
    var roles: Dictionary = {}
    for employee in state.employees:
        if employee is Dictionary:
            roles[String((employee as Dictionary).get("role", ""))] = true
    return roles.size()


static func _unique_trait_count(state) -> int:
    var ids: Dictionary = {}
    for employee in state.employees:
        if not (employee is Dictionary):
            continue
        var traits = (employee as Dictionary).get("traits", [])
        if not (traits is Array):
            continue
        for trait_def in traits:
            if trait_def is Dictionary:
                var id := String((trait_def as Dictionary).get("id", ""))
                if not id.is_empty():
                    ids[id] = true
            elif trait_def is String and not String(trait_def).is_empty():
                ids[String(trait_def)] = true
    return ids.size()


static func _stock_total(state) -> int:
    var total := 0
    for value in state.inventory.values():
        total += max(0, int(value))
    return total


static func achievement_value(state, achievement: Dictionary) -> int:
    match String(achievement.get("type", "")):
        "crafted":
            return max(0, int(state.totals.get("crafted", 0)))
        "consignment":
            return max(0, int(state.totals.get("consignment", 0)))
        "auction_spend":
            return max(0, int(state.totals.get("auctionSpend", 0)))
        "employee_max_level":
            return _employee_max(state, "level")
        "employee_max_craft":
            return _employee_max(state, "craft")
        "employee_max_sales":
            return _employee_max(state, "sales")
        "guards":
            return _role_count(state, "guard")
        "alchemists":
            return _role_count(state, "alchemist")
        "forges":
            return _role_count(state, "forge")
        "story_completed":
            return (state.story.get("completed", []) as Array).size()
        "story_flags":
            return (state.story.get("flags", []) as Array).size()
        "ending_seen":
            return (state.legacy.get("endings", []) as Array).size()
        "regions_visited":
            return (state.region.get("unlocked", []) as Array).size()
        "event_handled":
            return (state.events.get("history", []) as Array).size()
        "broke":
            return 1 if int(state.money) <= 100 else 0
        "all_roles":
            return _unique_role_count(state)
        "unique_traits":
            return _unique_trait_count(state)
        "stock_total":
            return _stock_total(state)
    return max(0, StorySystem.objective_value(state, achievement, []))


static func achievement_progress(state, achievement: Dictionary) -> Dictionary:
    var box := ensure_achievements(state)
    var id := String(achievement.get("id", ""))
    var target: int = max(1, int(achievement.get("value", 1)))
    var current: int = max(0, achievement_value(state, achievement))
    var record: Dictionary = {}
    for item in box.get("unlocked", []):
        if item is Dictionary and String((item as Dictionary).get("id", "")) == id:
            record = item
            break
    return {
        "id": id,
        "name": String(achievement.get("name", "")),
        "desc": String(achievement.get("desc", "")),
        "category": String(achievement.get("category", "其他")),
        "hidden": bool(achievement.get("hidden", false)),
        "current": current,
        "target": target,
        "percent": mini(100, int(round(float(current) * 100.0 / float(target)))),
        "done": not record.is_empty() or current >= target,
        "unlocked": not record.is_empty(),
        "day": int(record.get("day", 0)) if not record.is_empty() else 0,
    }


static func status(state, data) -> Dictionary:
    var list: Array = []
    var categories: Array = []
    var unlocked_count := 0
    for achievement in achievements_list(data):
        var row := achievement_progress(state, achievement)
        list.append(row)
        if bool(row.get("unlocked", false)):
            unlocked_count += 1
        var category := String(row.get("category", "其他"))
        if not categories.has(category):
            categories.append(category)
    return {
        "list": list,
        "unlockedCount": unlocked_count,
        "total": list.size(),
        "categories": categories,
    }


static func sync(state, data) -> Array:
    var box := ensure_achievements(state)
    var newly: Array = []
    var unlocked: Array = box.get("unlocked", [])
    for achievement in achievements_list(data):
        var id := String(achievement.get("id", ""))
        if id.is_empty():
            continue
        var exists := false
        for item in unlocked:
            if item is Dictionary and String((item as Dictionary).get("id", "")) == id:
                exists = true
                break
        if exists:
            continue
        var target: int = max(1, int(achievement.get("value", 1)))
        if achievement_value(state, achievement) < target:
            continue
        var day: int = max(1, int(state.day))
        unlocked.append({"id": id, "day": day})
        newly.append({
            "id": id,
            "name": String(achievement.get("name", "")),
            "category": String(achievement.get("category", "")),
        })
    box["unlocked"] = unlocked
    return newly


static func milestone_list(data) -> Array:
    var result: Array = []
    if not (data is Array):
        return result
    for item in data:
        if item is Dictionary:
            result.append({
                "count": max(1, int((item as Dictionary).get("count", 1))),
                "money": max(0, int((item as Dictionary).get("money", 0))),
            })
    result.sort_custom(func(a, b): return int(a.get("count", 0)) < int(b.get("count", 0)))
    return result


static func milestone_status(state, data) -> Array:
    var box := ensure_achievements(state)
    var result: Array = []
    var unlocked_count := (box.get("unlocked", []) as Array).size()
    for item in milestone_list(data):
        var count := int(item.get("count", 1))
        result.append({
            "count": count,
            "money": int(item.get("money", 0)),
            "reached": unlocked_count >= count,
            "claimed": (box.get("milestones", []) as Array).has(count),
        })
    return result


static func grant_milestones(state, data) -> Array:
    var box := ensure_achievements(state)
    var granted: Array = []
    var unlocked_count := (box.get("unlocked", []) as Array).size()
    var claimed: Array = box.get("milestones", [])
    for item in milestone_list(data):
        var count := int(item.get("count", 1))
        if unlocked_count < count or claimed.has(count):
            continue
        claimed.append(count)
        state.money = max(0, int(state.money) + int(item.get("money", 0)))
        granted.append({"count": count, "money": int(item.get("money", 0))})
    box["milestones"] = claimed
    return granted