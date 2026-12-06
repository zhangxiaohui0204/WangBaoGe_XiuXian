class_name Economy
extends RefCounted
## 行情与经营规则：基础价 × 灵气潮汐 × 当日浮动；
## 店铺等级、库存上限、补货与升级。纯函数，按日期定种，同存档同一天结果一致。


static func tide_factor(day: int, seed_value: int) -> float:
    var rng := Rules.rng_for("tide|%d|%d" % [day, seed_value])
    var phase := float(day % 7) / 7.0 * TAU
    var factor := 1.0 + sin(phase) * float(Rules.RULES["tideAmplitude"]) \
        + (rng.randf() - 0.5) * float(Rules.RULES["tideJitter"])
    return factor


static func market_price(goods_id: String, day: int, seed_value: int) -> int:
    var item: Dictionary = Data.get_goods(goods_id)
    var base := float(item.get("base_price", 10))
    var rng := Rules.rng_for("price|%s|%d|%d" % [goods_id, day, seed_value])
    var daily := float(Rules.RULES["priceJitterMin"]) \
        + rng.randf() * float(Rules.RULES["priceJitterRange"])
    var price := int(round(base * tide_factor(day, seed_value) * daily))
    if price < 1:
        price = 1
    return price


static func level_info(state, shop_levels: Array) -> Dictionary:
    for item in shop_levels:
        if item is Dictionary and int(item.get("level", 0)) == int(state.shop_level):
            return item
    if not shop_levels.is_empty() and shop_levels[0] is Dictionary:
        return shop_levels[0]
    return {
        "level": 1, "name": "破铺", "cost": 0, "cultivation": 0,
        "customers_per_day": 3, "stock_cap": 3, "employee_slots": 1,
        "budget_scale": 1.0, "peddler_chance": 0.12,
    }


static func next_level_info(state, shop_levels: Array) -> Dictionary:
    for item in shop_levels:
        if item is Dictionary and int(item.get("level", 0)) == int(state.shop_level) + 1:
            return item
    return {}


static func cap_for(state, shop_levels: Array) -> int:
    var info := level_info(state, shop_levels)
    return max(1, int(info.get("stock_cap", 3)))


static func is_unlocked(goods: Dictionary, shop_level: int) -> bool:
    return int(goods.get("unlock_level", 1)) <= shop_level