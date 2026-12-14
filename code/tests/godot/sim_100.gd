extends Node
## 经营模拟打印入口：逻辑在 sim_core.gd，本文件只负责读取环境变量并打印。
##   Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/sim_100.tscn
## 环境变量：SEED（默认 777）、DAYS（默认 100）、FACTION（默认空）、DEBUG_DAY / DEBUG_CRAFT

const SimCore = preload("res://tests/godot/sim_core.gd")


func _ready() -> void:
    var faction_id := String(OS.get_environment("FACTION")).strip_edges()
    var seed_value := 777
    var seed_env := String(OS.get_environment("SEED")).strip_edges()
    if seed_env.is_valid_int():
        seed_value = int(seed_env)
    var total_days := 100
    var days_env := String(OS.get_environment("DAYS")).strip_edges()
    if days_env.is_valid_int():
        total_days = max(1, int(days_env))

    var out := SimCore.new().run(seed_value, total_days, faction_id)
    print("GODOT SIM %dD: " % total_days, out["summary"])
    print("DAILY_MONEY ", out["dailyMoney"])
    print("DAILY_LEVELS ", out["dailyLevels"])
    print("STORY_TIMELINE ", out["storyTimeline"])
    print("MARKET_MARKS ", out["marketMarks"])
    print("CURVE_MARKS ", out["curveMarks"])
    get_tree().quit(0)
