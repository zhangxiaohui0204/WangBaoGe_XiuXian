class_name Market
extends RefCounted
## 万通商会 · 坊市份额。
##
## 每日收店时按当日营业额记账，份额 = 近 7 日玩家营业额 / (玩家 + 万通)。
## 万通营业额由 data/rivals.json 的日基准、日增长与地区系数决定，
## 完全确定、无随机；玩家只能靠做大流水提高份额。
## 与 Web 版 web/market.mjs 同一套规则。只记录与展示，不扣钱、不锁玩法。


static func empty_market() -> Dictionary:
    return {"history": [], "player7": 0, "rival7": 0, "share": 0, "best": 0}


static func ensure_market(state) -> Dictionary:
    if not (state.market is Dictionary):
        state.market = empty_market()
    var market: Dictionary = state.market
    if not (market.get("history") is Array):
        market["history"] = []
    var history: Array = market["history"]
    if history.size() > 60:
        history = history.slice(history.size() - 60)
        market["history"] = history
    market["player7"] = max(0, int(market.get("player7", 0)))
    market["rival7"] = max(0, int(market.get("rival7", 0)))
    market["share"] = clampi(int(market.get("share", 0)), 0, 100)
    market["best"] = clampi(int(market.get("best", 0)), 0, 100)
    return market


static func sanitize_market(raw) -> Dictionary:
    var market := empty_market()
    if not (raw is Dictionary):
        return market
    var source: Dictionary = raw
    var history: Array = market["history"]
    var seen: Dictionary = {}
    for entry in source.get("history", []):
        if not (entry is Dictionary):
            continue
        var day: int = max(1, int((entry as Dictionary).get("day", 1)))
        if seen.has(day):
            continue
        seen[day] = true
        history.append({
            "day": day,
            "revenue": max(0, int((entry as Dictionary).get("revenue", 0))),
            "rival": max(0, int((entry as Dictionary).get("rival", 0))),
        })
    history.sort_custom(func(a, b): return int(a.get("day", 0)) < int(b.get("day", 0)))
    if history.size() > 60:
        history = history.slice(history.size() - 60)
    market["history"] = history
    _recompute(market)
    market["best"] = max(int(market["best"]), clampi(int(source.get("best", 0)), 0, 100))
    return market


static func rival_config(rivals: Array) -> Dictionary:
    for item in rivals:
        if item is Dictionary and String((item as Dictionary).get("id", "")) == "wantong":
            return item
    for item in rivals:
        if item is Dictionary:
            return item
    return {}


static func rival_daily_revenue(rival: Dictionary, day: int, region_id: String) -> int:
    if rival.is_empty():
        return 0
    var d: int = max(1, day)
    var base: float = max(0.0, float(rival.get("daily_base", 0)))
    var growth := float(rival.get("daily_growth", 0))
    var modifiers = rival.get("region_modifier", {})
    var modifier := 1.0
    if modifiers is Dictionary:
        modifier = float((modifiers as Dictionary).get(region_id, 1.0))
    if modifier <= 0.0:
        modifier = 1.0
    return max(0, int(round((base + growth * float(d - 1)) * modifier)))


static func _recompute(market: Dictionary) -> void:
    var history: Array = market.get("history", [])
    var window: Array = history.slice(max(0, history.size() - 7))
    var player7 := 0
    var rival7 := 0
    for entry in window:
        if entry is Dictionary:
            player7 += max(0, int((entry as Dictionary).get("revenue", 0)))
            rival7 += max(0, int((entry as Dictionary).get("rival", 0)))
    market["player7"] = player7
    market["rival7"] = rival7
    var total := player7 + rival7
    market["share"] = 0 if total <= 0 else clampi(int(round(float(player7) * 100.0 / float(total))), 0, 100)
    market["best"] = max(int(market.get("best", 0)), int(market["share"]))


static func record_market_day(state, rivals: Array) -> Dictionary:
    var market := ensure_market(state)
    var rival := rival_config(rivals)
    if rival.is_empty():
        return market

    var day: int = max(1, int(state.day))
    var history: Array = market["history"]
    for entry in history:
        if entry is Dictionary and int((entry as Dictionary).get("day", -1)) == day:
            return market

    var region_id := String(state.region.get("current", "region_luoxia"))
    history.append({
        "day": day,
        "revenue": max(0, int(state.today.get("revenue", 0))),
        "rival": rival_daily_revenue(rival, day, region_id),
    })
    if history.size() > 60:
        history = history.slice(history.size() - 60)
    market["history"] = history
    _recompute(market)
    return market


static func _milestones(rival: Dictionary) -> Array:
    var raw = rival.get("milestones", [40, 60, 80])
    var result: Array = []
    if raw is Array:
        for value in raw:
            var milestone := clampi(int(value), 0, 100)
            if not result.has(milestone):
                result.append(milestone)
    if result.is_empty():
        result = [40, 60, 80]
    result.sort()
    return result


static func summary(state, rivals: Array) -> Dictionary:
    var market := ensure_market(state)
    var rival := rival_config(rivals)
    var history: Array = market["history"]
    var window: Array = history.slice(max(0, history.size() - 7))
    var entries: Array = []
    for entry in window:
        if entry is Dictionary:
            entries.append((entry as Dictionary).duplicate(true))
    return {
        "name": String(rival.get("name", "万通商会")),
        "days": entries.size(),
        "player7": int(market.get("player7", 0)),
        "rival7": int(market.get("rival7", 0)),
        "share": int(market.get("share", 0)),
        "best": int(market.get("best", 0)),
        "milestones": _milestones(rival),
        "history": entries,
    }
