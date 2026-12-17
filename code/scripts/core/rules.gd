class_name Rules
extends RefCounted
## 全局规则常数：与 Web 版 game.mjs 的 RULES / REALMS 对齐。
## 只放全局规则，不把具体货品/顾客数值写进这里（数值在 code/data/*.json）。

const RULES := {
    "startMoney": 500,
    "startReputation": 10,
    "legacyReputationBonus": 5,
    "startShopLevel": 1,
    "meditateGain": 12,
    "insightRate": 0.4,
    "acceptBand": 1.02,
    "counterBand": 1.45,
    "counterDiscount": 0.8,
    "reputationDivisor": 400.0,
    "reputationBonusMin": -0.1,
    "reputationBonusMax": 0.25,
    "urgencyWeight": 0.25,
    "annoyedPenalty": 0.06,
    "annoyedFloor": 0.6,
    "tideAmplitude": 0.12,
    "tideJitter": 0.04,
    "priceJitterMin": 0.92,
    "priceJitterRange": 0.16,
    "baseTimeSlots": 4,
    "autoServePriceFactor": 0.95,
    "autoServeBudgetCap": 1000,
    "unpaidQuitDays": 3,
    "employeeDailyExp": 1,
    "employeeTrainExp": 10,
    "employeeTrainBaseCost": 30,
    "sectSwitchCost": 500,
    "sectSupportDiscount": 0.7,
    "eventBaseChance": 0.15,
    "eventChancePerLevel": 0.04,
    "eventSecondChance": 0.2,
    "eventRealmReduction": 0.04,
    "eventMaxReduction": 0.6,
    "eventDifficultyBase": 8,
    "eventGuardDefense": 3,
    "eventSectFavorCost": 10,
    "eventGuardBonus": 5,
    "auctionUnlockLevel": 4,
    "auctionInterval": 30,
    "auctionLots": 3,
    "auctionBidStep": 0.15,
    "auctionBuyerPremium": 0.1,
    "auctionStartFactor": 0.8,
    "auctionRivalMin": 1.0,
    "auctionRivalRange": 0.25,
    "commissionInterval": 30,
    "commissionOffers": 2,
    "restockReserveFloor": 500,
    "consignmentDays": 7,
    "consignmentMax": 3,
    "consignmentCommission": 0.15,
    "consignmentBaseChance": 0.6,
    "consignmentPricePenalty": 1.5,
    "consignmentMinChance": 0.1,
    "consignmentMaxChance": 0.8,
    "haggleRatio": 0.8,
    "haggleSuccess": 0.5,
    "peddlerBarterFloor": 0.9,
    "fakeExposeChance": 0.35,
    "stolenInvestigateChance": 0.35,
    "stolenHeatDays": 3,
}

## need = 进入该境界所需的累计修为；cost = 突破消耗灵石（0 表示免费）
const REALMS := [
    {"name": "练气一层", "need": 0, "cost": 0},
    {"name": "练气二层", "need": 100, "cost": 0},
    {"name": "练气三层", "need": 240, "cost": 0},
    {"name": "练气四层", "need": 480, "cost": 0},
    {"name": "练气五层", "need": 860, "cost": 0},
    {"name": "练气六层", "need": 1400, "cost": 0},
    {"name": "练气七层", "need": 2100, "cost": 0},
    {"name": "练气八层", "need": 3000, "cost": 0},
    {"name": "练气九层", "need": 4200, "cost": 0},
    {"name": "筑基", "need": 6000, "cost": 0},
    {"name": "筑基中期", "need": 12000, "cost": 0},
    {"name": "筑基后期", "need": 20000, "cost": 6000},
    {"name": "金丹初期", "need": 40000, "cost": 12000},
    {"name": "金丹中期", "need": 65000, "cost": 24000},
    {"name": "金丹后期", "need": 100000, "cost": 48000},
    {"name": "元婴初期", "need": 160000, "cost": 96000},
    {"name": "元婴中期", "need": 250000, "cost": 180000},
]

const CATEGORY_LABEL := {
    "pill": "丹药",
    "talisman": "符箓",
    "weapon": "武器",
    "artifact": "法器",
    "manual": "功法",
    "puppet": "傀儡",
    "herb": "仙草",
    "material": "材料",
    "beast": "灵兽",
}

const REALM_COLOR := {
    "qi": Color("#EFE7DA"),
    "foundation": Color("#4FB3A8"),
    "golden": Color("#E8B33D"),
    "nascent": Color("#7B5CD6"),
}


static func clamp_realm_index(index: int) -> int:
    if index < 0:
        return 0
    if index > REALMS.size() - 1:
        return REALMS.size() - 1
    return index


static func realm_name_at(index: int) -> String:
    var realm: Dictionary = REALMS[clamp_realm_index(index)]
    return String(realm.get("name", "练气一层"))


static func next_realm_info(index: int) -> Dictionary:
    var next_index := clamp_realm_index(index) + 1
    if next_index >= REALMS.size():
        return {}
    return REALMS[next_index]


static func next_realm_need(index: int) -> int:
    var info := next_realm_info(index)
    if info.is_empty():
        var current: Dictionary = REALMS[clamp_realm_index(index)]
        return int(current.get("need", 0))
    return int(info.get("need", 0))


static func rng_for(seed_text: String) -> GameRng:
    return GameRng.new(seed_text)