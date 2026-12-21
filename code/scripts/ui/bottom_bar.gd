class_name BottomBar
extends PanelContainer
## 底栏操作区：下一位 / 调价 / 报价 / 接受还价 / 送客 / 收店 / 存读档。

signal next_pressed
signal peddler_pressed
signal price_step(ratio: float)
signal market_pressed
signal quote_pressed
signal accept_pressed
signal leave_pressed
signal clear_basket
signal manage_pressed
signal close_pressed
signal save_pressed
signal load_pressed
signal skip_tutorial_pressed

var btn_next: Button
var btn_peddler: Button
var btn_minus: Button
var btn_plus: Button
var btn_market: Button
var btn_quote: Button
var btn_accept: Button
var btn_leave: Button
var btn_clear: Button
var btn_close: Button
var btn_manage: Button
var btn_save: Button
var btn_load: Button
var lbl_price: Label
var tutorial_hint: Label
var btn_skip_tutorial: Button


func _init() -> void:
    add_theme_stylebox_override("panel", UITheme.panel_style(UITheme.C_PANEL, UITheme.C_LINE))
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 4)
    add_child(col)

    tutorial_hint = UITheme.label("", 15, UITheme.C_GOLD)
    tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    tutorial_hint.visible = false
    var hint_row := HBoxContainer.new()
    hint_row.add_theme_constant_override("separation", 8)
    hint_row.add_child(tutorial_hint)
    tutorial_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    btn_skip_tutorial = UITheme.button("跳过引导", UITheme.C_PANEL_2)
    btn_skip_tutorial.pressed.connect(func(): skip_tutorial_pressed.emit())
    btn_skip_tutorial.visible = false
    hint_row.add_child(btn_skip_tutorial)
    col.add_child(hint_row)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    col.add_child(row)

    btn_next = UITheme.button("下一位客人", UITheme.C_JADE)
    btn_next.pressed.connect(func(): next_pressed.emit())
    row.add_child(btn_next)

    btn_peddler = UITheme.button("接待行商", UITheme.C_PANEL_2)
    btn_peddler.pressed.connect(func(): peddler_pressed.emit())
    row.add_child(btn_peddler)

    btn_minus = UITheme.button("-5%", UITheme.C_PANEL_2)
    btn_minus.pressed.connect(func(): price_step.emit(-0.05))
    row.add_child(btn_minus)

    lbl_price = UITheme.label("—", 20, UITheme.C_GOLD)
    lbl_price.custom_minimum_size = Vector2(120, 0)
    lbl_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    row.add_child(lbl_price)

    btn_plus = UITheme.button("+5%", UITheme.C_PANEL_2)
    btn_plus.pressed.connect(func(): price_step.emit(0.05))
    row.add_child(btn_plus)

    btn_market = UITheme.button("按市价", UITheme.C_PANEL_2)
    btn_market.pressed.connect(func(): market_pressed.emit())
    row.add_child(btn_market)

    btn_quote = UITheme.button("报价", UITheme.C_GOLD)
    btn_quote.pressed.connect(func(): quote_pressed.emit())
    row.add_child(btn_quote)

    btn_accept = UITheme.button("接受还价", UITheme.C_JADE)
    btn_accept.pressed.connect(func(): accept_pressed.emit())
    row.add_child(btn_accept)

    btn_leave = UITheme.button("送客", UITheme.C_PANEL_2)
    btn_leave.pressed.connect(func(): leave_pressed.emit())
    row.add_child(btn_leave)

    btn_clear = UITheme.button("清空篮子", UITheme.C_PANEL_2)
    btn_clear.pressed.connect(func(): clear_basket.emit())
    row.add_child(btn_clear)

    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(spacer)

    btn_manage = UITheme.button("店铺", UITheme.C_PANEL_2)
    btn_manage.pressed.connect(func(): manage_pressed.emit())
    row.add_child(btn_manage)

    btn_close = UITheme.button("结账收店", UITheme.C_RED_BTN)
    btn_close.pressed.connect(func(): close_pressed.emit())
    row.add_child(btn_close)

    btn_save = UITheme.button("存档", UITheme.C_PANEL_2)
    btn_save.pressed.connect(func(): save_pressed.emit())
    row.add_child(btn_save)

    btn_load = UITheme.button("读档", UITheme.C_PANEL_2)
    btn_load.pressed.connect(func(): load_pressed.emit())
    row.add_child(btn_load)


func set_state(has_customer: bool, has_offer: bool, phase: String, can_next: bool, can_close: bool, has_save: bool, peddler_available: bool = false) -> void:
    btn_next.disabled = has_customer or not can_next
    btn_peddler.disabled = has_customer or not peddler_available
    btn_leave.disabled = not has_customer
    btn_minus.disabled = not has_offer
    btn_plus.disabled = not has_offer
    btn_market.disabled = not has_offer
    btn_quote.disabled = not has_offer
    btn_accept.disabled = phase != "counter"
    btn_clear.disabled = not has_offer
    btn_close.disabled = not can_close
    btn_load.disabled = not has_save


func set_price(price: int, has_offer: bool) -> void:
    lbl_price.text = "%d 灵石" % price if has_offer else "—"


## 引导提示条：空串即隐藏（老周对话框放在底栏上方，不新增面板）。
func set_tutorial_hint(text: String) -> void:
    tutorial_hint.text = text
    tutorial_hint.visible = not text.is_empty()
    btn_skip_tutorial.visible = not text.is_empty()