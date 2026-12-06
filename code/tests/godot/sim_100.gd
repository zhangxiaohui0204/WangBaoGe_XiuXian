extends Node
## Godot 100 天经营模拟（G1：单件交易 + 自动补货 + 店铺升级）。
## 仅用于平衡观察，不做断言。
## 运行：
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/sim_100.tscn

func _ready() -> void:
    GameState.new_game(777)
    var deals := 0
    var walked := 0
    var upgrades: Array = []

    for day_index in 100:
        var queue := CustomerAI.build_queue(
            GameState.day, GameState.seed_value, GameState.shop_level, Data.shop_levels,
        )
        for raw_guest in queue:
            if not (raw_guest is Dictionary):
                continue
            var guest: Dictionary = raw_guest
            var candidates: Array = []
            for goods_id in Data.goods_ids():
                var key := String(goods_id)
                var item: Dictionary = Data.get_goods(key)
                if not Economy.is_unlocked(item, GameState.shop_level):
                    continue
                if GameState.stock_of(key) <= 0:
                    continue
                if not Trade.wants(guest, key):
                    continue
                var price := Economy.market_price(key, GameState.day, GameState.seed_value)
                var budget := int(guest.get("budget", 0))
                if budget > 0 and price > budget:
                    continue
                candidates.append({"id": key, "base": int(item.get("base_price", 0)), "price": price})
            if candidates.is_empty():
                continue
            candidates.sort_custom(func(a, b): return int(a.get("base", 0)) > int(b.get("base", 0)))
            var pick: Dictionary = candidates[0]
            var result := Trade.evaluate(guest, String(pick["id"]), int(pick["price"]), GameState.reputation)
            var outcome := String(result.get("result", "reject"))
            if outcome == "accept":
                GameState.record_deal(String(pick["id"]), int(pick["price"]))
                deals += 1
            elif outcome == "counter":
                GameState.record_deal(String(pick["id"]), int(result.get("counter", 0)))
                deals += 1
            else:
                walked += 1

        GameState.end_day()
        while true:
            var up := Economy.upgrade_shop(GameState, Data.goods.values(), Data.shop_levels)
            if not bool(up.get("ok", false)):
                break
            upgrades.append([GameState.day, GameState.shop_level])

    var summary := {
        "day": GameState.day,
        "money": GameState.money,
        "level": GameState.shop_level,
        "realm": GameState.realm_name(),
        "cultivation": GameState.cultivation,
        "deals": deals,
        "walked": walked,
        "revenue": GameState.totals.get("revenue", 0),
        "cost": GameState.totals.get("cost", 0),
        "restock": GameState.totals.get("restock", 0),
        "upgrades": upgrades,
    }
    print("GODOT SIM 100D: ", summary)
    get_tree().quit(0)