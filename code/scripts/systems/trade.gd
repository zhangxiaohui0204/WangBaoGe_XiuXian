class_name Trade
extends RefCounted
## 议价判定：顾客心里的价 = 基础价 × 身份偏好 × 急迫度 × 声望修正 × 情绪修正。
## 只有玩家（天机算盘）看得到真实价值，这就是 M0 的核心博弈。

const ACCEPT_BAND := 1.02
const COUNTER_BAND := 1.45
# 还价 = 心理价 × 0.80：报高就要挨两成折价，最优点是「报在真实价值附近」
const COUNTER_DISCOUNT := 0.8


static func value_to(customer: Dictionary, goods_id: String, reputation: int) -> float:
    var item: Dictionary = Data.get_goods(goods_id)
    var base := float(item.get("base_price", 10))
    var category := String(item.get("category", ""))

    var mults = customer.get("mult", {})
    var mult := 0.8
    if mults is Dictionary:
        mult = float(mults.get(category, 0.8))

    var urgency := float(customer.get("urgency", 0.4))

    var rep_bonus := float(reputation) / 400.0
    if rep_bonus > 0.25:
        rep_bonus = 0.25
    if rep_bonus < -0.1:
        rep_bonus = -0.1

    var annoyed_factor := 1.0 - 0.06 * float(customer.get("annoyed", 0))
    if annoyed_factor < 0.6:
        annoyed_factor = 0.6

    var raw := base * mult * (1.0 + urgency * 0.25) * (1.0 + rep_bonus) * annoyed_factor

    # 心理价不超过顾客预算（与 Web 版一致）
    var budget := _num(customer.get("budget", 0), 0.0)
    if budget > 0.0 and raw > budget:
        raw = budget
    return raw


static func _num(value, fallback: float) -> float:
    if value is float:
        return value
    if value is int:
        return float(value)
    return fallback


static func wants(customer: Dictionary, goods_id: String) -> bool:
    var item: Dictionary = Data.get_goods(goods_id)
    var category := String(item.get("category", ""))
    var wanted = customer.get("want_categories", [])
    if not (wanted is Array):
        return false
    return wanted.has(category)


static func evaluate(customer: Dictionary, goods_id: String, price: int, reputation: int, state = null) -> Dictionary:
    if not wants(customer, goods_id):
        return {"result": "not_needed", "counter": 0, "mood": "confused", "value": 0.0}

    var value := value_to(customer, goods_id, reputation)
    var base_value := value
    if base_value < 1.0:
        base_value = 1.0
    var ratio := float(price) / base_value
    var patience_left := int(customer.get("patience_left", 1))

    if ratio <= ACCEPT_BAND:
        return {"result": "accept", "counter": 0, "mood": "happy", "value": value}

    # 议价悟性放宽还价阈值（M14-2）。
    var counter_band := COUNTER_BAND + _bargain_bonus(state)
    if ratio <= counter_band and patience_left > 1:
        var counter := int(round(value * COUNTER_DISCOUNT))
        if counter < 1:
            counter = 1
        return {"result": "counter", "counter": counter, "mood": "thinking", "value": value}

    return {"result": "reject", "counter": 0, "mood": "angry", "value": value}


## 议价悟性带来的阈值加成；未传 state 时为 0（向后兼容）。
static func _bargain_bonus(state) -> float:
    if state == null:
        return 0.0
    return InsightSystem.bonus(state, Data.insights, "counter_bonus")


# ────────────────────────── 多件篮子 ──────────────────────────

static func basket_value(customer: Dictionary, items: Array, reputation: int) -> float:
    var total := 0.0
    for item in items:
        if not (item is Dictionary):
            continue
        var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
        if goods.is_empty():
            continue
        total += value_to(customer, String(item.get("id", "")), reputation)
    var budget := _num(customer.get("budget", 0), 0.0)
    if budget > 0.0 and total > budget:
        total = budget
    return total


static func basket_total_at_market(items: Array, day: int, seed_value: int) -> int:
    var total := 0
    for item in items:
        if not (item is Dictionary):
            continue
        total += Economy.market_price(String(item.get("id", "")), day, seed_value)
    return total


static func evaluate_basket(customer: Dictionary, items: Array, total_price: int, reputation: int, state = null) -> Dictionary:
    if items.is_empty():
        return {"result": "empty", "counter": 0, "mood": "confused", "value": 0.0}

    for item in items:
        if not (item is Dictionary):
            return {"result": "not_needed", "counter": 0, "mood": "confused", "value": 0.0}
        if not wants(customer, String(item.get("id", ""))):
            return {"result": "not_needed", "counter": 0, "mood": "confused", "value": 0.0}

    var budget := int(_num(customer.get("budget", 0), 0.0))
    var cost_sum := 0
    for item in items:
        var goods: Dictionary = Data.get_goods(String(item.get("id", "")))
        cost_sum += int(goods.get("cost", 0))
    if budget > 0 and cost_sum > budget:
        return {"result": "cannot_afford", "counter": 0, "mood": "ashamed", "value": 0.0}

    var value := basket_value(customer, items, reputation)
    var base_value := value
    if base_value < 1.0:
        base_value = 1.0
    var ratio := float(max(0, total_price)) / base_value
    var patience_left := int(customer.get("patience_left", 1))

    if ratio <= ACCEPT_BAND:
        return {"result": "accept", "counter": 0, "mood": "happy", "value": value}

    # 议价悟性放宽还价阈值（M14-2）。
    var counter_band := COUNTER_BAND + _bargain_bonus(state)
    if ratio <= counter_band and patience_left > 1:
        var counter := int(round(value * COUNTER_DISCOUNT))
        if counter < 1:
            counter = 1
        return {"result": "counter", "counter": counter, "mood": "thinking", "value": value}

    return {"result": "reject", "counter": 0, "mood": "angry", "value": value}