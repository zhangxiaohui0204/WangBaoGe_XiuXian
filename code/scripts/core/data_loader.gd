extends Node
## 数据表加载器：货品 / 顾客配置全部外置为 JSON，
## 改数值不改代码（GDD §14.4 决策约束 2）。

const GOODS_PATH := "res://data/goods.json"
const CUSTOMERS_PATH := "res://data/customers.json"

var goods: Dictionary = {}
var customers: Array = []
var loaded := false


func _ready() -> void:
    reload()


func reload() -> void:
    goods = _read_dict(GOODS_PATH)
    customers = _read_array(CUSTOMERS_PATH)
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