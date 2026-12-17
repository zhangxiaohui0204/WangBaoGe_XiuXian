class_name Tutorial
extends RefCounted
## 新手引导（老周 6 步）：只读游戏状态推算进度，不改经济、不送数值。
## 数据表见 code/data/tutorial.json；方案见 docs/M12_PLAN.md §三。

## 触发前提：首日、零成交、未完成、未跳过。
static func should_trigger(state) -> bool:
    var info := _state(state)
    if bool(info.get("done", false)) or bool(info.get("skipped", false)):
        return false
    if int(state.day) > 1:
        return false
    if int(state.totals.get("deals", 0)) > 0:
        return false
    return true


## 当前引导信息：active 为是否展示；step/id/title/text/highlight/allow 供 UI 直接消费。
## 进度按判定键推导（取已达成键的最高步骤），推导结果写回状态（docs/M12_PLAN.md §3.2）。
static func status(state, tutorial_data) -> Dictionary:
    var steps := _steps(tutorial_data)
    var info := _state(state)
    var result := {
        "active": false,
        "done": bool(info.get("done", false)),
        "skipped": bool(info.get("skipped", false)),
        "step": int(info.get("step", 0)),
        "total": steps.size(),
        "npc": String((tutorial_data as Dictionary).get("npc", "")),
        "id": "", "title": "", "text": "", "highlight": "", "allow": [],
    }
    if steps.is_empty():
        return result

    var max_step := steps.size()
    var step := clampi(maxi(int(info.get("step", 0)), _derived_step(state, steps)), 0, max_step)
    info["step"] = step
    if step >= max_step:
        info["done"] = true
    state.tutorial = info

    result["step"] = step
    result["done"] = bool(info.get("done", false))
    if step >= max_step:
        return result

    var row = steps[step]
    if not (row is Dictionary):
        return result
    var item: Dictionary = row
    result["active"] = should_trigger(state)
    result["id"] = String(item.get("id", ""))
    result["title"] = String(item.get("title", ""))
    result["text"] = String(item.get("text", ""))
    result["highlight"] = String(item.get("highlight", ""))
    result["allow"] = (item.get("allow", []) as Array).duplicate()
    return result


## 门控：引导期间只放行当前步的 allow；未在引导中一律放行。
static func allows(state, tutorial_data, action: String) -> bool:
    var info := status(state, tutorial_data)
    if not bool(info.get("active", false)):
        return true
    var allow: Array = info.get("allow", [])
    return allow.is_empty() or allow.has(action)


## 主动跳过：写入 skipped 并视为完成，重复调用幂等。
static func skip(state) -> Dictionary:
    var info := _state(state)
    info["skipped"] = true
    info["done"] = true
    state.tutorial = info
    return {"ok": true, "state": info.duplicate()}


## 判定键 → 是否达成。键集合由 tutorial.json 的 advance 定义（docs/M12_PLAN.md §3.1）。
## UI 侧状态（篮子、主线弹窗）由 note_action 上报，其余从 GameState 只读推导。
static func advance_met(state, advance: String) -> bool:
    var marks = state.tutorial.get("marks", {})
    if marks is Dictionary and bool((marks as Dictionary).get(advance, false)):
        return true
    match advance:
        "customer_at_counter":
            return not (state.queue as Array).is_empty()
        "basket_not_empty":
            return false
        "deal_done_today":
            return int(state.today.get("deals", 0)) > 0
        "day_advanced":
            return int(state.day) > 1
        "story_panel_opened":
            return false
        "realm_ge_1":
            return int(state.realm_index) >= 1
    return false


## UI 上报一次性动作：把对应判定键记为已达成（写进 state.tutorial.marks，随存档保留）。
static func note_action(state, action: String) -> void:
    var advance := ""
    match action:
        "add_to_basket":
            advance = "basket_not_empty"
        "open_story":
            advance = "story_panel_opened"
        _:
            return
    var info := _state(state)
    var marks = info.get("marks", {})
    if not (marks is Dictionary):
        marks = {}
    (marks as Dictionary)[advance] = true
    info["marks"] = marks
    state.tutorial = info


static func _steps(tutorial_data) -> Array:
    if not (tutorial_data is Dictionary):
        return []
    var raw = (tutorial_data as Dictionary).get("steps", [])
    return raw if raw is Array else []


static func _state(state) -> Dictionary:
    var info = state.tutorial
    if not (info is Dictionary):
        info = {"step": 0, "done": false, "skipped": false, "marks": {}}
    var result: Dictionary = (info as Dictionary).duplicate(true)
    result["step"] = max(0, int(result.get("step", 0)))
    result["done"] = bool(result.get("done", false))
    result["skipped"] = bool(result.get("skipped", false))
    if not (result.get("marks") is Dictionary):
        result["marks"] = {}
    return result


## 从状态推导应到的步数：取「已达成判定键的最高步骤 + 1」。
## 判定键之间不要求同时成立（招呼完客人队列就空了，但篮子里的货还在）。
static func _derived_step(state, steps: Array) -> int:
    var reached := 0
    for index in steps.size():
        var row = steps[index]
        if not (row is Dictionary):
            break
        if advance_met(state, String((row as Dictionary).get("advance", ""))):
            reached = maxi(reached, index + 1)
    return reached
