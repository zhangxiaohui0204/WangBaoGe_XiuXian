class_name Endings
extends RefCounted
## 三结局与二周目继承。
##
## endings.json 是唯一内容源；结局条件复用 story 的目标判定，只读游戏状态。
## 达成任一套条件后由玩家自行选择；选择写入 ending 与 legacy，不改经济。
## 与 Web 版 web/endings.mjs 同一套规则。

const StorySystem = preload("res://scripts/systems/story.gd")


static func default_ending() -> Dictionary:
    return {"chosen": "", "day": 0}


static func default_legacy() -> Dictionary:
    return {"runs": 0, "endings": []}


static func _unique_strings(values) -> Array:
    var result: Array = []
    if not (values is Array):
        return result
    for value in values:
        var text := str(value).strip_edges()
        if not text.is_empty() and not result.has(text):
            result.append(text)
    return result


static func ensure_ending(state) -> Dictionary:
    if not (state.ending is Dictionary):
        state.ending = default_ending()
    state.ending["chosen"] = str(state.ending.get("chosen", ""))
    state.ending["day"] = max(0, int(state.ending.get("day", 0)))
    return state.ending


static func sanitize_ending(raw) -> Dictionary:
    var ending := default_ending()
    if not (raw is Dictionary):
        return ending
    var source: Dictionary = raw
    ending["chosen"] = str(source.get("chosen", ""))
    ending["day"] = max(0, int(source.get("day", 0)))
    return ending


static func ensure_legacy(state) -> Dictionary:
    if not (state.legacy is Dictionary):
        state.legacy = default_legacy()
    state.legacy["runs"] = max(0, int(state.legacy.get("runs", 0)))
    state.legacy["endings"] = _unique_strings(state.legacy.get("endings", []))
    return state.legacy


static func sanitize_legacy(raw) -> Dictionary:
    var legacy := default_legacy()
    if not (raw is Dictionary):
        return legacy
    var source: Dictionary = raw
    legacy["runs"] = max(0, int(source.get("runs", 0)))
    legacy["endings"] = _unique_strings(source.get("endings", []))
    return legacy


static func ending_list(endings_data) -> Array:
    return endings_data if endings_data is Array else []


static func progress(state, endings_data) -> Array:
    var result: Array = []
    for entry in ending_list(endings_data):
        if not (entry is Dictionary):
            continue
        var item: Dictionary = entry
        var requirements: Array = []
        var unlocked := true
        var raw_requirements = item.get("requirements", [])
        if not (raw_requirements is Array) or (raw_requirements as Array).is_empty():
            unlocked = false
        else:
            for requirement in raw_requirements:
                var row := StorySystem.objective_progress(state, requirement, [])
                requirements.append(row)
                if not bool(row.get("done", false)):
                    unlocked = false
        result.append({
            "id": String(item.get("id", "")),
            "name": String(item.get("name", "")),
            "title": String(item.get("title", "")),
            "desc": String(item.get("desc", "")),
            "reward": item.get("reward", null),
            "requirements": requirements,
            "unlocked": unlocked,
        })
    return result


static func status(state, endings_data) -> Dictionary:
    var ending := ensure_ending(state)
    var legacy := ensure_legacy(state)
    var list := progress(state, endings_data)
    var chosen: Dictionary = {}
    var unlocked_count := 0
    for entry in list:
        if not (entry is Dictionary):
            continue
        if bool((entry as Dictionary).get("unlocked", false)):
            unlocked_count += 1
        if String((entry as Dictionary).get("id", "")) == String(ending.get("chosen", "")):
            chosen = entry
    return {
        "endings": list,
        "unlockedCount": unlocked_count,
        "chosen": String(ending.get("chosen", "")),
        "chosenEnding": chosen,
        "day": int(ending.get("day", 0)),
        "legacy": (legacy as Dictionary).duplicate(true),
        "seenCount": (legacy.get("endings", []) as Array).size(),
    }


static func choose(state, ending_id: String, endings_data) -> Dictionary:
    var ending := ensure_ending(state)
    var legacy := ensure_legacy(state)
    var target: Dictionary = {}
    for entry in progress(state, endings_data):
        if entry is Dictionary and String((entry as Dictionary).get("id", "")) == ending_id:
            target = entry
            break
    if target.is_empty():
        return {"ok": false, "reason": "未知结局"}
    if not String(ending.get("chosen", "")).is_empty():
        return {"ok": false, "reason": "本局已经择道"}
    if not bool(target.get("unlocked", false)):
        return {"ok": false, "reason": "结局条件尚未达成"}

    ending["chosen"] = ending_id
    ending["day"] = max(1, int(state.day))
    var seen: Array = legacy.get("endings", [])
    if not seen.has(ending_id):
        seen.append(ending_id)
    legacy["endings"] = seen
    legacy["runs"] = int(legacy.get("runs", 0)) + 1
    return {"ok": true, "ending": target}


static func merge_legacy(a, b) -> Dictionary:
    var left := sanitize_legacy(a)
    var right := sanitize_legacy(b)
    var endings: Array = left.get("endings", []).duplicate()
    for id in right.get("endings", []):
        if not endings.has(id):
            endings.append(id)
    return {
        "runs": max(int(left.get("runs", 0)), int(right.get("runs", 0))),
        "endings": endings,
    }


static func new_game_plus_legacy(state) -> Dictionary:
    return sanitize_legacy(state.legacy if state != null else {})