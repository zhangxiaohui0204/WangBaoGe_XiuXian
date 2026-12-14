class_name UITheme
extends RefCounted
## UI 基础样式：颜色、字体、面板/按钮/分隔线。所有面板共用，避免样式漂移。

static var C_BG := Color("#1E1A17")
static var C_PANEL := Color("#2B2521")
static var C_PANEL_2 := Color("#342C27")
static var C_LINE := Color("#5A4B3F")
static var C_TEXT := Color("#EFE7DA")
static var C_MUTED := Color("#9C8F82")
static var C_GOLD := Color("#E8B33D")
static var C_RED := Color("#C8402F")
static var C_JADE := Color("#4FB3A8")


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
    btn.add_theme_color_override("font_color", C_TEXT)
    btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.58, 0.55))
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