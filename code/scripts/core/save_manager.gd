extends Node
## 存档：单文件 JSON + 版本号。Godot 存档与 Web 版不互通，版本号独立。
## v1（M0 灰盒）→ v2：由 GameState.from_payload 补默认字段。

const SAVE_PATH := "user://save_slot1.json"
const SAVE_VERSION := 2


func has_save() -> bool:
    return FileAccess.file_exists(SAVE_PATH)


func save_game(state: Dictionary) -> bool:
    var payload := {
        "version": SAVE_VERSION,
        "saved_at": Time.get_datetime_string_from_system(),
        "state": state,
    }
    var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if file == null:
        push_error("存档写入失败: %s" % SAVE_PATH)
        return false
    file.store_string(JSON.stringify(payload, "\t"))
    file.close()
    return true


func load_game() -> Dictionary:
    if not has_save():
        return {}
    var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if file == null:
        push_error("存档打开失败: %s" % SAVE_PATH)
        return {}
    var text := file.get_as_text()
    file.close()
    var json := JSON.new()
    if json.parse(text) != OK:
        push_error("存档解析失败: %s" % json.get_error_message())
        return {}
    var payload = json.data
    if not (payload is Dictionary):
        return {}
    return payload


func delete_save() -> void:
    if not has_save():
        return
    var absolute := ProjectSettings.globalize_path(SAVE_PATH)
    DirAccess.remove_absolute(absolute)