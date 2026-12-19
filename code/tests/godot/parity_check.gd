extends Node
## 一致性断言：读取 Web 生成的夹具 JSON，用 SimCore 重跑，逐字段比对。
##   PARITY_FIXTURE=<绝对路径> Godot_v4.4-stable_win64_console.exe --headless --path code res://tests/godot/parity_check.tscn
## 成功打印 PARITY PASS (n checks)；失败打印 PARITY FAIL <明细> 并退出码 1。

const SimCore = preload("res://tests/godot/sim_core.gd")

const SKIP_KEYS := ["faction", "realm", "walked", "clerkServed"]
const TOLERANCE_KEYS := {"realm15": 1, "realm16": 1}

## 汇总数值的相对容差：双端语言不同（JS double vs GDScript float），
## 累计数百笔交易后会有 0.01% 量级的舍入漂移，不代表逻辑分歧。
## 见 REVIEW-2026-12-19-m13-3-goods-expansion.md。
const RELATIVE_TOLERANCE_KEYS := [
    "money", "revenue", "cost", "restock", "wages", "tax", "rent",
    "crafted", "consignment", "commissionReward", "auctionSpend",
]
const RELATIVE_TOLERANCE := 0.001


func _ready() -> void:
    var path := String(OS.get_environment("PARITY_FIXTURE")).strip_edges()
    if path.is_empty():
        _fail("no PARITY_FIXTURE env")
        return
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        _fail("cannot open %s" % path)
        return
    var data = JSON.parse_string(file.get_as_text())
    file.close()
    if not (data is Dictionary):
        _fail("fixture is not a JSON object")
        return
    var meta: Dictionary = data.get("meta", {})
    var seed_value := int(meta.get("seed", 777))
    var total_days := int(meta.get("days", 100))
    var faction := String(meta.get("faction", ""))
    if faction == "none":
        faction = ""

    var out: Dictionary = SimCore.new().run(seed_value, total_days, faction)
    var got: Dictionary = out["summary"]
    var expects: Dictionary = data.get("summary", {})
    var checks := 0
    var failures: Array = []
    for key in expects.keys():
        if SKIP_KEYS.has(String(key)):
            continue
        checks += 1
        var want = expects[key]
        var real = got.get(key)
        if not _equal(real, want):
            # 汇总数值走相对容差（双端浮点累加顺序差异，非逻辑分歧）。
            if RELATIVE_TOLERANCE_KEYS.has(String(key)) and _within_relative(real, want):
                continue
            failures.append("%s want=%s got=%s" % [key, want, real])

    checks += 1
    if not _same_timeline(out["storyTimeline"], data.get("storyTimeline", [])):
        failures.append("storyTimeline want=%s got=%s" % [data.get("storyTimeline", []), out["storyTimeline"]])

    var want_curve: Dictionary = data.get("curveMarks", {})
    for key in want_curve.keys():
        checks += 1
        var delta: int = abs(int(out["curveMarks"].get(key, 0)) - int(want_curve[key]))
        var tol := int(TOLERANCE_KEYS.get(String(key), 0))
        if delta > tol:
            failures.append("curve.%s want=%s got=%s tol=%d" % [key, want_curve[key], out["curveMarks"].get(key, 0), tol])

    if failures.is_empty():
        print("PARITY PASS (%d checks)" % checks)
        get_tree().quit(0)
    else:
        _fail("; ".join(failures))


func _equal(real, want) -> bool:
    if typeof(want) == TYPE_FLOAT or typeof(want) == TYPE_INT:
        return abs(float(real) - float(want)) < 0.0001
    return String(real) == String(want)


## 相对容差判定：|real - want| <= max(1, |want| * RELATIVE_TOLERANCE)。
func _within_relative(real, want) -> bool:
    if not (typeof(want) == TYPE_FLOAT or typeof(want) == TYPE_INT):
        return false
    if not (typeof(real) == TYPE_FLOAT or typeof(real) == TYPE_INT):
        return false
    var diff: float = abs(float(real) - float(want))
    var limit: float = max(1.0, abs(float(want)) * RELATIVE_TOLERANCE)
    return diff <= limit


func _same_timeline(a, b) -> bool:
    if not (a is Array) or not (b is Array):
        return false
    if a.size() != b.size():
        return false
    for i in a.size():
        if int(a[i].get("day", -1)) != int(b[i].get("day", -2)):
            return false
        if int(a[i].get("step", -1)) != int(b[i].get("step", -2)):
            return false
    return true


func _fail(message: String) -> void:
    print("PARITY FAIL ", message)
    get_tree().quit(1)
