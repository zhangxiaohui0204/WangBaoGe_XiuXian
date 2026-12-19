class_name InsightSystem
extends RefCounted
## 悟性：元婴中期封顶后，用富余修为换取的永久加成（M14-2）。
## 只做三项数据驱动的减法/微加成，不引入随机数，保证双端 parity。

## 参悟一次消耗的修为。
const COST := 50000

## 当前已分配总点数。
static func spent_points(state) -> int:
    var info: Dictionary = _info(state)
    var allocated = info.get("allocated", {})
    var total := 0
    if allocated is Dictionary:
        for key in (allocated as Dictionary).keys():
            total += max(0, int((allocated as Dictionary)[key]))
    return total

## 某类加成的累计效果（已分配点数 × 每点效果）。
static func bonus(state, insights: Array, effect_type: String) -> float:
    var info: Dictionary = _info(state)
    var allocated = info.get("allocated", {})
    if not (allocated is Dictionary):
        return 0.0
    var total: float = 0.0
    for row in insights:
        if not (row is Dictionary):
            continue
        var item: Dictionary = row
        var effect = item.get("effect", {})
        if not (effect is Dictionary):
            continue
        if String((effect as Dictionary).get("type", "")) != effect_type:
            continue
        var points: int = max(0, int((allocated as Dictionary).get(String(item.get("id", "")), 0)))
        total += float(points) * float((effect as Dictionary).get("per_point", 0.0))
    return total


## 状态快照：可用点数 / 累计 / 各项已分配与上限。
static func status(state, insights: Array) -> Dictionary:
    var info: Dictionary = _info(state)
    var allocated = info.get("allocated", {})
    var rows: Array = []
    for row in insights:
        if not (row is Dictionary):
            continue
        var item: Dictionary = row
        var iid := String(item.get("id", ""))
        var used := 0
        if allocated is Dictionary:
            used = max(0, int((allocated as Dictionary).get(iid, 0)))
        rows.append({
            "id": iid,
            "name": String(item.get("name", "")),
            "desc": String(item.get("desc", "")),
            "used": used,
            "max": max(0, int(item.get("max", 0))),
        })
    return {
        "points": max(0, int(info.get("points", 0))),
        "total": max(0, int(info.get("total", 0))),
        "spent": spent_points(state),
        "items": rows,
    }


## 分配一点到指定悟性；已满或点数不足时返回失败。
static func allocate(state, insights: Array, insight_id: String) -> Dictionary:
    var info: Dictionary = _info(state)
    if int(info.get("points", 0)) <= 0:
        return {"ok": false, "reason": "没有可用的悟性点"}
    var target: Dictionary = {}
    for row in insights:
        if row is Dictionary and String((row as Dictionary).get("id", "")) == insight_id:
            target = row
            break
    if target.is_empty():
        return {"ok": false, "reason": "没有这项悟性"}

    var allocated = info.get("allocated", {})
    if not (allocated is Dictionary):
        allocated = {}
    var used: int = max(0, int((allocated as Dictionary).get(insight_id, 0)))
    var cap: int = max(0, int(target.get("max", 0)))
    if used >= cap:
        return {"ok": false, "reason": "「%s」已至上限" % String(target.get("name", insight_id))}

    (allocated as Dictionary)[insight_id] = used + 1
    info["allocated"] = allocated
    info["points"] = int(info.get("points", 0)) - 1
    state.insight = info
    return {"ok": true, "insight": info.duplicate(true)}


static func _info(state) -> Dictionary:
    var info = state.insight
    if not (info is Dictionary):
        info = {"points": 0, "total": 0, "allocated": {}}
    var result: Dictionary = (info as Dictionary).duplicate(true)
    result["points"] = max(0, int(result.get("points", 0)))
    result["total"] = max(0, int(result.get("total", 0)))
    if not (result.get("allocated") is Dictionary):
        result["allocated"] = {}
    return result
