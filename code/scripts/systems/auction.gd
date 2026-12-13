class_name Auction
extends RefCounted
## 月度拍卖 / 宗门委托 / 寄卖托管。


static func _pick_weighted_unique(pool: Array, count: int, rng: GameRng) -> Array:
    var picks: Array = []
    var used: Dictionary = {}
    for i in count:
        var available: Array = []
        for item in pool:
            if item is Dictionary and not used.has(String(item.get("id", ""))):
                available.append(item)
        if available.is_empty():
            break
        var total := 0.0
        for item in available:
            total += max(1.0, float(item.get("weight", 1)))
        var roll := rng.randf() * total
        var picked: Dictionary = available[available.size() - 1]
        for item in available:
            roll -= max(1.0, float(item.get("weight", 1)))
            if roll <= 0.0:
                picked = item
                break
        used[String(picked.get("id", ""))] = true
        picks.append(picked)
    return picks


static func refresh_auctions(state, auction_pool: Array, goods_list: Array, shop_levels: Array) -> Array:
    if int(state.shop_level) < int(Rules.RULES["auctionUnlockLevel"]):
        state.auction["lots"] = []
        return []
    if int(state.day) < int(state.auction.get("nextDay", 30)):
        return state.auction.get("lots", [])

    var pool: Array = []
    for item in auction_pool:
        if not (item is Dictionary):
            continue
        if int(item.get("min_shop_level", 1)) > int(state.shop_level):
            continue
        if not Economy.is_available(state, Data.get_goods(String(item.get("goodsId", "")))):
            continue
        pool.append(item)
    var rng := Rules.rng_for("auction|%d|%d" % [int(state.day), int(state.seed_value)])
    var picks := _pick_weighted_unique(pool, int(Rules.RULES["auctionLots"]), rng)
    var lots: Array = []
    for index in picks.size():
        var pick: Dictionary = picks[index]
        var goods_id := String(pick.get("goodsId", ""))
        var base_price := Economy.market_price(goods_id, int(state.day), int(state.seed_value))
        var start_price: int = max(1, int(round(float(base_price) * float(Rules.RULES["auctionStartFactor"]))))
        var rival_cap: int = int(round(float(base_price) * (
            float(Rules.RULES["auctionRivalMin"]) + rng.randf() * float(Rules.RULES["auctionRivalRange"])
        )))
        lots.append({
            "uid": "lot-%d-%d" % [int(state.day), index],
            "goodsId": goods_id,
            "startPrice": start_price,
            "currentBid": start_price,
            "rivalCap": rival_cap,
            "roundsLeft": 3,
            "status": "open",
            "winner": "",
            "total": 0,
        })
    state.auction["lots"] = lots
    state.auction["nextDay"] = int(state.day) + int(Rules.RULES["auctionInterval"])
    EventBus.auction_changed.emit(state.auction)
    return lots


static func bid(state, index: int, goods_list: Array, shop_levels: Array) -> Dictionary:
    var lots: Array = state.auction.get("lots", [])
    if index < 0 or index >= lots.size():
        return {"ok": false, "reason": "这件拍品已经结束"}
    var lot: Dictionary = lots[index]
    if String(lot.get("status", "")) != "open":
        return {"ok": false, "reason": "这件拍品已经结束"}

    var current_bid := int(lot.get("currentBid", 1))
    var bid_value: int = max(current_bid + 1, int(round(float(current_bid) * (1.0 + float(Rules.RULES["auctionBidStep"])))))
    var total: int = int(round(float(bid_value) * (1.0 + float(Rules.RULES["auctionBuyerPremium"]))))
    if int(state.money) < total:
        return {"ok": false, "reason": "灵石不足，需 %d" % total}

    if bid_value > int(lot.get("rivalCap", 0)):
        var cap := Economy.cap_for(state, shop_levels)
        var goods_id := String(lot.get("goodsId", ""))
        if int(state.stock_of(goods_id)) >= cap:
            return {"ok": false, "reason": "库存已满，吃不下这件拍品"}
        state.money -= total
        state.totals["auctionSpend"] = int(state.totals.get("auctionSpend", 0)) + total
        state.totals["auctionWins"] = int(state.totals.get("auctionWins", 0)) + 1
        state.add_stock(goods_id, 1)
        lot["currentBid"] = bid_value
        lot["total"] = total
        lot["status"] = "won"
        lot["winner"] = "player"
        EventBus.auction_changed.emit(state.auction)
        return {"ok": true, "won": true, "bid": bid_value, "total": total}

    lot["currentBid"] = bid_value
    lot["roundsLeft"] = max(0, int(lot.get("roundsLeft", 0)) - 1)
    lot["winner"] = "npc"
    if int(lot.get("roundsLeft", 0)) <= 0:
        lot["status"] = "lost"
        EventBus.auction_changed.emit(state.auction)
        return {"ok": true, "won": false, "bid": bid_value, "total": 0}
    EventBus.auction_changed.emit(state.auction)
    return {"ok": true, "won": false, "bid": bid_value, "total": 0, "roundsLeft": int(lot.get("roundsLeft", 0))}


static func refresh_commissions(state, templates: Array, shop_levels: Array) -> Array:
    if int(state.day) < int(state.commissions.get("nextDay", 30)):
        return state.commissions.get("available", [])
    var pool: Array = []
    for item in templates:
        if not (item is Dictionary):
            continue
        if int(item.get("min_shop_level", 1)) > int(state.shop_level):
            continue
        var need: Dictionary = item.get("need", {})
        var available := true
        for goods_id in need.keys():
            if not Economy.is_available(state, Data.get_goods(String(goods_id))):
                available = false
                break
        if available:
            pool.append(item)
    var rng := Rules.rng_for("commission|%d|%d" % [int(state.day), int(state.seed_value)])
    var picks := _pick_weighted_unique(pool, int(Rules.RULES["commissionOffers"]), rng)
    var offers: Array = []
    for index in picks.size():
        var template: Dictionary = picks[index]
        offers.append({
            "uid": "comm-%d-%d" % [int(state.day), index],
            "commissionId": String(template.get("id", "")),
            "title": String(template.get("title", "")),
            "need": (template.get("need", {}) as Dictionary).duplicate(true),
            "daysLeft": max(1, int(template.get("days", 7))),
            "reward": max(0, int(template.get("reward", 0))),
            "favor": max(0, int(template.get("favor", 0))),
            "penaltyFavor": max(0, int(template.get("penalty_favor", 0))),
            "penaltyRep": max(0, int(template.get("penalty_rep", 0))),
            "status": "open",
        })
    state.commissions["available"] = offers
    state.commissions["nextDay"] = int(state.day) + int(Rules.RULES["commissionInterval"])
    return offers


static func accept_commission(state, uid: String) -> Dictionary:
    var available: Array = state.commissions.get("available", [])
    var offer: Dictionary = {}
    var remaining: Array = []
    for item in available:
        if item is Dictionary and String(item.get("uid", "")) == uid and offer.is_empty():
            offer = item
            continue
        remaining.append(item)
    if offer.is_empty():
        return {"ok": false, "reason": "没有这个委托"}
    offer["status"] = "active"
    state.commissions["available"] = remaining
    var active: Array = state.commissions.get("active", [])
    active.append(offer)
    state.commissions["active"] = active
    return {"ok": true, "commission": offer}


static func deliver_commission(state, uid: String, goods_list: Array, sects: Array) -> Dictionary:
    var active: Array = state.commissions.get("active", [])
    var commission: Dictionary = {}
    for item in active:
        if item is Dictionary and String(item.get("uid", "")) == uid:
            commission = item
            break
    if commission.is_empty():
        return {"ok": false, "reason": "没有这个进行中的委托"}

    var need: Dictionary = commission.get("need", {})
    for goods_id in need.keys():
        if int(state.stock_of(String(goods_id))) < int(need[goods_id]):
            var goods := Data.get_goods(String(goods_id))
            return {"ok": false, "reason": "货物不足：%s" % String(goods.get("name", goods_id))}
    for goods_id in need.keys():
        state.inventory[String(goods_id)] = max(0, int(state.stock_of(String(goods_id))) - int(need[goods_id]))
    var reward := int(commission.get("reward", 0))
    state.money += reward
    state.totals["commissionReward"] = int(state.totals.get("commissionReward", 0)) + reward
    var sect: Dictionary = state.sect
    sect["favor"] = clampi(int(sect.get("favor", 0)) + int(commission.get("favor", 0)), 0, 100)

    var remaining: Array = []
    for item in active:
        if item is Dictionary and String(item.get("uid", "")) == uid:
            continue
        remaining.append(item)
    state.commissions["active"] = remaining
    return {"ok": true, "commission": commission}


static func process_commissions(state, sects: Array) -> Array:
    var active: Array = state.commissions.get("active", [])
    var results: Array = []
    var remaining: Array = []
    for item in active:
        if not (item is Dictionary):
            continue
        item["daysLeft"] = max(0, int(item.get("daysLeft", 0)) - 1)
        if int(item.get("daysLeft", 0)) > 0:
            remaining.append(item)
            continue
        var sect: Dictionary = state.sect
        sect["favor"] = clampi(int(sect.get("favor", 0)) - int(item.get("penaltyFavor", 0)), 0, 100)
        state.reputation = clampi(int(state.reputation) - int(item.get("penaltyRep", 0)), -100, 100)
        results.append({
            "ok": false, "title": String(item.get("title", "")),
            "penaltyFavor": int(item.get("penaltyFavor", 0)),
            "penaltyRep": int(item.get("penaltyRep", 0)),
        })
    state.commissions["active"] = remaining
    return results


static func consignment_sale_chance(price: int, market_price_value: int) -> float:
    var ratio := float(max(1, price)) / float(max(1, market_price_value))
    return clamp(
        float(Rules.RULES["consignmentBaseChance"]) - (ratio - 1.0) * float(Rules.RULES["consignmentPricePenalty"]),
        float(Rules.RULES["consignmentMinChance"]),
        float(Rules.RULES["consignmentMaxChance"]),
    )


static func list_consignment(state, goods_id: String, price_factor: float, goods_list: Array) -> Dictionary:
    var entries: Array = state.consignments
    if entries.size() >= int(Rules.RULES["consignmentMax"]):
        return {"ok": false, "reason": "寄卖位已满"}
    var goods := Data.get_goods(goods_id)
    if goods.is_empty():
        return {"ok": false, "reason": "没有这件货"}
    if int(state.stock_of(goods_id)) <= 0:
        return {"ok": false, "reason": "库存里没有这件货"}

    var factor := price_factor if price_factor > 0.0 else 1.0
    var price: int = max(1, int(round(
        float(Economy.market_price(goods_id, int(state.day), int(state.seed_value))) * factor
    )))
    state.inventory[goods_id] = max(0, int(state.stock_of(goods_id)) - 1)
    var entry := {
        "uid": "consign-%d-%d-%d" % [int(state.day), entries.size(), int(state.seed_value)],
        "goodsId": goods_id,
        "price": price,
        "daysLeft": int(Rules.RULES["consignmentDays"]),
    }
    entries.append(entry)
    state.consignments = entries
    return {"ok": true, "consignment": entry}


static func withdraw_consignment(state, uid: String, goods_list: Array, shop_levels: Array) -> Dictionary:
    var entries: Array = state.consignments
    var entry: Dictionary = {}
    for item in entries:
        if item is Dictionary and String(item.get("uid", "")) == uid:
            entry = item
            break
    if entry.is_empty():
        return {"ok": false, "reason": "没有这条寄卖"}
    var goods_id := String(entry.get("goodsId", ""))
    if int(state.stock_of(goods_id)) >= Economy.cap_for(state, shop_levels):
        return {"ok": false, "reason": "库存已满，先腾位置"}
    state.add_stock(goods_id, 1)
    var remaining: Array = []
    for item in entries:
        if item is Dictionary and String(item.get("uid", "")) == uid:
            continue
        remaining.append(item)
    state.consignments = remaining
    return {"ok": true, "consignment": entry}


static func process_consignments(state, goods_list: Array, shop_levels: Array) -> Array:
    var entries: Array = state.consignments
    var results: Array = []
    var remaining: Array = []
    for item in entries:
        if not (item is Dictionary):
            continue
        item["daysLeft"] = max(0, int(item.get("daysLeft", 0)) - 1)
        var goods_id := String(item.get("goodsId", ""))
        var goods := Data.get_goods(goods_id)
        var market_price_value := Economy.market_price(goods_id, int(state.day), int(state.seed_value))
        var chance := consignment_sale_chance(int(item.get("price", 0)), market_price_value)
        var rng := Rules.rng_for("consign|%s|%d|%d" % [
            String(item.get("uid", "")), int(state.day), int(state.seed_value),
        ])
        if rng.randf() < chance:
            var net: int = max(0, int(round(
                float(item.get("price", 0)) * (1.0 - float(Rules.RULES["consignmentCommission"]))
            )))
            state.money += net
            state.totals["consignment"] = int(state.totals.get("consignment", 0)) + net
            results.append({
                "ok": true, "goodsId": goods_id, "name": String(goods.get("name", goods_id)),
                "price": int(item.get("price", 0)), "net": net,
            })
            continue
        if int(item.get("daysLeft", 0)) <= 0:
            state.inventory[goods_id] = int(state.stock_of(goods_id)) + 1
            results.append({
                "ok": false, "goodsId": goods_id, "name": String(goods.get("name", goods_id)),
                "returned": true,
            })
            continue
        remaining.append(item)
    state.consignments = remaining
    return results