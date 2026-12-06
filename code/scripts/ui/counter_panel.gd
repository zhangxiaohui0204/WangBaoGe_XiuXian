class_name CounterPanel
extends PanelContainer
## 中栏柜台：当前客人、需求、对话与提示。

var customer_name: Label
var customer_info: Label
var customer_need: Label
var dialogue: Label
var hint: Label


func _init() -> void:
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    size_flags_stretch_ratio = 2.0
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL_2, UITheme.C_GOLD))

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    add_child(col)

    customer_name = UITheme.label("铺子静悄悄的", 26, UITheme.C_TEXT)
    customer_info = UITheme.label("", 14, UITheme.C_MUTED)
    customer_need = UITheme.label("", 19, UITheme.C_GOLD)
    customer_need.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    dialogue = UITheme.label("点下方「下一位客人」开张。", 16, UITheme.C_TEXT)
    dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
    dialogue.vertical_alignment = VERTICAL_ALIGNMENT_TOP

    hint = UITheme.label("", 14, UITheme.C_JADE)
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    col.add_child(customer_name)
    col.add_child(customer_info)
    col.add_child(UITheme.separator())
    col.add_child(customer_need)
    col.add_child(dialogue)
    col.add_child(UITheme.separator())
    col.add_child(hint)


func refresh_customer(customer: Dictionary) -> void:
    if customer.is_empty():
        customer_name.text = "铺子静悄悄的"
        customer_info.text = ""
        customer_need.text = ""
        return
    customer_name.text = String(customer.get("name", "客人"))
    customer_info.text = "身份：%s  ·  预算约 %d 灵石  ·  耐心 %d" % [
        String(customer.get("identity", "")),
        int(customer.get("budget", 0)),
        int(customer.get("patience_left", 0)),
    ]
    customer_need.text = "「%s」" % String(customer.get("want_line", ""))


func set_dialogue(text: String) -> void:
    dialogue.text = text


func set_hint(text: String) -> void:
    hint.text = text