class_name Economy
extends RefCounted
## 行情计算：基础价 × 灵气潮汐 × 当日浮动。纯函数、按日期定种，
## 保证同一天同一存档的价格可复现（GDD §7.6）。


static func tide_factor(day: int, seed_value: int) -> float:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("tide|%d|%d" % [day, seed_value])
    var phase := float(day % 7) / 7.0 * TAU
    var factor := 1.0 + sin(phase) * 0.12 + rng.randf_range(-0.02, 0.02)
    return factor


static func market_price(goods_id: String, day: int, seed_value: int) -> int:
    var base := int(Data.get_goods(goods_id).get("base_price", 10))
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("price|%s|%d|%d" % [goods_id, day, seed_value])
    var daily := rng.randf_range(0.92, 1.08)
    var price := int(round(float(base) * tide_factor(day, seed_value) * daily))
    if price < 1:
        price = 1
    return price