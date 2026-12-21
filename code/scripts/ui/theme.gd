class_name UITheme
extends RefCounted
## UI 基础样式：颜色、字体、面板/按钮/分隔线。所有面板共用，避免样式漂移。

static var C_BG := Color("#1E1A17")
static var C_PANEL := Color("#2B2521")
static var C_PANEL_2 := Color("#342C27")
static var C_LINE := Color("#5A4B3F")
static var C_TEXT := Color("#EFE7DA")
## 辅助文字：提亮自 #9C8F82，使 C_PANEL_2 上的对比度从 4.34 提到 5.04（WCAG AA）。
static var C_MUTED := Color("#A89B8D")
static var C_GOLD := Color("#E8B33D")
## 警示色（文字用）：作为按钮背景时对比度不足，按钮请用 C_RED_BTN。
static var C_RED := Color("#C8402F")
## 按钮用的朱红：比 C_RED 更深，配 C_TEXT 达 5.43（WCAG AA）。
static var C_RED_BTN := Color("#A83226")
static var C_JADE := Color("#4FB3A8")
## 浅底上的文字：复用 C_PANEL 色值，保证同一色系。
static var C_TEXT_ON_LIGHT := Color("#2B2521")


static func install_font() -> void:
    # Web 导出没有系统字体，必须用打包进 pck 的字体；桌面端同样优先用它，保证双端一致。
    var bundled := ResourceLoader.load("res://assets/fonts/NotoSansSC-subset.ttf")
    if bundled is Font:
        ThemeDB.fallback_font = bundled
    else:
        var font := SystemFont.new()
        font.font_names = PackedStringArray([
            "Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "sans-serif",
        ])
        ThemeDB.fallback_font = font
    ThemeDB.fallback_font_size = 16


# ────────────────────────── 对比度（WCAG 2.1）──────────────────────────

## 相对亮度（WCAG 2.1 定义）。
static func relative_luminance(color: Color) -> float:
    var channels := [color.r, color.g, color.b]
    var linear := []
    for value in channels:
        if value <= 0.03928:
            linear.append(value / 12.92)
        else:
            linear.append(pow((value + 0.055) / 1.055, 2.4))
    return 0.2126 * float(linear[0]) + 0.7152 * float(linear[1]) + 0.0722 * float(linear[2])


## 对比度（1:1 ~ 21:1）。WCAG AA 正文要求 ≥ 4.5，大字号 ≥ 3.0。
static func contrast_ratio(a: Color, b: Color) -> float:
    var la := relative_luminance(a)
    var lb := relative_luminance(b)
    var hi := maxf(la, lb)
    var lo := minf(la, lb)
    return (hi + 0.05) / (lo + 0.05)


## 按背景亮度择优：返回与背景对比度更高的字色。
static func contrast_text(bg: Color) -> Color:
    var on_light := contrast_ratio(C_TEXT_ON_LIGHT, bg)
    var on_dark := contrast_ratio(C_TEXT, bg)
    return C_TEXT_ON_LIGHT if on_light >= on_dark else C_TEXT


static func panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(radius)
    style.content_margin_left = 12
    style.content_margin_right = 12
    style.content_margin_top = 10
    style.content_margin_bottom = 10
    return style


static func make_panel(bg: Color, border: Color) -> PanelContainer:
    var panel := PanelContainer.new()
    panel.add_theme_stylebox_override("panel", panel_style(bg, border))
    return panel


static func label(text: String, size: int, color: Color) -> Label:
    var lbl := Label.new()
    lbl.text = text
    lbl.add_theme_font_size_override("font_size", size)
    lbl.add_theme_color_override("font_color", color)
    return lbl


static func button(text: String, color: Color) -> Button:
    var btn := Button.new()
    btn.text = text
    btn.custom_minimum_size = Vector2(0, 40)
    btn.add_theme_font_size_override("font_size", 16)
    btn.add_theme_stylebox_override("normal", panel_style(color, color.darkened(0.35), 6))
    btn.add_theme_stylebox_override("hover", panel_style(color.lightened(0.12), color.darkened(0.2), 6))
    btn.add_theme_stylebox_override("pressed", panel_style(color.darkened(0.15), color.darkened(0.4), 6))
    btn.add_theme_stylebox_override("disabled", panel_style(color.darkened(0.45), color.darkened(0.6), 6))
    # 字色按背景亮度择优：浅底用深字、深底用浅字，保证 WCAG AA（见 THEME_CONTRAST_PLAN.md）。
    btn.add_theme_color_override("font_color", contrast_text(color))
    btn.add_theme_color_override("font_hover_color", contrast_text(color.lightened(0.12)))
    btn.add_theme_color_override("font_pressed_color", contrast_text(color.darkened(0.15)))
    # 禁用态：字色跟随变暗后的背景，仅向背景靠拢 15% 体现「灰掉」，同时保住 ≥3.0 对比度。
    var disabled_bg := color.darkened(0.45)
    btn.add_theme_color_override("font_disabled_color", contrast_text(disabled_bg).lerp(disabled_bg, 0.15))
    return btn


static func separator() -> Control:
    var line := HSeparator.new()
    var style := StyleBoxLine.new()
    style.color = C_LINE
    style.thickness = 1
    line.add_theme_stylebox_override("separator", style)
    return line


## 立绘 / 图标通用容器：按给定尺寸缩放、等比居中、不拦截鼠标。
static func art_box(texture: Texture2D, size: Vector2) -> TextureRect:
    var rect := TextureRect.new()
    rect.texture = texture
    rect.custom_minimum_size = size
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return rect