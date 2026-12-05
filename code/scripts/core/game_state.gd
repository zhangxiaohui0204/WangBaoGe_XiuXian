extends Node
## 全局游戏状态：日期 / 灵石 / 修为 / 库存 / 统计。
## 所有数值变更都走这里，便于存档与事件广播。

const START_MONEY := 500
const START_REPUTATION := 10
const MEDITATE_GAIN := 12

# 境界门槛为累计修为，约每境 ×1.5~2.5（M0 只到筑基）
# need = 进入该境界所需的累计修为
var REALMS: Array = [
    {"name": "练气一层", "need": 0},
    {"name": "练气二层", "need": 100},
    {"name": "练气三层", "need": 240},
    {"name": "练气四层", "need": 480},
    {"name": "练气五层", "need": 860},
    {"name": "练气六层", "need": 1400},
    {"name": "练气七层", "need": 2100},
    {"name": "练气八层", "need": 3000},
    {"name": "练气九层", "need": 4200},
    {"name": "筑基", "need": 6000},
    {"name": "筑基中期", "need": 12000},
]

var day := 1
var money := START_MONEY
var reputation := START_REPUTATION
var cultivation := 0
var realm_index := 0
var inventory: Dictionary = {}
var rng_seed := 0
var today: Dictionary = {}
var totals: Dictionary = {}


func new_game() -> void:
    day = 1
    money = START_MONEY
    reputation = START_REPUTATION
    cultivation = 0
    realm_index = 0
    rng_seed = int(Time.get_unix_time_from_system())
    inventory = {}
    for goods_id in Data.goods_ids():
        var item: Dictionary = Data.get_goods(goods_id)
        # M1 的等级/补货系统还没移植过来，这里只给一级货品发货
        if int(item.get("unlock_level", 1)) > 1:
            inventory[goods_id] = 0
        else:
            inventory[goods_id] = int(item.get("start_stock", 3))
    _reset_today()
    _reset_totals()


func _reset_today() -> void:
    today = {"revenue": 0, "cost": 0, "deals": 0, "walked": 0}


func _reset_totals() -> void:
    totals = {"revenue": 0, "cost": 0, "deals": 0, "days": 0}


func stock_of(goods_id: String) -> int:
    return int(inventory.get(goods_id, 0))


func take_stock(goods_id: String, count: int = 1) -> void:
    var left := stock_of(goods_id) - count
    inventory[goods_id] = left if left > 0 else 0


func add_money(delta: int) -> void:
    money += delta
    EventBus.money_changed.emit(money, delta)


func add_reputation(delta: int) -> void:
    reputation += delta
    if reputation > 100:
        reputation = 100
    if reputation < -100:
        reputation = -100
    EventBus.reputation_changed.emit(reputation, delta)


func add_cultivation(delta: int) -> void:
    cultivation += delta
    var advanced := false
    # 先结算境界，再广播，保证 UI 读到的是最新境界名
    while realm_index < REALMS.size() - 1 and cultivation >= next_realm_need():
        realm_index += 1
        advanced = true
    EventBus.cultivation_changed.emit(cultivation, realm_name())
    if advanced:
        EventBus.realm_advanced.emit(realm_name())


func realm_name() -> String:
    var index := realm_index
    if index < 0:
        index = 0
    if index > REALMS.size() - 1:
        index = REALMS.size() - 1
    var realm = REALMS[index]
    if realm is Dictionary:
        return String(realm.get("name", "练气一层"))
    return "练气一层"


func next_realm_need() -> int:
    var index := realm_index + 1
    if index > REALMS.size() - 1:
        index = REALMS.size() - 1
    var realm = REALMS[index]
    if realm is Dictionary:
        return int(realm.get("need", 100))
    return 100


func record_deal(goods_id: String, price: int) -> void:
    var item: Dictionary = Data.get_goods(goods_id)
    var cost := int(item.get("cost", 0))
    var profit := price - cost
    today["revenue"] = int(today.get("revenue", 0)) + price
    today["cost"] = int(today.get("cost", 0)) + cost
    today["deals"] = int(today.get("deals", 0)) + 1
    totals["revenue"] = int(totals.get("revenue", 0)) + price
    totals["cost"] = int(totals.get("cost", 0)) + cost
    totals["deals"] = int(totals.get("deals", 0)) + 1
    take_stock(goods_id, 1)
    add_money(price)
    # 商道感悟：利润越高，修为涨得越多（以财证道）
    var insight := int(round(float(profit) * 0.4))
    if insight < 1:
        insight = 1
    add_cultivation(insight)
    EventBus.deal_closed.emit(String(item.get("name", goods_id)), price, profit)


func record_walkaway() -> void:
    today["walked"] = int(today.get("walked", 0)) + 1
    add_reputation(-1)


func end_day() -> Dictionary:
    var profit := int(today.get("revenue", 0)) - int(today.get("cost", 0))
    add_cultivation(MEDITATE_GAIN)
    var report := {
        "day": day,
        "revenue": int(today.get("revenue", 0)),
        "cost": int(today.get("cost", 0)),
        "profit": profit,
        "deals": int(today.get("deals", 0)),
        "walked": int(today.get("walked", 0)),
        "meditate": MEDITATE_GAIN,
    }
    totals["days"] = int(totals.get("days", 0)) + 1
    day += 1
    _reset_today()
    EventBus.day_ended.emit(report)
    return report


func to_dict() -> Dictionary:
    return {
        "day": day,
        "money": money,
        "reputation": reputation,
        "cultivation": cultivation,
        "realm_index": realm_index,
        "inventory": inventory.duplicate(true),
        "rng_seed": rng_seed,
        "today": today.duplicate(true),
        "totals": totals.duplicate(true),
    }


func from_dict(data: Dictionary) -> bool:
    if data.is_empty():
        return false
    day = int(data.get("day", 1))
    money = int(data.get("money", START_MONEY))
    reputation = int(data.get("reputation", START_REPUTATION))
    cultivation = int(data.get("cultivation", 0))
    realm_index = int(data.get("realm_index", 0))
    rng_seed = int(data.get("rng_seed", 0))
    var inv = data.get("inventory", {})
    inventory = inv.duplicate(true) if inv is Dictionary else {}
    var td = data.get("today", {})
    today = td.duplicate(true) if td is Dictionary else {}
    var tt = data.get("totals", {})
    totals = tt.duplicate(true) if tt is Dictionary else {}
    if today.is_empty():
        _reset_today()
    if totals.is_empty():
        _reset_totals()
    return true