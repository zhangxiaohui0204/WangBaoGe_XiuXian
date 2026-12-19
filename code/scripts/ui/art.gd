class_name GameArt
extends RefCounted
## 立绘 / 店铺插画 / 货品图标：移植自 Web 版 art.mjs。
## 优先读取 res://assets/art 下的外部 PNG 素材，缺失时生成 SVG 并用 Godot 4.4 内置 ThorVG
## （Image.load_svg_from_string）转纹理，因此素材可以逐张替换、逐张回退。
## 纹理按「类型|参数|倍率」缓存，界面反复刷新不重复渲染。
## 店铺招牌文字不进 SVG（ThorVG 对 <text> 支持不稳），由舞台层 Label 叠加。

const INK := "#2B2320"

const MOODS := ["happy", "thinking", "angry", "confused", "ashamed"]

const RARITY_BORDER := {
    "common": "#EFE7DA",
    "fine": "#5FA85A",
    "rare": "#3F7FC4",
    "epic": "#7B5CD6",
    "legend": "#E8B33D",
}

const CAST := {
    "owner": {
        "skin": "#F9DFC6", "skinLight": "#FFEFDC",
        "hair": "#2B2320", "hairLight": "#4A413C",
        "robe": "#F6F1E6", "robeLight": "#FFFBF2", "robeDark": "#D9CFBD",
        "inner": "#EFE6D4", "trim": "#C8402F", "boot": "#3A2E26", "accent": "#E8B33D",
        "style": "bun",
    },
    "scattered": {
        "skin": "#EECDAE", "skinLight": "#FBE3CC",
        "hair": "#3B2E25", "hairLight": "#5E4C3B",
        "robe": "#A98B5F", "robeLight": "#C4A679", "robeDark": "#87693F",
        "inner": "#D9C39B", "trim": "#6B5540", "boot": "#4A3B2A", "accent": "#A98B5F",
        "style": "messy",
    },
    "alchemist": {
        "skin": "#F5D8BD", "skinLight": "#FFEBD6",
        "hair": "#2B2320", "hairLight": "#4A413C",
        "robe": "#55705F", "robeLight": "#6E8C79", "robeDark": "#3E5546",
        "inner": "#E3D5B3", "trim": "#C8402F", "boot": "#2F3A32", "accent": "#8FA98F",
        "style": "cap",
    },
    "sword": {
        "skin": "#FCE5CF", "skinLight": "#FFF2E4",
        "hair": "#221F1E", "hairLight": "#4C4542",
        "robe": "#F5F0E3", "robeLight": "#FFFDF5", "robeDark": "#D3CCBC",
        "inner": "#E9F0F3", "trim": "#3A5A6E", "boot": "#2A3A45", "accent": "#9FC4D4",
        "style": "long",
    },
    "artificer": {
        "skin": "#EFC7A6", "skinLight": "#FBDCBE",
        "hair": "#4A3B2A", "hairLight": "#73593E",
        "robe": "#855C39", "robeLight": "#A1714A", "robeDark": "#61412A",
        "inner": "#D3B184", "trim": "#C98A3E", "boot": "#3A2A1E", "accent": "#C9A87F",
        "style": "band",
    },
    "yao": {
        "skin": "#FCE3D0", "skinLight": "#FFF2E6",
        "hair": "#DDD5C9", "hairLight": "#F6F1E9",
        "robe": "#F4EEE0", "robeLight": "#FFFBF1", "robeDark": "#D8CFBE",
        "inner": "#EDE5F5", "trim": "#7B5CD6", "boot": "#4A3B62", "accent": "#B49BF0",
        "style": "ears",
    },
    "owner_immortal": {
        "skin": "#F9DFC6", "skinLight": "#FFEFDC",
        "hair": "#2B2320", "hairLight": "#4A413C",
        "robe": "#E7F0E4", "robeLight": "#F7FFF6", "robeDark": "#BFD2C2",
        "inner": "#DCEAD8", "trim": "#4F8A72", "boot": "#2F3A32", "accent": "#E8B33D",
        "style": "bun",
    },
    "owner_demon": {
        "skin": "#F9DFC6", "skinLight": "#FFEFDC",
        "hair": "#2B2320", "hairLight": "#4A413C",
        "robe": "#3B2323", "robeLight": "#5A3333", "robeDark": "#221212",
        "inner": "#5E2A2A", "trim": "#B23A2A", "boot": "#241617", "accent": "#D9A441",
        "style": "long",
    },
    "owner_ghost": {
        "skin": "#F9DFC6", "skinLight": "#FFEFDC",
        "hair": "#2B2320", "hairLight": "#4A413C",
        "robe": "#3A3348", "robeLight": "#524B63", "robeDark": "#221E2D",
        "inner": "#2E293B", "trim": "#6E5A8C", "boot": "#1F1B28", "accent": "#9C8F82",
        "style": "long",
    },
}

const CATEGORY_GLYPH := {
    "pill": '<circle cx="20" cy="21" r="9.5" fill="#C8402F" stroke="{ink}" stroke-width="2.5"/><circle cx="17" cy="18" r="3.2" fill="#F6C9B8" opacity="0.9"/>',
    "talisman": '<rect x="12" y="9" width="16" height="22" rx="2" fill="#E8B33D" stroke="{ink}" stroke-width="2.5"/><path d="M16 15 h8 M16 20 h8 M16 25 h5" stroke="{ink}" stroke-width="1.8" stroke-linecap="round"/>',
    "weapon": '<path d="M20 7 l4 6 v12 l-4 8 l-4 -8 V13 Z" fill="#CFD8DE" stroke="{ink}" stroke-width="2.5" stroke-linejoin="round"/><rect x="14" y="25" width="12" height="3" fill="#8B5A3C"/>',
    "artifact": '<path d="M20 9 q9 0 9 10 q0 11 -9 11 q-9 0 -9 -11 q0 -10 9 -10 Z" fill="#4FB3A8" stroke="{ink}" stroke-width="2.5"/><rect x="13" y="29" width="14" height="4" rx="2" fill="#8B5A3C"/>',
    "manual": '<rect x="8" y="11" width="24" height="18" rx="3" fill="#EFE7DA" stroke="{ink}" stroke-width="2.5"/><path d="M20 11 v18" stroke="{ink}" stroke-width="2"/><path d="M12 16 h5 M12 20 h5 M23 16 h5 M23 20 h5" stroke="#8B5A3C" stroke-width="1.6" stroke-linecap="round"/>',
    "puppet": '<rect x="12" y="10" width="16" height="14" rx="3" fill="#9C8F82" stroke="{ink}" stroke-width="2.5"/><rect x="17" y="24" width="6" height="6" fill="#6B4A32"/><path d="M8 14 h4 M28 14 h4" stroke="{ink}" stroke-width="2.5" stroke-linecap="round"/>',
    "herb": '<path d="M20 31 q-9 -8 -9 -16 q0 -6 9 -8 q9 2 9 8 q0 8 -9 16 Z" fill="#5FA85A" stroke="{ink}" stroke-width="2.5"/><path d="M20 12 v18" stroke="#2F6B33" stroke-width="1.8"/>',
    "material": '<path d="M9 17 l11 -8 l11 8 v10 l-11 8 l-11 -8 Z" fill="#9AA6AE" stroke="{ink}" stroke-width="2.5" stroke-linejoin="round"/><path d="M9 17 l11 8 l11 -8" fill="none" stroke="{ink}" stroke-width="1.8"/>',
    "beast": '<ellipse cx="20" cy="22" rx="9" ry="11" fill="#7B5CD6" stroke="{ink}" stroke-width="2.5"/><path d="M14 22 q6 -6 12 0" fill="none" stroke="#EFE7DA" stroke-width="2.5"/>',
}

## 外部 PNG 素材根目录：portraits/<角色>_<表情>.png、shop/lv<1-5>.png、icons/<品类>_<稀有度>.png。
## 命中则直接用导入后的纹理，缺失则回退到下面的 SVG 生成，保证界面不破。
## 立绘的回退链是 <角色>_<表情>.png → <角色>_happy.png → SVG，其余素材直接回退 SVG。
const EXTERNAL_ROOT := "res://assets/art/"

static var _cache: Dictionary = {}


# ────────────────────────── 对外接口 ──────────────────────────

static func portrait_path(cast_key: String, mood: String) -> String:
    return "%sportraits/%s_%s.png" % [EXTERNAL_ROOT, cast_key, mood]


static func shop_path(level: int) -> String:
    return "%sshop/lv%d.png" % [EXTERNAL_ROOT, clampi(level, 1, 5)]


static func icon_path(category: String, rarity: String) -> String:
    return "%sicons/%s_%s.png" % [EXTERNAL_ROOT, category, rarity]


static func has_external(path: String) -> bool:
    return ResourceLoader.exists(path)


## 立绘外部素材的实际表情：<cast>_<mood> → <cast>_happy → 原 mood（走 SVG）。
## 素材目前只提供 happy 一套，回退到 happy 可避免非 happy 情绪闪回线条画。
static func portrait_resolved_mood(cast_key: String, mood: String) -> String:
    if has_external(portrait_path(cast_key, mood)):
        return mood
    if mood != "happy" and has_external(portrait_path(cast_key, "happy")):
        return "happy"
    return mood


## 立绘实际来源："mood"（命中该表情 PNG）/ "happy"（回退 happy PNG）/ "svg"（程序生成）。
static func portrait_source(cast_key: String, mood: String = "happy") -> String:
    var resolved := portrait_resolved_mood(cast_key, mood)
    if not has_external(portrait_path(cast_key, resolved)):
        return "svg"
    return "mood" if resolved == mood else "happy"


static func portrait_texture(cast_key: String, mood: String = "happy", scale: float = 2.0) -> Texture2D:
    var resolved := portrait_resolved_mood(cast_key, mood)
    var key := "portrait|%s|%s|%.1f" % [cast_key, resolved, scale]
    if _cache.has(key):
        return _cache[key]
    var tex := _load_external(portrait_path(cast_key, resolved))
    if tex == null:
        tex = _texture_from_svg(portrait_svg(cast_key, mood), scale)
    _cache[key] = tex
    return tex


static func shop_texture(level: int, scale: float = 2.0) -> Texture2D:
    var lv := clampi(level, 1, 5)
    var key := "shop|%d|%.1f" % [lv, scale]
    if _cache.has(key):
        return _cache[key]
    var tex := _load_external(shop_path(lv))
    if tex == null:
        tex = _texture_from_svg(shop_svg(lv), scale)
    _cache[key] = tex
    return tex


static func goods_icon_texture(category: String, rarity: String, scale: float = 2.0) -> Texture2D:
    var key := "icon|%s|%s|%.1f" % [category, rarity, scale]
    if _cache.has(key):
        return _cache[key]
    var tex := _load_external(icon_path(category, rarity))
    if tex == null:
        tex = _texture_from_svg(goods_icon_svg(category, rarity), scale)
    _cache[key] = tex
    return tex


static func has_cached(kind: String) -> bool:
    for key in _cache.keys():
        if String(key).begins_with(kind + "|"):
            return true
    return false


## 雇员职业 → 立绘角色：伙计用散修、护卫用剑修、炼丹师/炼器师用各自形象。
static func cast_for_role(role: String) -> String:
    match role:
        "guard":
            return "sword"
        "alchemist":
            return "alchemist"
        "forge":
            return "artificer"
        _:
            return "scattered"


# ────────────────────────── 纹理转换 ──────────────────────────

## 读取已导入的外部 PNG；文件不存在或尚未导入时返回 null，由调用方回退 SVG。
static func _load_external(path: String) -> Texture2D:
    if not ResourceLoader.exists(path):
        return null
    var res := ResourceLoader.load(path)
    if res is Texture2D:
        return res
    return null


static func _texture_from_svg(svg: String, scale: float) -> Texture2D:
    var image := Image.new()
    var err := image.load_svg_from_string(svg, scale)
    if err != OK or image.is_empty():
        push_warning("GameArt: SVG 渲染失败（%d）" % err)
        return null
    return ImageTexture.create_from_image(image)


## 模板占位替换：{key} → values[key]；多跑几轮以展开嵌套（如 {body} 内含 {hair}）。
static func _fill(template: String, values: Dictionary) -> String:
    var out := template
    for _pass in 6:
        var changed := false
        for key in values.keys():
            var token := "{" + String(key) + "}"
            if out.contains(token):
                out = out.replace(token, String(values[key]))
                changed = true
        if not changed:
            break
    return out


# ────────────────────────── 立绘 ──────────────────────────

static func portrait_svg(cast_key: String, mood: String = "happy") -> String:
    var raw: Dictionary = CAST.get(cast_key, CAST["scattered"])
    var c: Dictionary = raw.duplicate()
    c["ink"] = INK
    c["id"] = "p-" + cast_key
    c["eyes"] = _eyes(mood)
    c["mouth"] = _mouth(mood)
    c["body"] = _body(cast_key)
    c["head"] = _head(c)

    var svg := """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 240 300" width="240" height="300">
<defs>
<linearGradient id="{id}-robe" x1="0" y1="0" x2="0.2" y2="1">
<stop offset="0" stop-color="{robeLight}"/>
<stop offset="0.55" stop-color="{robe}"/>
<stop offset="1" stop-color="{robeDark}"/>
</linearGradient>
<radialGradient id="{id}-skin" cx="0.38" cy="0.3" r="0.8">
<stop offset="0" stop-color="{skinLight}"/>
<stop offset="1" stop-color="{skin}"/>
</radialGradient>
</defs>
<g transform="rotate(-2 120 288)">
<ellipse cx="120" cy="292" rx="58" ry="9" fill="#000000" opacity="0.28"/>
{body}
{head}
</g>
</svg>"""
    return _fill(svg, c)


static func _eyes(mood: String) -> String:
    if mood == "thinking":
        return (
            '<path d="M90 110 h24" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
            + '<path d="M126 110 h24" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
            + '<ellipse cx="104" cy="118" rx="9" ry="6" fill="#FFFFFF" stroke="{ink}" stroke-width="3"/>'
            + '<circle cx="108" cy="118" r="4" fill="{ink}"/>'
            + '<circle cx="109.4" cy="116" r="1.5" fill="#FFFFFF"/>'
            + '<ellipse cx="138" cy="118" rx="9" ry="6" fill="#FFFFFF" stroke="{ink}" stroke-width="3"/>'
            + '<circle cx="142" cy="118" r="4" fill="{ink}"/>'
            + '<circle cx="143.4" cy="116" r="1.5" fill="#FFFFFF"/>'
        )
    if mood == "angry":
        return (
            '<path d="M90 101 l24 10" stroke="{ink}" stroke-width="5" stroke-linecap="round"/>'
            + '<path d="M150 101 l-24 10" stroke="{ink}" stroke-width="5" stroke-linecap="round"/>'
            + '<ellipse cx="102" cy="119" rx="9" ry="6" fill="#FFFFFF" stroke="{ink}" stroke-width="3"/>'
            + '<circle cx="102" cy="119" r="4.2" fill="{ink}"/>'
            + '<ellipse cx="138" cy="119" rx="9" ry="6" fill="#FFFFFF" stroke="{ink}" stroke-width="3"/>'
            + '<circle cx="138" cy="119" r="4.2" fill="{ink}"/>'
        )
    if mood == "ashamed":
        return (
            '<path d="M91 121 q11 8 22 0" fill="none" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
            + '<path d="M127 121 q11 8 22 0" fill="none" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
        )
    if mood == "confused":
        return (
            '<ellipse cx="102" cy="116" rx="10" ry="9.5" fill="#FFFFFF" stroke="{ink}" stroke-width="3"/>'
            + '<circle cx="104" cy="117" r="5.4" fill="{ink}"/>'
            + '<circle cx="105.8" cy="114" r="2.1" fill="#FFFFFF"/>'
            + '<ellipse cx="138" cy="116" rx="7" ry="7" fill="#FFFFFF" stroke="{ink}" stroke-width="3"/>'
            + '<circle cx="138" cy="116" r="3.2" fill="{ink}"/>'
            + '<circle cx="139" cy="114" r="1.3" fill="#FFFFFF"/>'
        )
    return (
        '<path d="M90 115 q12 -13 24 0" fill="none" stroke="{ink}" stroke-width="4.5" stroke-linecap="round"/>'
        + '<path d="M126 115 q12 -13 24 0" fill="none" stroke="{ink}" stroke-width="4.5" stroke-linecap="round"/>'
    )


static func _mouth(mood: String) -> String:
    if mood == "happy":
        return '<path d="M109 130 q11 14 22 0" fill="#C8402F" stroke="{ink}" stroke-width="3" stroke-linejoin="round"/>'
    if mood == "thinking":
        return '<path d="M112 134 h16" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
    if mood == "angry":
        return '<path d="M109 136 q11 -9 22 0" fill="none" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
    if mood == "ashamed":
        return '<path d="M112 132 q8 6 16 0" fill="none" stroke="{ink}" stroke-width="3.5" stroke-linecap="round"/>'
    return '<ellipse cx="120" cy="133" rx="4.4" ry="5.4" fill="{ink}"/>'


static func _hair(c: Dictionary) -> String:
    var cap := '<path d="M76 96 C76 56 164 56 164 96 C150 72 90 72 76 96 Z" fill="{hair}" stroke="{ink}" stroke-width="5" stroke-linejoin="round"/>'
    var shine := '<path d="M96 72 q26 -14 48 4" fill="none" stroke="{hairLight}" stroke-width="6" stroke-linecap="round" opacity="0.85"/>'
    var fringe := '<path d="M80 88 q26 -18 50 -11 q-20 7 -22 25 Z" fill="{hair}" stroke="{ink}" stroke-width="3" stroke-linejoin="round"/>'
    var tuft := '<path d="M118 58 q6 -18 16 -10 q-10 3 -8 12" fill="{hair}" stroke="{ink}" stroke-width="3" stroke-linejoin="round"/>'

    match String(c.get("style", "")):
        "bun":
            return (
                cap + fringe + shine + tuft
                + '<circle cx="120" cy="44" r="16" fill="{hair}" stroke="{ink}" stroke-width="4"/>'
                + '<rect x="110" y="52" width="20" height="10" rx="5" fill="{trim}" stroke="{ink}" stroke-width="2.5"/>'
            )
        "long":
            return (
                cap + fringe + shine
                + '<rect x="64" y="88" width="17" height="78" rx="8" fill="{hair}" stroke="{ink}" stroke-width="4"/>'
                + '<rect x="159" y="88" width="17" height="78" rx="8" fill="{hair}" stroke="{ink}" stroke-width="4"/>'
                + '<rect x="82" y="66" width="76" height="9" rx="4" fill="{trim}" stroke="{ink}" stroke-width="2.5"/>'
            )
        "cap":
            return (
                cap + fringe + shine
                + '<path d="M84 56 q36 -16 72 0 q-8 12 -36 12 q-28 0 -36 -12 Z" fill="{robeDark}" stroke="{ink}" stroke-width="3.5"/>'
            )
        "messy":
            return (
                cap + fringe + shine
                + '<path d="M82 62 l-12 -18 l15 6 l-4 -16 l14 14 Z" fill="{hair}" stroke="{ink}" stroke-width="3.5" stroke-linejoin="round"/>'
            )
        "band":
            return (
                cap + fringe + shine
                + '<rect x="74" y="72" width="92" height="12" rx="6" fill="{trim}" stroke="{ink}" stroke-width="3"/>'
                + '<circle cx="120" cy="78" r="4" fill="{accent}" stroke="{ink}" stroke-width="2"/>'
            )
        "ears":
            return (
                cap
                + '<path d="M82 62 l-10 -36 l30 20 Z" fill="{hair}" stroke="{ink}" stroke-width="4" stroke-linejoin="round"/>'
                + '<path d="M158 62 l10 -36 l-30 20 Z" fill="{hair}" stroke="{ink}" stroke-width="4" stroke-linejoin="round"/>'
                + '<path d="M84 56 l-5 -19 l16 11 Z" fill="{accent}" opacity="0.75"/>'
                + '<path d="M156 56 l5 -19 l-16 11 Z" fill="{accent}" opacity="0.75"/>'
                + fringe + shine
            )
        _:
            return cap + fringe + shine


static func _props(cast_key: String) -> String:
    match cast_key:
        "owner":
            return (
                '<g><rect x="78" y="216" width="38" height="24" rx="4" fill="#9C6B3F" stroke="{ink}" stroke-width="3"/>'
                + '<circle cx="85" cy="224" r="2.6" fill="{accent}"/><circle cx="95" cy="224" r="2.6" fill="{accent}"/>'
                + '<circle cx="105" cy="224" r="2.6" fill="{accent}"/><circle cx="85" cy="233" r="2.6" fill="{accent}"/>'
                + '<circle cx="95" cy="233" r="2.6" fill="{accent}"/><circle cx="105" cy="233" r="2.6" fill="{accent}"/>'
                + '<path d="M118 224 q10 -6 12 6 q0 12 -12 12" fill="none" stroke="{ink}" stroke-width="2" opacity="0.5"/></g>'
            )
        "alchemist":
            return (
                '<g><path d="M150 214 q12 -8 14 8 q0 22 -14 22 q-14 0 -14 -22 q0 -16 14 -8 Z" fill="#C8402F" stroke="{ink}" stroke-width="3"/>'
                + '<rect x="144" y="210" width="12" height="7" rx="3" fill="#9C6B3F" stroke="{ink}" stroke-width="2"/></g>'
            )
        "sword":
            return (
                '<g><rect x="162" y="150" width="14" height="110" rx="7" transform="rotate(9 169 205)" fill="#3A5A6E" stroke="{ink}" stroke-width="3"/>'
                + '<rect x="160" y="146" width="18" height="11" rx="5" fill="{accent}" stroke="{ink}" stroke-width="2.5"/>'
                + '<path d="M169 142 q-7 13 0 20 q7 -7 0 -20" fill="#C8402F" stroke="{ink}" stroke-width="2"/></g>'
            )
        "artificer":
            return (
                '<g><rect x="150" y="216" width="12" height="36" rx="3" fill="#9C8F82" stroke="{ink}" stroke-width="3"/>'
                + '<rect x="140" y="212" width="32" height="10" rx="4" fill="#9C6B3F" stroke="{ink}" stroke-width="3"/>'
                + '<rect x="62" y="200" width="18" height="10" rx="4" fill="{trim}" stroke="{ink}" stroke-width="2.5"/></g>'
            )
        "yao":
            return (
                '<g><path d="M150 228 q44 -10 28 -52 q-6 -18 -24 -14 q12 28 -10 42 Z" fill="{hair}" stroke="{ink}" stroke-width="4" stroke-linejoin="round"/>'
                + '<path d="M150 228 q32 -8 24 -32" fill="none" stroke="{accent}" stroke-width="5" stroke-linecap="round" opacity="0.85"/></g>'
            )
        "scattered":
            return (
                '<g><rect x="46" y="188" width="32" height="38" rx="7" fill="#87693F" stroke="{ink}" stroke-width="3"/>'
                + '<path d="M46 192 q16 -13 32 0" fill="none" stroke="{ink}" stroke-width="3"/></g>'
            )
        "owner_immortal", "owner_demon", "owner_ghost":
            return _props("owner")
        _:
            return ""


static func _body(cast_key: String) -> String:
    var svg := (
        '<g>'
        + '<rect x="104" y="202" width="18" height="66" rx="9" fill="{robeDark}" stroke="{ink}" stroke-width="3"/>'
        + '<rect x="128" y="202" width="18" height="66" rx="9" fill="{robeDark}" stroke="{ink}" stroke-width="3"/>'
        + '<ellipse cx="111" cy="280" rx="18" ry="9" fill="{boot}" stroke="{ink}" stroke-width="3"/>'
        + '<ellipse cx="137" cy="280" rx="18" ry="9" fill="{boot}" stroke="{ink}" stroke-width="3"/>'
        + '{props}'
        + '<path d="M86 140 C86 132 154 132 154 140 L166 210 Q120 224 74 210 Z" fill="url(#{id}-robe)" stroke="{ink}" stroke-width="5" stroke-linejoin="round"/>'
        + '<path d="M104 144 L120 176 L136 144 Z" fill="{inner}" stroke="{ink}" stroke-width="3" stroke-linejoin="round"/>'
        + '<path d="M104 144 L120 176" stroke="{trim}" stroke-width="6" stroke-linecap="round"/>'
        + '<path d="M136 144 L120 176" stroke="{trim}" stroke-width="6" stroke-linecap="round"/>'
        + '<path d="M140 140 L154 140 L166 210 Q150 214 138 214 Z" fill="{ink}" opacity="0.1"/>'
        + '<ellipse cx="78" cy="180" rx="15" ry="34" transform="rotate(8 78 180)" fill="{robeDark}" stroke="{ink}" stroke-width="4"/>'
        + '<ellipse cx="162" cy="172" rx="15" ry="34" transform="rotate(-13 162 172)" fill="{robeDark}" stroke="{ink}" stroke-width="4"/>'
        + '<circle cx="68" cy="214" r="10" fill="{skin}" stroke="{ink}" stroke-width="3"/>'
        + '<circle cx="174" cy="200" r="10" fill="{skin}" stroke="{ink}" stroke-width="3"/>'
        + '<rect x="82" y="186" width="76" height="15" rx="6" fill="{trim}" stroke="{ink}" stroke-width="3"/>'
        + '<circle cx="120" cy="193" r="7" fill="{accent}" stroke="{ink}" stroke-width="2.5"/>'
        + '<path d="M90 193 q7 -5 14 0 q7 -5 14 0" fill="none" stroke="{ink}" stroke-width="1.6" opacity="0.45"/>'
        + '<path d="M78 206 q21 10 42 10 q21 0 42 -10" fill="none" stroke="{ink}" stroke-width="2" opacity="0.35"/>'
        + '</g>'
    )
    return svg.replace("{props}", _props(cast_key))


static func _head(c: Dictionary) -> String:
    var svg := (
        '<g>'
        + '<rect x="106" y="130" width="28" height="18" fill="{skin}" stroke="{ink}" stroke-width="3"/>'
        + '<path d="M78 92 C78 60 162 60 162 92 C162 116 148 136 120 136 C92 136 78 116 78 92 Z" fill="url(#{id}-skin)" stroke="{ink}" stroke-width="5" stroke-linejoin="round"/>'
        + '<ellipse cx="86" cy="124" rx="9" ry="5.5" fill="#E98A7A" opacity="0.4"/>'
        + '<ellipse cx="154" cy="124" rx="9" ry="5.5" fill="#E98A7A" opacity="0.4"/>'
        + '{hair}'
        + '<path d="M78 100 q6 -14 14 -18" fill="none" stroke="{ink}" stroke-width="4" stroke-linecap="round"/>'
        + '<path d="M96 104 q8 -5 16 0" fill="none" stroke="{ink}" stroke-width="3" stroke-linecap="round" opacity="0.75"/>'
        + '<path d="M128 104 q8 -5 16 0" fill="none" stroke="{ink}" stroke-width="3" stroke-linecap="round" opacity="0.75"/>'
        + '{eyes}'
        + '<circle cx="120" cy="126" r="1.6" fill="{ink}" opacity="0.35"/>'
        + '{mouth}'
        + '</g>'
    )
    return svg.replace("{hair}", _hair(c))


# ────────────────────────── 店铺插画 ──────────────────────────

static func shop_svg(level: int) -> String:
    var lv := clampi(level, 1, 5)
    var planks_left := mini(6, 1 + lv)
    var planks_right := mini(6, lv)
    var lantern_count := maxi(0, lv - 1)
    var spots := [186, 534, 262, 458]
    var premium := lv >= 4
    var sign_fill := "#D9A441" if lv >= 5 else ("#B23A2A" if lv >= 3 else "#8C6239")
    var column_fill := "#B23A2A" if lv >= 3 else "#8C6239"

    var lanterns := ""
    for i in lantern_count:
        lanterns += _lantern(int(spots[i]), 44, lv >= 4)

    var upper := ""
    if lv >= 5:
        upper = '<rect x="150" y="6" width="420" height="26" rx="6" fill="#8C6239" stroke="{ink}" stroke-width="4"/>'
        for x in [164, 256, 348, 440, 500]:
            upper += '<rect x="%d" y="13" width="52" height="12" rx="2" fill="#E8B33D" opacity="0.5"/>' % int(x)

    var wall_lines := ""
    for i in 7:
        var x := 120 + i * 80
        wall_lines += '<line x1="%d" y1="34" x2="%d" y2="238" stroke="#CDB893" stroke-width="2"/>' % [x, x]

    var thatch := ""
    for i in 12:
        var x := 30 + i * 56
        thatch += '<path d="M%d 8 q14 16 28 0" fill="none" stroke="#3F5A4C" stroke-width="3"/>' % x

    var floor_lines := ""
    for i in 10:
        var y := 260 + i * 4
        floor_lines += '<line x1="0" y1="%d" x2="720" y2="%d" stroke="#5A3E28" stroke-width="1.5" opacity="0.5"/>' % [y, y]

    var premium_line := ""
    if premium:
        premium_line = '<rect x="200" y="253" width="320" height="11" rx="4" fill="none" stroke="#E8B33D" stroke-width="2"/>'

    var svg := """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 720 300" width="720" height="300">
<defs>
<linearGradient id="shop-sky" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="#E4D2B4"/>
<stop offset="1" stop-color="#C2A379"/>
</linearGradient>
<linearGradient id="shop-floor" x1="0" y1="0" x2="0" y2="1">
<stop offset="0" stop-color="#A1714A"/>
<stop offset="1" stop-color="#6E4A2C"/>
</linearGradient>
</defs>
<rect x="0" y="0" width="720" height="300" fill="url(#shop-sky)"/>
<path d="M0 120 L120 62 L240 120 L360 54 L480 118 L600 66 L720 120 L720 0 L0 0 Z" fill="#B9A384" opacity="0.55"/>
<path d="M0 132 L160 84 L330 132 L500 88 L720 134 L720 160 L0 160 Z" fill="#9DB29A" opacity="0.5"/>
{upper}
<rect x="24" y="18" width="672" height="236" rx="8" fill="#F2E4C8" stroke="{ink}" stroke-width="5"/>
<rect x="40" y="34" width="640" height="204" fill="#E6D3B0"/>
{wall_lines}
<rect x="46" y="18" width="26" height="236" fill="{column_fill}" stroke="{ink}" stroke-width="4"/>
<rect x="648" y="18" width="26" height="236" fill="{column_fill}" stroke="{ink}" stroke-width="4"/>
<rect x="40" y="76" width="38" height="10" rx="3" fill="#E8B33D" opacity="0.85"/>
<rect x="642" y="76" width="38" height="10" rx="3" fill="#E8B33D" opacity="0.85"/>
<rect x="18" y="8" width="684" height="30" rx="6" fill="#5F7A6B" stroke="{ink}" stroke-width="4"/>
{thatch}
<rect x="246" y="52" width="228" height="60" rx="7" fill="{sign_fill}" stroke="#E8B33D" stroke-width="5"/>
<rect x="486" y="122" width="150" height="96" rx="6" fill="#A9C3CE" stroke="{ink}" stroke-width="4"/>
<path d="M486 178 l42 -28 l36 22 l32 -28 l40 32 L636 220 L486 220 Z" fill="#8FB6A8" opacity="0.9"/>
<path d="M486 196 l48 -18 l38 14 l42 -20 l42 22 L636 220 L486 220 Z" fill="#5E8B78" opacity="0.9"/>
<rect x="520" y="124" width="6" height="92" fill="#6E4A2C" stroke="{ink}" stroke-width="2"/>
<rect x="596" y="124" width="6" height="92" fill="#6E4A2C" stroke="{ink}" stroke-width="2"/>
<rect x="486" y="168" width="150" height="6" fill="#6E4A2C" stroke="{ink}" stroke-width="2"/>
{shelves}
{lanterns}
<rect x="0" y="254" width="720" height="46" fill="url(#shop-floor)"/>
{floor_lines}
<rect x="232" y="206" width="256" height="34" rx="8" fill="#B23A2A" stroke="{ink}" stroke-width="4"/>
<rect x="240" y="212" width="240" height="7" rx="3" fill="#8C2A1E"/>
<rect x="216" y="240" width="288" height="13" rx="5" fill="#B23A2A" stroke="{ink}" stroke-width="3"/>
<rect x="200" y="253" width="320" height="11" rx="4" fill="#A1714A" stroke="{ink}" stroke-width="3" opacity="0.95"/>
{premium_line}
</svg>"""

    var shelves := _shelf(40, planks_left) + _shelf(164, planks_right)
    var values := {
        "ink": INK,
        "upper": upper,
        "wall_lines": wall_lines,
        "column_fill": column_fill,
        "thatch": thatch,
        "sign_fill": sign_fill,
        "shelves": shelves,
        "lanterns": lanterns,
        "floor_lines": floor_lines,
        "premium_line": premium_line,
    }
    return _fill(svg, values)


static func _lantern(x: int, y: int, lit: bool) -> String:
    var body_fill := "#D94B36" if lit else "#B0563F"
    return (
        '<line x1="%d" y1="26" x2="%d" y2="%d" stroke="{ink}" stroke-width="3"/>'
        + '<ellipse cx="%d" cy="%d" rx="15" ry="19" fill="%s" stroke="{ink}" stroke-width="3"/>'
        + '<rect x="%d" y="%d" width="28" height="5" rx="2" fill="#E8B33D" opacity="0.9"/>'
        + '<rect x="%d" y="%d" width="12" height="8" rx="3" fill="#E8B33D" stroke="{ink}" stroke-width="2"/>'
    ) % [x, x, y, x, y + 17, body_fill, x - 14, y + 2, x - 6, y + 34]


static func _shelf(x: int, planks: int) -> String:
    var height := 20 * planks + 14
    var items := ""
    for i in planks:
        var y := 122 + i * 20
        items += '<rect x="%d" y="%d" width="92" height="6" fill="#7A5334"/>' % [x + 10, y]
        items += '<rect x="%d" y="%d" width="13" height="12" rx="2" fill="#C8402F"/>' % [x + 18, y - 12]
        items += '<rect x="%d" y="%d" width="11" height="14" rx="2" fill="#4FB3A8"/>' % [x + 42, y - 14]
        items += '<rect x="%d" y="%d" width="13" height="11" rx="2" fill="#E8B33D"/>' % [x + 68, y - 11]
    return (
        '<rect x="%d" y="110" width="112" height="%d" rx="7" fill="#A1714A" stroke="{ink}" stroke-width="4"/>'
        + '<rect x="%d" y="117" width="98" height="%d" rx="4" fill="#5A3E28"/>'
        + items
    ) % [x, height, x + 7, height - 14]


# ────────────────────────── 货品图标 ──────────────────────────

static func goods_icon_svg(category: String, rarity: String) -> String:
    var border: String = String(RARITY_BORDER.get(rarity, RARITY_BORDER["common"]))
    var glyph: String = String(CATEGORY_GLYPH.get(
        category, '<circle cx="20" cy="20" r="9" fill="#9C8F82" stroke="{ink}" stroke-width="2.5"/>',
    ))
    var svg := (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40" width="40" height="40">'
        + '<rect x="1.5" y="1.5" width="37" height="37" rx="7" fill="#2B2521" stroke="{border}" stroke-width="3"/>'
        + glyph
        + '</svg>'
    )
    return svg.replace("{border}", border).replace("{ink}", INK)
