class_name GameRng
extends RefCounted
## 与 Web 版 createRng 完全一致的随机流：FNV-1a 32 位哈希 + mulberry32。
## 这样同一个种子在 Godot 与 Web 上会给出同样的序列，便于 100 天模拟对照。

const MASK := 0xFFFFFFFF

var state: int


func _init(seed_text: String) -> void:
    state = _hash_text(seed_text)


func randf() -> float:
    state = (state + 0x6D2B79F5) & MASK
    var t := state
    t = _mul32(t ^ (t >> 15), t | 1)
    var inner := _mul32(t ^ (t >> 7), (t | 61) & MASK)
    t = (t ^ ((t + inner) & MASK)) & MASK
    var result := (t ^ (t >> 14)) & MASK
    return float(result) / 4294967296.0


static func _hash_text(text: String) -> int:
    var hash_value := 2166136261
    for index in text.length():
        hash_value = hash_value ^ (text.unicode_at(index) & 0xFFFF)
        hash_value = _mul32(hash_value, 16777619)
    return hash_value


## 32 位无符号乘法，避免 64 位中间结果溢出
static func _mul32(a: int, b: int) -> int:
    var left := a & MASK
    var right := b & MASK
    var left_low := left & 0xFFFF
    var left_high := (left >> 16) & 0xFFFF
    var right_low := right & 0xFFFF
    var right_high := (right >> 16) & 0xFFFF
    var low := left_low * right_low
    var mid := left_low * right_high + left_high * right_low
    return (low + ((mid & 0xFFFF) << 16)) & MASK