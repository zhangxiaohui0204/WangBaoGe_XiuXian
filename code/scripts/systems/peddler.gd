class_name Peddler
extends RefCounted
## 行商：兜售 / 砍价 / 以物易物 / 赝品与赃物。
## 行商实例只存在于当天；不写入存档（与 Web 一致）。


static func roll(state, peddlers: Array, goods_list: Array, shop_levels: Array) -> Dictionary:
    if peddlers.is_empty():
        return {}
    var info := Economy.level_info(state, shop_levels)
    var chance := float(info.get("peddler_chance", 0.0))
    var rng := Rules.rng_for("peddler|%d|%d" % [int(state.day), int(state.seed_value)])
    if rng.randf() >= chance:
        return {}

    var pool: Array = []
    var total_weight := 0.0
    for peddler in peddlers:
        if not (peddler is Dictionary):
            continue
        if int((peddler as Dictionary).get("min_shop_level", 1)) <= int(state.shop_level):
            pool.append(peddler)
            total_weight += max(1.0, float((peddler as Dictionary).get("weight", 1)))
    if pool.is_empty():
        return {}

    var roll_value := rng.randf() * total_weight
    var template: Dictionary = pool[pool.size() - 1]
    for candidate in pool:
        roll_value -= max(1.0, float((candidate as Dictionary).get("weight", 1)))
        if roll_value <= 0.0:
            template = candidate
            break

    var available: Array = []
    for goods_id in template.get("goods_pool", []):
        var goods: Dictionary = Data.get_goods(String(goods_id))
        if goods.is_empty():
            continue
        if Economy.is_unlocked(goods, int(state.shop_level)):
            available.append(goods)
    if available.is_empty():
        return {}

    var count: int = min(available.size(), 1 + int(floor(rng.randf() * 2.0)))
    var used: Dictionary = {}
    var items: Array = []
    for i in count:
        var goods: Dictionary = available[int(floor(rng.randf() * float(available.size())))]
        var goods_id := String(goods.get("id", ""))
        if used.has(goods_id):
            continue
        used[goods_id] = true

        var price_range = template.get("retail_price_ratio", [0.6, 0.9])
        var low := 0.6
        var high := 0.9
        if price_range is Array and (price_range as Array).size() >= 2:
            low = float((price_range as Array)[0])
            high = float((price_range as Array)[1])
        var price: int = max(1, int(round(float(goods.get("base_price", 10)) * (low + rng.randf() * (high - low)))))

        var roll_auth := rng.randf()
        var fake_chance := float(template.get("fake_chance", 0.0))
        var stolen_chance := float(template.get("stolen_chance", 0.0))
        var authenticity := "genuine"
        if roll_auth < fake_chance:
            authenticity = "fake"
        elif roll_auth < fake_chance + stolen_chance:
            authenticity = "stolen"

        items.append({
            "goodsId": goods_id,
            "price": price,
            "authenticity": authenticity,
            "haggleTried": false,
        })

    if items.is_empty():
        return {}

    return {
        "id": String(template.get("id", "")),
        "name": String(template.get("name", "行商")),
        "greet": String(template.get("greet_line", "")),
        "hint": String(template.get("hint_line", "")),
        "barter": bool(template.get("barter", true)),
        "items": items,
        "uid": "%d-peddler" % int(state.day),
    }


static func _add_stock(state, goods_id: String, count: int = 1) -> void:
    state.inventory[goods_id] = int(state.stock_of(goods_id)) + count


static func buy(state, peddler: Dictionary, index: int) -> Dictionary:
    var items: Array = peddler.get("items", [])
    if index < 0 or index >= items.size():
        return {"ok": false, "reason": "这件货已经不在了。"}
    var item: Dictionary = items[index]
    var price := int(item.get("price", 0))
    if int(state.money) < price:
        return {"ok": false, "reason": "灵石不够，需 %d" % price}

    state.money -= price
    _add_stock(state, String(item.get("goodsId", "")), 1)
    _mark_risk(state, item)
    items.remove_at(index)
    peddler["items"] = items
    return {"ok": true, "price": price, "authenticity": String(item.get("authenticity", "genuine"))}


static func haggle(state, peddler: Dictionary, index: int) -> Dictionary:
    var items: Array = peddler.get("items", [])
    if index < 0 or index >= items.size():
        return {"ok": false, "reason": "这件货已经不在了。"}
    var item: Dictionary = items[index]
    if bool(item.get("haggleTried", false)):
        return {"ok": false, "refused": true, "offer": 0, "reason": "他已经不肯再松口了。"}
    item["haggleTried"] = true

    var offer: int = max(1, int(round(float(item.get("price", 1)) * float(Rules.RULES["haggleRatio"]))))
    var rng := Rules.rng_for("haggle|%s|%d|%d" % [String(peddler.get("uid", "")), index, int(state.seed_value)])
    if rng.randf() >= float(Rules.RULES["haggleSuccess"]):
        return {"ok": false, "refused": true, "offer": offer}
    if int(state.money) < offer:
        return {"ok": false, "reason": "灵石不够，需 %d" % offer}

    state.money -= offer
    _add_stock(state, String(item.get("goodsId", "")), 1)
    _mark_risk(state, item)
    items.remove_at(index)
    peddler["items"] = items
    return {"ok": true, "price": offer, "authenticity": String(item.get("authenticity", "genuine"))}


static func evaluate_barter(state, goods_list: Array, player_goods_id: String, peddler_item: Dictionary) -> Dictionary:
    var goods: Dictionary = Data.get_goods(player_goods_id)
    if goods.is_empty():
        return {"ok": false, "reason": "没有这件货。"}
    if int(state.stock_of(player_goods_id)) <= 0:
        return {"ok": false, "reason": "库存里没有这件货。"}
    if peddler_item.is_empty():
        return {"ok": false, "reason": "对方已经收摊。"}

    var mine := Economy.market_price(player_goods_id, int(state.day), int(state.seed_value))
    var theirs := int(peddler_item.get("price", 0))
    if float(mine) >= float(theirs) * float(Rules.RULES["peddlerBarterFloor"]):
        return {"ok": true, "needMoney": 0, "mine": mine, "theirs": theirs}
    var gap: int = max(0, int(round(float(theirs) - float(mine))))
    if int(state.money) >= gap:
        return {"ok": true, "needMoney": gap, "mine": mine, "theirs": theirs}
    return {"ok": false, "reason": "还得补 %d 灵石，你不够。" % gap, "mine": mine, "theirs": theirs}


static func apply_barter(state, peddler: Dictionary, index: int, player_goods_id: String, goods_list: Array) -> Dictionary:
    var items: Array = peddler.get("items", [])
    if index < 0 or index >= items.size():
        return {"ok": false, "reason": "对方已经收摊。"}
    var item: Dictionary = items[index]
    var check := evaluate_barter(state, goods_list, player_goods_id, item)
    if not bool(check.get("ok", false)):
        return check

    var need_money := int(check.get("needMoney", 0))
    if need_money > 0:
        state.money -= need_money
    state.inventory[player_goods_id] = max(0, int(state.stock_of(player_goods_id)) - 1)
    _add_stock(state, String(item.get("goodsId", "")), 1)
    _mark_risk(state, item)
    items.remove_at(index)
    peddler["items"] = items
    return {"ok": true, "needMoney": need_money}


static func _mark_risk(state, item: Dictionary) -> void:
    var authenticity := String(item.get("authenticity", "genuine"))
    var goods_id := String(item.get("goodsId", ""))
    if authenticity == "fake":
        state.suspect[goods_id] = int(state.suspect.get(goods_id, 0)) + 1
    elif authenticity == "stolen":
        state.stolen_heat = max(int(state.stolen_heat), int(Rules.RULES["stolenHeatDays"]))