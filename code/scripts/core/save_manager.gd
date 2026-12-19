extends Node
## 存档：3 个手动槽 + 1 个自动槽，JSON + 版本号。Godot 存档与 Web 版不互通，版本号独立。
## v1（M0 灰盒）/ v2（单槽）→ v3：多槽 + faction 字段；v4：主线 story 字段；
## v5：坊市份额 market 字段；v6：结局 ending / 二周目 legacy 字段；
## v7：雇员属性 realm_index / craft / sales / traits；
## v8：雇员培养 exp / level / base_wage / trainedToday；
## v9：成就 achievements 字段；
## v10：成就阶段奖励 milestones 字段；
## v11：每日任务 daily 字段；
## v12：装修 decorations 字段；
## v13：新手引导 tutorial 字段（缺字段即旧档，默认已引导）；
## v14：悟性 insight 与历史最高修为 cultivationPeak（M14-2）。旧单槽由 migrate_legacy 接管。

const EndingsSystem = preload("res://scripts/systems/endings.gd")

const SAVE_VERSION := 14
const AUTO_SLOT := "auto"
const MANUAL_SLOTS := ["slot_1", "slot_2", "slot_3"]
const ALL_SLOTS := ["auto", "slot_1", "slot_2", "slot_3"]
const LEGACY_PATH := "user://save_slot1.json"
const LEGACY_BACKUP_PATH := "user://save_slot1.legacy.json"
const LEGACY_STORE_PATH := "user://legacy.json"

const SLOT_LABELS := {
    "auto": "自动存档",
    "slot_1": "存档 1",
    "slot_2": "存档 2",
    "slot_3": "存档 3",
}


func slot_label(slot: String) -> String:
    return String(SLOT_LABELS.get(slot, slot))


func slot_kind(slot: String) -> String:
    return "auto" if slot == AUTO_SLOT else "manual"


func is_valid_slot(slot: String) -> bool:
    return ALL_SLOTS.has(slot)


func slot_path(slot: String) -> String:
    match slot:
        "auto":
            return "user://save_auto.json"
        "slot_1":
            return "user://save_slot_1.json"
        "slot_2":
            return "user://save_slot_2.json"
        "slot_3":
            return "user://save_slot_3.json"
    return "user://save_%s.json" % slot


func _absolute(path: String) -> String:
    return ProjectSettings.globalize_path(path)


func _remove_file(path: String) -> void:
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(_absolute(path))


# ────────────────────────── 写入 ──────────────────────────

## 原子写入：先写 .tmp，校验可解析；再备份旧档为 .bak，最后替换正式文件。
func _write_atomic(path: String, payload: Dictionary) -> bool:
    var tmp := path + ".tmp"
    _remove_file(tmp)
    var file := FileAccess.open(tmp, FileAccess.WRITE)
    if file == null:
        push_error("存档写入失败: %s" % tmp)
        return false
    file.store_string(JSON.stringify(payload, "\t"))
    file.close()

    var check := FileAccess.open(tmp, FileAccess.READ)
    if check == null:
        push_error("存档回读失败: %s" % tmp)
        _remove_file(tmp)
        return false
    var text := check.get_as_text()
    check.close()
    var json := JSON.new()
    if json.parse(text) != OK or not (json.data is Dictionary):
        push_error("存档校验失败: %s" % tmp)
        _remove_file(tmp)
        return false

    if FileAccess.file_exists(path):
        var bak := path + ".bak"
        _remove_file(bak)
        var move_err := DirAccess.rename_absolute(_absolute(path), _absolute(bak))
        if move_err != OK:
            push_error("旧存档备份失败: %s (%d)" % [path, move_err])
            _remove_file(tmp)
            return false
    var err := DirAccess.rename_absolute(_absolute(tmp), _absolute(path))
    if err != OK:
        push_error("存档替换失败: %s (%d)" % [path, err])
        return false
    return true


func save_slot(slot: String, state: Dictionary) -> bool:
    if not is_valid_slot(slot):
        push_error("未知存档槽: %s" % slot)
        return false
    var payload := {
        "version": SAVE_VERSION,
        "saved_at": Time.get_datetime_string_from_system(),
        "saved_unix": int(Time.get_unix_time_from_system()),
        "slot": slot,
        "state": state,
    }
    return _write_atomic(slot_path(slot), payload)


# ────────────────────────── 读取 ──────────────────────────

func _read_payload(path: String, quiet := false) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        if not quiet:
            push_error("存档打开失败: %s" % path)
        return {}
    var text := file.get_as_text()
    file.close()
    var json := JSON.new()
    if json.parse(text) != OK:
        if not quiet:
            push_error("存档解析失败 %s: %s" % [path, json.get_error_message()])
        return {}
    var payload = json.data
    if payload is Dictionary:
        return payload
    return {}


## 主文件损坏时回退到 .bak，避免一次坏档直接丢进度。
func read_slot(slot: String) -> Dictionary:
    if not is_valid_slot(slot):
        return {}
    var payload := _read_payload(slot_path(slot), true)
    if not payload.is_empty():
        return payload
    return _read_payload(slot_path(slot) + ".bak", true)


func load_slot(slot: String) -> Dictionary:
    return read_slot(slot)


func has_slot(slot: String) -> bool:
    return not read_slot(slot).is_empty()


func slot_meta(slot: String) -> Dictionary:
    var meta := {
        "slot": slot,
        "kind": slot_kind(slot),
        "label": slot_label(slot),
        "empty": true,
        "corrupt": false,
        "version": 0,
        "saved_at": "",
        "saved_unix": 0,
        "day": 0,
        "shop_level": 0,
        "realm_index": 0,
        "faction_id": "",
        "money": 0,
    }
    var payload := read_slot(slot)
    if payload.is_empty():
        return meta

    meta["empty"] = false
    meta["version"] = int(payload.get("version", 0))
    meta["saved_at"] = String(payload.get("saved_at", ""))
    meta["saved_unix"] = int(payload.get("saved_unix", 0))
    var state = payload.get("state", {})
    if not (state is Dictionary) or (state as Dictionary).is_empty():
        meta["corrupt"] = true
        return meta
    var raw: Dictionary = state
    meta["day"] = max(0, int(raw.get("day", 0)))
    meta["shop_level"] = max(0, int(raw.get("shop_level", 0)))
    meta["realm_index"] = max(0, int(raw.get("realm_index", 0)))
    meta["money"] = max(0, int(raw.get("money", 0)))
    var faction = raw.get("faction", {})
    if faction is Dictionary:
        meta["faction_id"] = String((faction as Dictionary).get("id", ""))
    return meta


func list_slots() -> Array:
    var result: Array = []
    for slot in ALL_SLOTS:
        result.append(slot_meta(String(slot)))
    return result


func has_any_save() -> bool:
    for meta in list_slots():
        if not bool(meta.get("empty", true)) and not bool(meta.get("corrupt", false)):
            return true
    return false


func most_recent_slot() -> Dictionary:
    var items: Array = []
    for meta in list_slots():
        if bool(meta.get("empty", true)) or bool(meta.get("corrupt", false)):
            continue
        items.append(meta)
    if items.is_empty():
        return {}
    items.sort_custom(func(a, b): return int(a.get("saved_unix", 0)) > int(b.get("saved_unix", 0)))
    return items[0]


func delete_slot(slot: String) -> void:
    if not is_valid_slot(slot):
        return
    var path := slot_path(slot)
    _remove_file(path)
    _remove_file(path + ".tmp")
    _remove_file(path + ".bak")


# ────────────────────────── 全局结局图鉴 ──────────────────────────

func load_legacy() -> Dictionary:
    var payload := _read_payload(LEGACY_STORE_PATH, true)
    return EndingsSystem.sanitize_legacy(payload)


func save_legacy(legacy: Dictionary) -> bool:
    return _write_atomic(LEGACY_STORE_PATH, EndingsSystem.sanitize_legacy(legacy))


func record_legacy(legacy: Dictionary) -> Dictionary:
    var merged := EndingsSystem.merge_legacy(load_legacy(), legacy)
    save_legacy(merged)
    return merged


# ────────────────────────── 旧档迁移 ──────────────────────────

## v2 单槽 save_slot1.json → v3 slot_1。slot_1 已有新档时只备份旧档，不覆盖。
func migrate_legacy() -> Dictionary:
    if not FileAccess.file_exists(LEGACY_PATH):
        return {"migrated": false, "reason": "empty"}

    var payload := _read_payload(LEGACY_PATH)
    if payload.is_empty():
        return {"migrated": false, "reason": "invalid"}

    if FileAccess.file_exists(slot_path("slot_1")):
        _remove_file(LEGACY_BACKUP_PATH)
        var backup_err := DirAccess.rename_absolute(_absolute(LEGACY_PATH), _absolute(LEGACY_BACKUP_PATH))
        if backup_err != OK:
            push_error("旧档备份失败: %d" % backup_err)
        return {"migrated": false, "reason": "slot1-exists", "backup": backup_err == OK}

    var state = payload.get("state", {})
    if not (state is Dictionary) or (state as Dictionary).is_empty():
        return {"migrated": false, "reason": "invalid"}

    if not save_slot("slot_1", state):
        return {"migrated": false, "reason": "write-failed"}

    _remove_file(LEGACY_PATH)
    return {"migrated": true, "slot": "slot_1"}


# ────────────────────────── 兼容旧调用 ──────────────────────────

func has_save() -> bool:
    return has_slot(AUTO_SLOT)


func save_game(state: Dictionary) -> bool:
    return save_slot(AUTO_SLOT, state)


func load_game() -> Dictionary:
    return load_slot(AUTO_SLOT)


func delete_save() -> void:
    delete_slot(AUTO_SLOT)
