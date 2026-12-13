class_name DailyTasks
extends RefCounted
## 每日任务：每天 3 条，按 day + seed 确定性生成，完成后手动领取。
## 只读今日统计，领取时发灵石；日结重置。

const TASK_COUNT := 3


static func empty_daily() -> Dictionary:
    return {"day": 0, "tasks": []}


static func sanitize_daily(raw) -> Dictionary:
    var daily := empty_daily()
    if not (raw is Dictionary):
        return daily
    var source: Dictionary = raw
    daily["day"] = max(0, int(source.get("day", 0)))
    var tasks: Array = []
    var seen: Dictionary = {}
    for item in source.get("tasks", []):
        if not (item is Dictionary):
            continue
        var id := String((item as Dictionary).get("id", "")).strip_edges()
        if id.is_empty() or seen.has(id):
            continue
        seen[id] = true
        tasks.append({"id": id, "claimed": bool((item as Dictionary).get("claimed", false))})
    daily["tasks"] = tasks
    return daily


static func task_list(data) -> Array:
    var result: Array = []
    if not (data is Array):
        return result
    for item in data:
        if item is Dictionary:
            result.append(item)
    return result


static func generate(state, data) -> Dictionary:
    var level: int = max(1, int(state.shop_level))
    var pool: Array = []
    for item in task_list(data):
        if int((item as Dictionary).get("min_shop_level", 1)) > level:
            continue
        var id := String((item as Dictionary).get("id", ""))
        if not id.is_empty():
            pool.append(id)
    var rng := Rules.rng_for("daily|%d|%d" % [max(1, int(state.day)), int(state.seed_value)])
    var tasks: Array = []
    while tasks.size() < TASK_COUNT and not pool.is_empty():
        var index := int(floor(rng.randf() * float(pool.size())))
        tasks.append({"id": String(pool[index]), "claimed": false})
        pool.remove_at(index)
    return {"day": max(1, int(state.day)), "tasks": tasks}


static func ensure(state, data) -> Dictionary:
    if not (state.daily is Dictionary):
        state.daily = empty_daily()
    var daily: Dictionary = state.daily
    var tasks = daily.get("tasks", [])
    if int(daily.get("day", 0)) != max(1, int(state.day)) or not (tasks is Array) or (tasks as Array).is_empty():
        state.daily = generate(state, data)
    return state.daily


static func _today_value(state, type: String) -> int:
    match type:
        "deals_today":
            return max(0, int(state.today.get("deals", 0)))
        "revenue_today":
            return max(0, int(state.today.get("revenue", 0)))
        "profit_today":
            return max(0, int(state.today.get("revenue", 0)) - int(state.today.get("cost", 0)))
        "crafted_today":
            return max(0, int(state.today.get("crafted", 0)))
        "events_today":
            return max(0, int(state.today.get("eventsHandled", 0)))
        "auto_served_today":
            return max(0, int(state.today.get("autoServed", 0)))
    return 0


static func task_progress(state, task: Dictionary, data) -> Dictionary:
    var def: Dictionary = {}
    for item in task_list(data):
        if String((item as Dictionary).get("id", "")) == String(task.get("id", "")):
            def = item
            break
    var target: int = max(1, int(def.get("value", 1)))
    var current: int = _today_value(state, String(def.get("type", ""))) if not def.is_empty() else 0
    var claimed := bool(task.get("claimed", false))
    return {
        "id": String(task.get("id", "")),
        "name": String(def.get("name", task.get("id", ""))),
        "desc": String(def.get("desc", "")),
        "type": String(def.get("type", "")),
        "current": current,
        "target": target,
        "reward": max(0, int(def.get("reward", 0))),
        "percent": mini(100, int(round(float(current) * 100.0 / float(target)))),
        "done": claimed or current >= target,
        "claimed": claimed,
    }


static func status(state, data) -> Dictionary:
    var daily := ensure(state, data)
    var tasks: Array = []
    var claimed_count := 0
    for task in daily.get("tasks", []):
        if not (task is Dictionary):
            continue
        var row := task_progress(state, task, data)
        tasks.append(row)
        if bool(row.get("claimed", false)):
            claimed_count += 1
    return {
        "day": int(daily.get("day", 1)),
        "tasks": tasks,
        "claimedCount": claimed_count,
    }


static func claim(state, task_id: String, data) -> Dictionary:
    var daily := ensure(state, data)
    var target_task: Dictionary = {}
    for task in daily.get("tasks", []):
        if task is Dictionary and String((task as Dictionary).get("id", "")) == task_id:
            target_task = task
            break
    if target_task.is_empty():
        return {"ok": false, "reason": "今日没有这条任务"}
    if bool(target_task.get("claimed", false)):
        return {"ok": false, "reason": "这条任务已经领取过了"}
    var progress := task_progress(state, target_task, data)
    if int(progress.get("current", 0)) < int(progress.get("target", 1)):
        return {"ok": false, "reason": "任务尚未完成"}
    state.money = max(0, int(state.money) + int(progress.get("reward", 0)))
    target_task["claimed"] = true
    return {"ok": true, "task": progress, "reward": int(progress.get("reward", 0))}