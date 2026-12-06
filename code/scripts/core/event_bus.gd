extends Node
## 全局事件总线：玩法层只发事件，表现层（UI / 音效 / 成就）订阅，
## 避免系统之间互相引用。

signal money_changed(total: int, delta: int)
signal reputation_changed(total: int, delta: int)
signal cultivation_changed(total: int, realm_name: String)
signal realm_advanced(realm_name: String)
signal customer_entered(customer_name: String)
signal customer_left(customer_name: String, mood: String)
signal deal_closed(goods_name: String, price: int, profit: int)
signal day_ended(report: Dictionary)
signal toast(message: String)

signal time_changed(left: int, total: int)
signal employee_changed(employees: Array)
signal production_changed(building_id: String)
signal sect_changed(sect: Dictionary)
signal region_changed(region: Dictionary)
signal events_changed(pending: Array)
signal auction_changed(auction: Dictionary)


func emit_toast(message: String) -> void:
    toast.emit(message)