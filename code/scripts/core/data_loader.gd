extends Node
## 数据表加载器：所有玩法数值外置为 JSON，改数值不改代码。
## 与 Web 版共用 code/data/*.json。

const TABLE_PATHS := {
    "goods": "res://data/goods.json",
    "customers": "res://data/customers.json",
    "shop_levels": "res://data/shop_levels.json",
    "peddlers": "res://data/peddlers.json",
    "employees": "res://data/employees.json",
    "employee_traits": "res://data/employee_traits.json",
    "employee_levels": "res://data/employee_levels.json",
    "buildings": "res://data/buildings.json",
    "recipes": "res://data/recipes.json",
    "sects": "res://data/sects.json",
    "events": "res://data/events.json",
    "auctions": "res://data/auctions.json",
    "commissions": "res://data/commissions.json",
    "regions": "res://data/regions.json",
    "factions": "res://data/factions.json",
    "faction_goods": "res://data/faction_goods.json",
    "story": "res://data/story.json",
    "rivals": "res://data/rivals.json",
    "endings": "res://data/endings.json",
    "achievements": "res://data/achievements.json",
    "achievement_milestones": "res://data/achievement_milestones.json",
    "daily_tasks": "res://data/daily_tasks.json",
    "decorations": "res://data/decorations.json",
    "tutorial": "res://data/tutorial.json",
    "insights": "res://data/insights.json",
}

var goods: Dictionary = {}
var faction_goods: Dictionary = {}
var factions: Array = []
var customers: Array = []
var shop_levels: Array = []
var peddlers: Array = []
var employees: Array = []
var employee_traits: Array = []
var employee_levels: Array = []
var buildings: Array = []
var recipes: Array = []
var sects: Array = []
var events: Array = []
var auctions: Array = []
var commissions: Array = []
var regions: Array = []
var story: Array = []
var rivals: Array = []
var endings: Array = []
var achievements: Array = []
var achievement_milestones: Array = []
var daily_tasks: Array = []
var decorations: Array = []
var tutorial: Dictionary = {}
var insights: Array = []
var loaded := false


func _ready() -> void:
    reload()


func reload() -> void:
    goods = _read_dict(TABLE_PATHS["goods"])
    faction_goods = _read_dict(TABLE_PATHS["faction_goods"])
    for goods_id in faction_goods.keys():
        var item = faction_goods[goods_id]
        if item is Dictionary:
            goods[String(goods_id)] = item
    customers = _read_array(TABLE_PATHS["customers"])
    shop_levels = _read_array(TABLE_PATHS["shop_levels"])
    peddlers = _read_array(TABLE_PATHS["peddlers"])
    employees = _read_array(TABLE_PATHS["employees"])
    employee_traits = _read_array(TABLE_PATHS["employee_traits"])
    employee_levels = _read_array(TABLE_PATHS["employee_levels"])
    buildings = _read_array(TABLE_PATHS["buildings"])
    recipes = _read_array(TABLE_PATHS["recipes"])
    sects = _read_array(TABLE_PATHS["sects"])
    events = _read_array(TABLE_PATHS["events"])
    auctions = _read_array(TABLE_PATHS["auctions"])
    commissions = _read_array(TABLE_PATHS["commissions"])
    regions = _read_array(TABLE_PATHS["regions"])
    factions = _read_array(TABLE_PATHS["factions"])
    story = _read_array(TABLE_PATHS["story"])
    rivals = _read_array(TABLE_PATHS["rivals"])
    endings = _read_array(TABLE_PATHS["endings"])
    achievements = _read_array(TABLE_PATHS["achievements"])
    achievement_milestones = _read_array(TABLE_PATHS["achievement_milestones"])
    daily_tasks = _read_array(TABLE_PATHS["daily_tasks"])
    decorations = _read_array(TABLE_PATHS["decorations"])
    tutorial = _read_dict(TABLE_PATHS["tutorial"])
    insights = _read_array(TABLE_PATHS["insights"])
    loaded = true


func _read_dict(path: String) -> Dictionary:
    var parsed = _parse(path)
    if parsed is Dictionary:
        return parsed
    return {}


func _read_array(path: String) -> Array:
    var parsed = _parse(path)
    if parsed is Array:
        return parsed
    return []


func _parse(path: String):
    if not FileAccess.file_exists(path):
        push_error("数据表缺失: %s" % path)
        return null
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        push_error("数据表无法打开: %s" % path)
        return null
    var text := file.get_as_text()
    file.close()
    var json := JSON.new()
    if json.parse(text) != OK:
        push_error("JSON 解析失败 %s: 第 %d 行 %s" % [path, json.get_error_line(), json.get_error_message()])
        return null
    return json.data


func get_goods(goods_id: String) -> Dictionary:
    var item = goods.get(goods_id, {})
    if item is Dictionary:
        return item
    return {}


func goods_ids() -> Array:
    return goods.keys()


func get_shop_level(level: int) -> Dictionary:
    return find_by_id(shop_levels, "level", level)


func get_employee(employee_id: String) -> Dictionary:
    return find_by_id(employees, "id", employee_id)


func get_building(building_id: String) -> Dictionary:
    return find_by_id(buildings, "id", building_id)


func get_recipe(recipe_id: String) -> Dictionary:
    return find_by_id(recipes, "id", recipe_id)


func get_sect(sect_id: String) -> Dictionary:
    return find_by_id(sects, "id", sect_id)


func get_faction(faction_id: String) -> Dictionary:
    return find_by_id(factions, "id", faction_id)


func faction_goods_for(faction_id: String) -> Array:
    var result: Array = []
    for item in faction_goods.values():
        if not (item is Dictionary):
            continue
        var list = (item as Dictionary).get("factions", [])
        if list is Array and (list as Array).has(faction_id):
            result.append(item)
    return result


func get_region(region_id: String) -> Dictionary:
    return find_by_id(regions, "id", region_id)


func find_by_id(list: Array, key: String, value) -> Dictionary:
    for item in list:
        if item is Dictionary and item.get(key) == value:
            return item
    return {}