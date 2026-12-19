class_name Story
extends RefCounted
## 主线 / 当前目标：只读游戏状态，不直接发钱或改经济。
## 与 Web 版 web/story.mjs 使用同一份 data/story.json 与同一套目标类型。


static func default_story() -> Dictionary:
    return {"step": 0, "flags": [], "completed": []}


static func _unique_strings(values) -> Array:
    var result: Array = []
    if not (values is Array):
        return result
    for value in values:
        var text := String(value).strip_edges()
        if not text.is_empty() and not result.has(text):
            result.append(text)
    return result


static func ensure_story(state) -> Dictionary:
    if not (state.story is Dictionary):
        state.story = default_story()
    state.story["step"] = max(0, int(state.story.get("step", 0)))
    state.story["flags"] = _unique_strings(state.story.get("flags", []))
    state.story["completed"] = _unique_strings(state.story.get("completed", []))
    return state.story


static func sanitize_story(raw) -> Dictionary:
    var story := default_story()
    if not (raw is Dictionary):
        return story
    var source: Dictionary = raw
    story["step"] = max(0, int(source.get("step", 0)))
    story["flags"] = _unique_strings(source.get("flags", []))
    story["completed"] = _unique_strings(source.get("completed", []))
    return story


static func _any_ending_ready(state, endings) -> bool:
    if not (endings is Array):
        return false
    for ending in endings:
        if not (ending is Dictionary):
            continue
        var requirements = (ending as Dictionary).get("requirements", [])
        if not (requirements is Array) or (requirements as Array).is_empty():
            continue
        var ok := true
        for requirement in requirements:
            if not (requirement is Dictionary):
                ok = false
                break
            var target: int = max(0, int((requirement as Dictionary).get("value", 0)))
            if max(0, objective_value(state, requirement, [])) < target:
                ok = false
                break
        if ok:
            return true
    return false


static func objective_value(state, objective, endings = []) -> int:
    if not (objective is Dictionary):
        return 0
    var item: Dictionary = objective
    match String(item.get("type", "")):
        "money":
            return max(0, int(state.money))
        "reputation":
            return int(state.reputation)
        "shop_level":
            return int(state.shop_level)
        "realm_index":
            return int(state.realm_index)
        "day":
            return int(state.day)
        "total_revenue":
            return int(state.totals.get("revenue", 0))
        "total_deals":
            return int(state.totals.get("deals", 0))
        "total_days":
            return int(state.totals.get("days", 0))
        "commission_reward":
            return int(state.totals.get("commissionReward", 0))
        "employees":
            return (state.employees as Array).size()
        "building_level":
            var wanted := String(item.get("building", "any"))
            var production: Dictionary = state.production
            if wanted == "any":
                var best := 0
                for value in production.values():
                    if value is Dictionary:
                        best = max(best, int((value as Dictionary).get("level", 0)))
                return best
            return int((production.get(wanted, {}) as Dictionary).get("level", 0))
        "sect_favor":
            return int(state.sect.get("favor", 0))
        "auction_wins":
            return int(state.totals.get("auctionWins", 0))
        "region_visited":
            var unlocked: Array = state.region.get("unlocked", [])
            return 1 if unlocked.has(String(item.get("region", ""))) else 0
        "market_share":
            if state.market is Dictionary:
                return int(state.market.get("share", 0))
            return 0
        "cultivation":
            # 按历史最高修为判定：参悟会消耗当前修为，但不倒退主线进度（M14-2）。
            return max(max(0, int(state.cultivation_peak)), max(0, int(state.cultivation)))
        "ending_ready":
            return 1 if _any_ending_ready(state, endings) else 0
        "flag":
            var story := ensure_story(state)
            return 1 if (story.get("flags", []) as Array).has(String(item.get("flag", ""))) else 0
    return 0


static func objective_progress(state, objective, endings = []) -> Dictionary:
    if not (objective is Dictionary):
        return {"id": "", "type": "", "label": "", "current": 0, "target": 0, "done": false, "percent": 100}
    var item: Dictionary = objective
    var target: int = max(0, int(item.get("value", 0)))
    var current: int = max(0, objective_value(state, item, endings))
    return {
        "id": String(item.get("id", "")),
        "type": String(item.get("type", "")),
        "label": String(item.get("label", "")),
        "current": current,
        "target": target,
        "done": current >= target,
        "percent": 100 if target <= 0 else mini(100, int(round(float(current) * 100.0 / float(target)))),
    }


static func steps(story_data) -> Array:
    return story_data if story_data is Array else []


static func current_step(state, story_data) -> Dictionary:
    var story := ensure_story(state)
    var list := steps(story_data)
    var index := int(story.get("step", 0))
    if index < 0 or index >= list.size():
        return {}
    var item = list[index]
    return item if item is Dictionary else {}


static func status(state, story_data, endings = []) -> Dictionary:
    var story := ensure_story(state)
    var list := steps(story_data)
    var current := current_step(state, list)
    var objectives: Array = []
    var done_count := 0
    if not current.is_empty():
        for objective in current.get("objectives", []):
            var progress := objective_progress(state, objective, endings)
            objectives.append(progress)
            if bool(progress.get("done", false)):
                done_count += 1
    return {
        "step": int(story.get("step", 0)),
        "completed": mini(int(story.get("step", 0)), list.size()),
        "total": list.size(),
        "flags": (story.get("flags", []) as Array).duplicate(),
        "finished": current.is_empty(),
        "chapter": int(current.get("chapter", 0)),
        "chapter_title": String(current.get("chapter_title", "")),
        "title": String(current.get("title", "")),
        "desc": String(current.get("desc", "")),
        "reward": current.get("reward", null),
        "objectives": objectives,
        "doneCount": done_count,
        "objectiveCount": objectives.size(),
    }


static func sync(state, story_data, endings = []) -> Dictionary:
    var story := ensure_story(state)
    var list := steps(story_data)
    var advanced: Array = []
    var guard := 0
    while int(story.get("step", 0)) < list.size() and guard < list.size() + 4:
        guard += 1
        var step = list[int(story.get("step", 0))]
        if not (step is Dictionary):
            break
        var objectives: Array = (step as Dictionary).get("objectives", [])
        var done := not objectives.is_empty()
        if done:
            for objective in objectives:
                if not bool(objective_progress(state, objective, endings).get("done", false)):
                    done = false
                    break
        if not done:
            break

        var id := String((step as Dictionary).get("id", "story_%d" % (int(story.get("step", 0)) + 1)))
        var completed: Array = story.get("completed", [])
        if not completed.has(id):
            completed.append(id)
        story["completed"] = completed

        var reward = (step as Dictionary).get("reward", {})
        var money := 0
        if reward is Dictionary:
            money = max(0, int((reward as Dictionary).get("money", 0)))
            if money > 0:
                state.money += money
            for flag in _unique_strings((reward as Dictionary).get("flags", [])):
                var flags: Array = story.get("flags", [])
                if not flags.has(flag):
                    flags.append(flag)
                story["flags"] = flags

        advanced.append({
            "id": id,
            "chapter": int((step as Dictionary).get("chapter", 0)),
            "chapter_title": String((step as Dictionary).get("chapter_title", "")),
            "title": String((step as Dictionary).get("title", "")),
            "reward": reward,
            "money": money,
        })
        story["step"] = int(story.get("step", 0)) + 1

    return {"advanced": advanced, "status": status(state, list, endings)}


static func progress_text(state, story_data) -> String:
    var info := status(state, story_data)
    if bool(info.get("finished", false)):
        return "主线已全部完成"
    return "第 %d 章 · %s %d/%d" % [
        int(info.get("chapter", 0)), String(info.get("title", "")),
        int(info.get("doneCount", 0)), int(info.get("objectiveCount", 0)),
    ]
