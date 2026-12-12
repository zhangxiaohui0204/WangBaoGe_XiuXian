class_name Sect
extends RefCounted
## 宗门：归属、月度税赋、欠税、修为豁免、七折供货、改投。


static func info(state, sects: Array) -> Dictionary:
    var sect: Dictionary = state.sect
    for item in sects:
        if item is Dictionary and String(item.get("id", "")) == String(sect.get("id", "")):
            return item
    if not sects.is_empty() and sects[0] is Dictionary:
        return sects[0]
    return {
        "id": "sect_taixu", "name": "太虚宗", "tax_rate": 0.05, "base_tax": 100,
        "exempt_realm_index": 11, "support_realm_index": 12,
        "support_goods": [], "protect": 0.0,
    }


static func support_locked(state) -> bool:
    return int(state.sect.get("debtMonths", 0)) >= 2


static func tax_preview(state, sects: Array) -> Dictionary:
    var sect: Dictionary = state.sect
    var sect_def := info(state, sects)
    var exempt: bool = int(state.realm_index) >= int(sect_def.get("exempt_realm_index", 99))
    var base: int = max(0, int(sect_def.get("base_tax", 0))) + int(state.shop_level) * 100
    var revenue: int = int(sect.get("monthRevenue", 0)) + max(0, int(state.today.get("revenue", 0)))
    var tax := 0
    if not exempt:
        tax = max(base, int(floor(float(revenue) * float(sect_def.get("tax_rate", 0.0)))))
    return {
        "sect": sect_def,
        "exempt": exempt,
        "base": base,
        "revenue": revenue,
        "tax": tax,
        "due": tax + int(sect.get("debt", 0)),
        "debt": int(sect.get("debt", 0)),
        "daysLeft": max(0, int(sect.get("nextTaxDay", 30)) - int(state.day)),
        "supportLocked": support_locked(state),
        "supportOffer": sect.get("supportOffer", null),
    }


static func refresh_support(state, goods_list: Array, sects: Array) -> Dictionary:
    var sect: Dictionary = state.sect
    var sect_def := info(state, sects)
    if int(state.realm_index) < int(sect_def.get("support_realm_index", 99)) or support_locked(state):
        sect["supportOffer"] = null
        return {}
    var pool: Array = []
    for goods_id in sect_def.get("support_goods", []):
        var goods := Data.get_goods(String(goods_id))
        if not goods.is_empty() and Economy.faction_allows(goods, Economy.faction_id_of(state)):
            pool.append(String(goods_id))
    if pool.is_empty():
        sect["supportOffer"] = null
        return {}
    var rng := Rules.rng_for("sect_support|%d|%d" % [int(state.day), int(state.seed_value)])
    var goods_id: String = pool[int(floor(rng.randf() * float(pool.size())))]
    var goods := Data.get_goods(goods_id)
    var price: int = max(1, int(round(float(goods.get("base_price", 1)) * float(Rules.RULES["sectSupportDiscount"]))))
    sect["supportOffer"] = {"goodsId": goods_id, "price": price}
    return sect["supportOffer"]


## 日结结算：累计月营收；满 30 天缴税；修为达标豁免；付不起转欠税
static func settle_tax(state, goods_list: Array, sects: Array) -> Dictionary:
    var result := {
        "tax": 0, "taxPaid": 0, "taxDebt": 0, "taxExempt": false, "supportOffer": false,
    }
    if sects.is_empty():
        return result
    var sect: Dictionary = state.sect
    sect["monthRevenue"] = max(0, int(sect.get("monthRevenue", 0))) + max(0, int(state.today.get("revenue", 0)))
    if int(state.day) < int(sect.get("nextTaxDay", 30)):
        return result

    var sect_def := info(state, sects)
    var exempt: bool = int(state.realm_index) >= int(sect_def.get("exempt_realm_index", 99))
    if exempt:
        sect["debt"] = 0
        sect["debtMonths"] = 0
        sect["favor"] = clampi(int(sect.get("favor", 0)) + 5, 0, 100)
        result["taxExempt"] = true
    else:
        var tax_modifier: float = max(0.1, float(state.region.get("taxModifier", 1.0)))
        var base: float = float(max(0, int(sect_def.get("base_tax", 0))) + int(state.shop_level) * 100) * tax_modifier
        var tax: int = int(max(base, floor(float(sect.get("monthRevenue", 0)) * float(sect_def.get("tax_rate", 0.0)) * tax_modifier)))
        var total_due := tax + int(sect.get("debt", 0))
        var paid: int = min(int(state.money), total_due)
        state.money -= paid
        var remaining: int = max(0, total_due - paid)
        result["tax"] = total_due
        result["taxPaid"] = paid
        result["taxDebt"] = remaining
        state.totals["tax"] = int(state.totals.get("tax", 0)) + paid

        if remaining <= 0:
            sect["debt"] = 0
            sect["debtMonths"] = 0
            sect["favor"] = clampi(int(sect.get("favor", 0)) + 5, 0, 100)
        else:
            sect["debt"] = remaining
            sect["debtMonths"] = int(sect.get("debtMonths", 0)) + 1
            sect["favor"] = clampi(int(sect.get("favor", 0)) - 20, 0, 100)
            state.reputation = clampi(int(state.reputation) - 5, -100, 100)

    sect["monthRevenue"] = 0
    sect["nextTaxDay"] = int(sect.get("nextTaxDay", 30)) + 30
    result["supportOffer"] = not refresh_support(state, goods_list, sects).is_empty()
    EventBus.sect_changed.emit(sect)
    return result


static func switch_sect(state, sect_id: String, sects: Array) -> Dictionary:
    var sect: Dictionary = state.sect
    var target: Dictionary = {}
    for item in sects:
        if item is Dictionary and String(item.get("id", "")) == sect_id:
            target = item
            break
    if target.is_empty():
        return {"ok": false, "reason": "没有这个宗门"}
    if bool(sect.get("switched", false)):
        return {"ok": false, "reason": "只能改投一次"}
    if int(state.shop_level) < 2:
        return {"ok": false, "reason": "需铺子 Lv.2"}
    if String(target.get("id", "")) == String(sect.get("id", "")):
        return {"ok": false, "reason": "已经是本宗"}

    var cost := int(Rules.RULES["sectSwitchCost"])
    if int(state.money) < cost:
        return {"ok": false, "reason": "灵石不足，需 %d" % cost}
    state.money -= cost
    sect["id"] = String(target.get("id", ""))
    sect["favor"] = 0
    sect["debt"] = 0
    sect["debtMonths"] = 0
    sect["nextTaxDay"] = int(state.day) + 30
    sect["monthRevenue"] = 0
    sect["switched"] = true
    sect["supportOffer"] = null
    EventBus.sect_changed.emit(sect)
    return {"ok": true, "sect": target, "cost": cost}


static func buy_support(state, goods_list: Array, shop_levels: Array, sects: Array) -> Dictionary:
    var sect: Dictionary = state.sect
    var offer = sect.get("supportOffer", null)
    if not (offer is Dictionary) or String(offer.get("goodsId", "")) == "":
        return {"ok": false, "reason": "暂无宗门供货"}
    if support_locked(state):
        return {"ok": false, "reason": "欠税未清，宗门支持已停"}
    var goods_id := String(offer.get("goodsId", ""))
    var goods := Data.get_goods(goods_id)
    if goods.is_empty():
        return {"ok": false, "reason": "供货已下架"}
    if int(state.stock_of(goods_id)) >= Economy.cap_for(state, shop_levels):
        return {"ok": false, "reason": "库存已满"}
    var price := int(offer.get("price", 0))
    if int(state.money) < price:
        return {"ok": false, "reason": "灵石不足，需 %d" % price}
    state.money -= price
    state.add_stock(goods_id, 1)
    sect["favor"] = clampi(int(sect.get("favor", 0)) + 2, 0, 100)
    sect["supportOffer"] = null
    EventBus.sect_changed.emit(sect)
    return {"ok": true, "goods": goods, "price": price}


static func pay_debt(state) -> Dictionary:
    var sect: Dictionary = state.sect
    var debt := int(sect.get("debt", 0))
    if debt <= 0:
        return {"ok": false, "reason": "没有欠税"}
    var paid: int = min(int(state.money), debt)
    state.money -= paid
    sect["debt"] = debt - paid
    if int(sect.get("debt", 0)) <= 0:
        sect["debt"] = 0
        sect["debtMonths"] = 0
        sect["favor"] = clampi(int(sect.get("favor", 0)) + 2, 0, 100)
    EventBus.sect_changed.emit(sect)
    return {"ok": true, "paid": paid, "debt": int(sect.get("debt", 0))}