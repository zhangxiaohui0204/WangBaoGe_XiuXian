/**
 * 万宝阁 Web 验证版 · 立绘层（梦幻西游 Q 版取向）
 *
 * 全部为 SVG 字符串，零图片依赖。相比 M1：
 *   - 头更大、眼睛三层（眼白 + 黑瞳 + 高光）、发丝分层、服装开襟、微侧身
 *   - 每个部件是独立的 <g class="...">，交给 CSS 做呼吸 / 眨眼 / 点头动画
 *   - 5 组表情预置在同一张图里，靠 [data-mood] 切换，不重建节点（否则动画会断）
 */

const INK = "#2B2320";
const GOLD = "#E8B33D";

const RARITY_BORDER = {
  common: "#EFE7DA",
  fine: "#5FA85A",
  rare: "#3F7FC4",
  epic: "#7B5CD6",
  legend: "#E8B33D",
};

const MOODS = ["happy", "thinking", "angry", "confused", "ashamed"];

// ────────────────────────── 角色配置 ──────────────────────────

const CAST = {
  owner: {
    skin: "#F8DCC4", skinShade: "#E8C4A8",
    hair: "#2B2320", hairHi: "#4A413C",
    robe: "#F4EFE4", robeShade: "#DCD2C2", inner: "#E8E0D2",
    trim: "#C8402F", boot: "#3A2E26", accent: GOLD,
    style: "bun",
  },
  scattered: {
    skin: "#ECCBAB", skinShade: "#D8B292",
    hair: "#3B2E25", hairHi: "#5A4838",
    robe: "#9A8058", robeShade: "#7A6343", inner: "#C7B08A",
    trim: "#6B5540", boot: "#4A3B2A", accent: "#A98B5F",
    style: "messy",
  },
  alchemist: {
    skin: "#F3D6BB", skinShade: "#DCB695",
    hair: "#2B2320", hairHi: "#4A413C",
    robe: "#4E6355", robeShade: "#3A4A40", inner: "#D8CBA8",
    trim: "#C8402F", boot: "#2F3A32", accent: "#8FA98F",
    style: "cap",
  },
  sword: {
    skin: "#FBE3CD", skinShade: "#E6C4A8",
    hair: "#221F1E", hairHi: "#494240",
    robe: "#F2EDE0", robeShade: "#D6D0C1", inner: "#E6EDF0",
    trim: "#3A5A6E", boot: "#2A3A45", accent: "#9FC4D4",
    style: "long",
  },
  artificer: {
    skin: "#EDC4A3", skinShade: "#D4A882",
    hair: "#4A3B2A", hairHi: "#6E5840",
    robe: "#7A5334", robeShade: "#5A3D26", inner: "#C9A87F",
    trim: "#C98A3E", boot: "#3A2A1E", accent: "#C9A87F",
    style: "band",
  },
  yao: {
    skin: "#FBE0CE", skinShade: "#E7C3AC",
    hair: "#D6CEC2", hairHi: "#F2EDE6",
    robe: "#F1EADB", robeShade: "#D9D0C0", inner: "#E6DDF2",
    trim: "#7B5CD6", boot: "#4A3B62", accent: "#B49BF0",
    style: "ears",
  },
};

// ────────────────────────── 五官 ──────────────────────────

const EYE_X = [90, 130];
const EYE_Y = 112;

function eyesGroup(mood) {
  const [lx, rx] = EYE_X;

  if (mood === "happy") {
    return `
      <path d="M${lx - 11} ${EYE_Y} q11 -12 22 0" fill="none" stroke="${INK}" stroke-width="4.5" stroke-linecap="round"/>
      <path d="M${rx - 11} ${EYE_Y} q11 -12 22 0" fill="none" stroke="${INK}" stroke-width="4.5" stroke-linecap="round"/>`;
  }

  if (mood === "thinking") {
    return `
      <path d="M${lx - 12} ${EYE_Y - 6} h24" stroke="${INK}" stroke-width="4" stroke-linecap="round" opacity="0.35"/>
      <ellipse cx="${lx + 2}" cy="${EYE_Y + 1}" rx="9" ry="6.5" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${lx + 6}" cy="${EYE_Y + 1}" r="4.2" fill="${INK}"/>
      <circle cx="${lx + 7.5}" cy="${EYE_Y - 1}" r="1.6" fill="#FFFFFF"/>
      <path d="M${lx - 12} ${EYE_Y - 6} h24" stroke="${INK}" stroke-width="4.5" stroke-linecap="round"/>
      <ellipse cx="${rx}" cy="${EYE_Y + 1}" rx="9" ry="6.5" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${rx + 4}" cy="${EYE_Y + 1}" r="4.2" fill="${INK}"/>
      <circle cx="${rx + 5.5}" cy="${EYE_Y - 1}" r="1.6" fill="#FFFFFF"/>
      <path d="M${rx - 12} ${EYE_Y - 6} h24" stroke="${INK}" stroke-width="4.5" stroke-linecap="round"/>`;
  }

  if (mood === "angry") {
    return `
      <path d="M${lx - 12} ${EYE_Y - 14} l24 9" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
      <path d="M${rx + 12} ${EYE_Y - 14} l-24 9" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
      <ellipse cx="${lx}" cy="${EYE_Y + 2}" rx="8.5" ry="6" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${lx}" cy="${EYE_Y + 2}" r="4" fill="${INK}"/>
      <ellipse cx="${rx}" cy="${EYE_Y + 2}" rx="8.5" ry="6" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${rx}" cy="${EYE_Y + 2}" r="4" fill="${INK}"/>`;
  }

  if (mood === "ashamed") {
    return `
      <path d="M${lx - 11} ${EYE_Y + 4} q11 8 22 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>
      <path d="M${rx - 11} ${EYE_Y + 4} q11 8 22 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }

  // confused
  return `
    <ellipse cx="${lx}" cy="${EYE_Y}" rx="10.5" ry="9.5" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
    <circle cx="${lx + 2}" cy="${EYE_Y + 1}" r="5.6" fill="${INK}"/>
    <circle cx="${lx + 4}" cy="${EYE_Y - 2}" r="2.2" fill="#FFFFFF"/>
    <ellipse cx="${rx}" cy="${EYE_Y}" rx="7" ry="7" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
    <circle cx="${rx}" cy="${EYE_Y}" r="3.4" fill="${INK}"/>
    <circle cx="${rx + 1}" cy="${EYE_Y - 2}" r="1.4" fill="#FFFFFF"/>`;
}

function mouthGroup(mood) {
  if (mood === "happy") {
    return `<path d="M100 130 q10 13 20 0" fill="#C8402F" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>`;
  }
  if (mood === "thinking") {
    return `<path d="M103 135 h14" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }
  if (mood === "angry") {
    return `<path d="M100 137 q10 -9 20 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }
  if (mood === "ashamed") {
    return `<path d="M103 134 q7 5 14 0" fill="none" stroke="${INK}" stroke-width="3.5" stroke-linecap="round"/>`;
  }
  return `<ellipse cx="110" cy="134" rx="4.2" ry="5.2" fill="${INK}"/>`;
}

function faceGroups() {
  return `
    <g class="eye-layer">
      ${MOODS.map((mood) => `<g class="eyes eyes-${mood}">${eyesGroup(mood)}</g>`).join("")}
    </g>
    <path d="M110 120 q3 5 0 8" fill="none" stroke="${INK}" stroke-width="2.5" stroke-linecap="round" opacity="0.5"/>
    <g class="mouth-layer">
      ${MOODS.map((mood) => `<g class="mood-mouth mouth-${mood}">${mouthGroup(mood)}</g>`).join("")}
    </g>`;
}

// ────────────────────────── 头发 ──────────────────────────

function hairFor(c) {
  const back = `<path d="M60 100 C60 42 160 42 160 100 C160 128 154 142 148 148 L72 148 C66 142 60 128 60 100 Z" fill="${c.hair}"/>`;
  const cap = `<path d="M62 106 C62 48 158 48 158 106 C148 80 72 80 62 106 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>`;
  const fringe = `<path d="M68 94 q24 -20 46 -14 q-18 8 -20 24 Z" fill="${c.hair}" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>`;
  const shine = `<path d="M84 62 q26 -12 46 6" fill="none" stroke="${c.hairHi}" stroke-width="5" stroke-linecap="round" opacity="0.85"/>`;

  switch (c.style) {
    case "bun":
      return `${back}
        <circle cx="110" cy="42" r="15" fill="${c.hair}" stroke="${INK}" stroke-width="4"/>
        <rect x="101" y="50" width="18" height="9" rx="4" fill="${c.trim}" stroke="${INK}" stroke-width="2.5"/>
        ${cap}${fringe}${shine}`;
    case "long":
      return `${back}
        <rect x="52" y="98" width="16" height="72" rx="8" fill="${c.hair}" stroke="${INK}" stroke-width="4"/>
        <rect x="152" y="98" width="16" height="72" rx="8" fill="${c.hair}" stroke="${INK}" stroke-width="4"/>
        ${cap}${fringe}${shine}
        <rect x="68" y="60" width="84" height="8" rx="4" fill="${c.trim}" stroke="${INK}" stroke-width="2.5"/>`;
    case "cap":
      return `${cap}${fringe}${shine}
        <rect x="76" y="52" width="68" height="12" rx="6" fill="${c.robeShade}" stroke="${INK}" stroke-width="3"/>`;
    case "messy":
      return `${back}${cap}
        <path d="M66 62 l-10 -16 l12 5 l-3 -14 l13 12 Z" fill="${c.hair}" stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"/>
        ${fringe}${shine}`;
    case "band":
      return `${cap}${fringe}${shine}
        <rect x="60" y="74" width="100" height="11" rx="5" fill="${c.trim}" stroke="${INK}" stroke-width="3"/>`;
    case "ears":
      return `${back}
        <path d="M74 56 l-8 -34 l28 18 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M146 56 l8 -34 l-28 18 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M74 52 l-4 -18 l14 10 Z" fill="${c.accent}" opacity="0.7"/>
        <path d="M146 52 l4 -18 l-14 10 Z" fill="${c.accent}" opacity="0.7"/>
        ${cap}${fringe}${shine}`;
    default:
      return `${cap}${fringe}${shine}`;
  }
}

// ────────────────────────── 身体与配饰 ──────────────────────────

function propsFor(key, c) {
  switch (key) {
    case "owner":
      return `<g class="prop">
        <rect x="72" y="228" width="34" height="22" rx="4" fill="#8B5A3C" stroke="${INK}" stroke-width="3"/>
        <circle cx="79" cy="235" r="2.4" fill="${GOLD}"/><circle cx="88" cy="235" r="2.4" fill="${GOLD}"/><circle cx="97" cy="235" r="2.4" fill="${GOLD}"/>
        <circle cx="79" cy="243" r="2.4" fill="${GOLD}"/><circle cx="88" cy="243" r="2.4" fill="${GOLD}"/><circle cx="97" cy="243" r="2.4" fill="${GOLD}"/>
      </g>`;
    case "alchemist":
      return `<g class="prop">
        <path d="M136 224 q11 -7 13 7 q0 20 -13 20 q-13 0 -13 -20 q0 -14 13 -7 Z" fill="#C8402F" stroke="${INK}" stroke-width="3"/>
        <rect x="131" y="220" width="10" height="6" rx="3" fill="#8B5A3C"/>
      </g>`;
    case "sword":
      return `<g class="prop">
        <rect x="150" y="176" width="13" height="96" rx="6" transform="rotate(10 156 224)" fill="#3A5A6E" stroke="${INK}" stroke-width="3"/>
        <rect x="148" y="172" width="17" height="10" rx="4" fill="${GOLD}" stroke="${INK}" stroke-width="2.5"/>
        <path d="M156 168 q-6 12 0 18 q6 -6 0 -18" fill="#C8402F" stroke="${INK}" stroke-width="2"/>
      </g>`;
    case "artificer":
      return `<g class="prop">
        <rect x="120" y="228" width="11" height="34" rx="3" fill="#9C8F82" stroke="${INK}" stroke-width="3"/>
        <rect x="110" y="224" width="30" height="9" rx="4" fill="#8B5A3C" stroke="${INK}" stroke-width="3"/>
        <rect x="46" y="216" width="16" height="9" rx="4" fill="#C98A3E" stroke="${INK}" stroke-width="2.5"/>
      </g>`;
    case "yao":
      return `<g class="prop">
        <path d="M150 244 q40 -8 26 -46 q-5 -16 -21 -13 q11 26 -9 38 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M150 244 q30 -6 24 -28" fill="none" stroke="${c.accent}" stroke-width="5" stroke-linecap="round" opacity="0.8"/>
      </g>`;
    case "scattered":
      return `<g class="prop">
        <rect x="34" y="196" width="30" height="34" rx="6" fill="#7A6343" stroke="${INK}" stroke-width="3"/>
        <path d="M34 200 q15 -12 30 0" fill="none" stroke="${INK}" stroke-width="3"/>
      </g>`;
    default:
      return "";
  }
}

function bodyFor(key, c) {
  return `
    <g class="body-layer">
      <rect x="92" y="248" width="15" height="30" rx="7" fill="${c.skinShade}" stroke="${INK}" stroke-width="3"/>
      <rect x="113" y="248" width="15" height="30" rx="7" fill="${c.skinShade}" stroke="${INK}" stroke-width="3"/>
      <ellipse cx="99" cy="282" rx="15" ry="8" fill="${c.boot}" stroke="${INK}" stroke-width="3"/>
      <ellipse cx="121" cy="282" rx="15" ry="8" fill="${c.boot}" stroke="${INK}" stroke-width="3"/>

      ${propsFor(key, c)}

      <path d="M74 162 C74 152 146 152 146 162 L160 258 Q110 274 60 258 Z" fill="${c.robe}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
      <path d="M96 164 L110 200 L124 164 Z" fill="${c.inner}" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>
      <path d="M96 164 L110 200" stroke="${c.trim}" stroke-width="5" stroke-linecap="round"/>
      <path d="M124 164 L110 200" stroke="${c.trim}" stroke-width="5" stroke-linecap="round"/>

      <path d="M74 164 q-20 28 -15 64 q17 14 36 3 q-9 -36 6 -60 Z" fill="${c.robeShade}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
      <path d="M146 164 q20 28 15 64 q-17 14 -36 3 q9 -36 -6 -60 Z" fill="${c.robeShade}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
      <circle cx="62" cy="232" r="10" fill="${c.skin}" stroke="${INK}" stroke-width="3"/>
      <circle cx="158" cy="232" r="10" fill="${c.skin}" stroke="${INK}" stroke-width="3"/>

      <rect x="70" y="212" width="80" height="16" rx="6" fill="${c.trim}" stroke="${INK}" stroke-width="3"/>
      <circle cx="110" cy="220" r="7.5" fill="${c.accent}" stroke="${INK}" stroke-width="2.5"/>
    </g>`;
}

function headFor(c) {
  return `
    <g class="head-layer">
      <rect x="100" y="140" width="20" height="24" fill="${c.skinShade}" stroke="${INK}" stroke-width="3"/>
      <ellipse cx="110" cy="104" rx="48" ry="46" fill="${c.skin}" stroke="${INK}" stroke-width="4"/>
      <ellipse cx="72" cy="126" rx="8" ry="5" fill="#E98A7A" opacity="0.45"/>
      <ellipse cx="148" cy="126" rx="8" ry="5" fill="#E98A7A" opacity="0.45"/>
      ${hairFor(c)}
      ${faceGroups()}
    </g>`;
}

/**
 * 生成一张人物立绘。mood 只写进 data-mood，CSS 负责显示哪组眼睛/嘴。
 * 节点建好之后不要再重建，否则动画会被重置。
 */
export function portraitSvg(castKey, mood = "happy") {
  const cast = CAST[castKey] ?? CAST.scattered;
  return `<svg viewBox="0 0 220 300" class="art art-person" data-mood="${mood}" preserveAspectRatio="xMidYMax meet" role="img">
    <ellipse cx="110" cy="290" rx="54" ry="9" fill="rgba(0,0,0,0.3)"/>
    ${bodyFor(castKey, cast)}
    ${headFor(cast)}
  </svg>`;
}

// ────────────────────────── 店铺 ──────────────────────────

function lantern(x, y, lit) {
  return `<line x1="${x}" y1="0" x2="${x}" y2="${y}" stroke="${INK}" stroke-width="3"/>
    <ellipse cx="${x}" cy="${y + 16}" rx="14" ry="18" fill="${lit ? "#D94836" : "#7A3B33"}" stroke="${INK}" stroke-width="3"/>
    <rect x="${x - 13}" y="${y + 2}" width="26" height="5" rx="2" fill="${GOLD}" opacity="0.85"/>
    <rect x="${x - 6}" y="${y + 32}" width="12" height="8" rx="3" fill="${GOLD}" stroke="${INK}" stroke-width="2"/>`;
}

function shelf(x, planks, premium) {
  const height = 22 * planks + 14;
  let items = "";
  for (let i = 0; i < planks; i += 1) {
    const y = 106 + i * 22;
    items += `<rect x="${x + 10}" y="${y}" width="92" height="6" fill="#5E3A24"/>`;
    items += `<rect x="${x + 18}" y="${y - 12}" width="13" height="12" rx="2" fill="#C8402F"/>`;
    items += `<rect x="${x + 42}" y="${y - 14}" width="11" height="14" rx="2" fill="#4FB3A8"/>`;
    items += `<rect x="${x + 68}" y="${y - 11}" width="13" height="11" rx="2" fill="${GOLD}"/>`;
  }
  const frame = premium ? "#B08840" : "#8B5A3C";
  return `<rect x="${x}" y="94" width="112" height="${height}" rx="7" fill="${frame}" stroke="${INK}" stroke-width="4"/>
    <rect x="${x + 6}" y="100" width="100" height="${height - 12}" rx="4" fill="#3B2B21"/>${items}`;
}

export function shopSvg(level) {
  const lv = Math.min(5, Math.max(1, Math.floor(Number(level) || 1)));
  const planksLeft = Math.min(6, 1 + lv);
  const planksRight = Math.min(6, lv);
  const lanternCount = Math.max(0, lv - 1);
  const spots = [232, 488, 300, 420];
  const premium = lv >= 4;
  const signFill = lv >= 5 ? "#B08840" : lv >= 3 ? "#8B5A3C" : "#6F5A43";
  const signStroke = lv >= 3 ? GOLD : INK;
  const counterFill = lv >= 4 ? "#9C6B3F" : "#8B5A3C";

  let lanterns = "";
  for (let i = 0; i < lanternCount; i += 1) lanterns += lantern(spots[i], 42, lv >= 4);
  for (let i = 0; i < lanternCount; i += 1) lanterns += lantern(258 + i * 62, 30, lv >= 4);

  const upper = lv >= 5
    ? `<rect x="180" y="4" width="360" height="26" rx="6" fill="#3B2B21" stroke="${INK}" stroke-width="4"/>
       ${[192, 268, 344, 420].map((x) => `<rect x="${x}" y="11" width="56" height="12" fill="${GOLD}" opacity="0.45"/>`).join("")}`
    : "";

  const cracks = lv <= 2
    ? `<path d="M60 120 l10 26 l-6 18" fill="none" stroke="#5A4B3F" stroke-width="2" opacity="0.7"/>
       <path d="M660 96 l-12 30 l8 20" fill="none" stroke="#5A4B3F" stroke-width="2" opacity="0.7"/>`
    : "";

  return `<svg viewBox="0 0 720 300" class="art art-shop" preserveAspectRatio="xMidYMid slice" role="img">
    <rect x="0" y="0" width="720" height="300" fill="#3B2E26"/>
    <rect x="0" y="0" width="720" height="240" fill="#3A2E26"/>
    ${upper}
    <rect x="24" y="14" width="672" height="226" rx="10" fill="#443528" stroke="${INK}" stroke-width="5"/>
    <rect x="44" y="34" width="632" height="186" rx="6" fill="#4E3C2D"/>
    ${cracks}

    <rect x="248" y="18" width="224" height="62" rx="8" fill="${signFill}" stroke="${signStroke}" stroke-width="5"/>
    <text x="360" y="63" text-anchor="middle" font-size="34" font-family="'Microsoft YaHei','PingFang SC',sans-serif" font-weight="700" fill="${GOLD}" letter-spacing="7">万宝阁</text>

    <rect x="486" y="96" width="176" height="92" rx="6" fill="#7FA3B8" stroke="${INK}" stroke-width="4"/>
    <path d="M486 152 l44 -30 l38 24 l34 -30 l44 34 L652 188 L486 188 Z" fill="#8FB6A8" opacity="0.85"/>
    <path d="M486 170 l50 -20 l40 16 l44 -22 l42 24 L652 188 L486 188 Z" fill="#5E8B78" opacity="0.9"/>
    <rect x="520" y="98" width="7" height="88" fill="#4E3C2D" stroke="${INK}" stroke-width="2"/>
    <rect x="620" y="98" width="7" height="88" fill="#4E3C2D" stroke="${INK}" stroke-width="2"/>
    <rect x="486" y="140" width="176" height="7" fill="#4E3C2D" stroke="${INK}" stroke-width="2"/>

    ${shelf(30, planksLeft, premium)}
    ${shelf(154, planksRight, premium)}
    ${lanterns}

    <rect x="228" y="206" width="264" height="34" rx="8" fill="${counterFill}" stroke="${INK}" stroke-width="4"/>
    <rect x="236" y="212" width="248" height="7" rx="3" fill="#6B4230"/>
    <rect x="212" y="240" width="296" height="12" rx="5" fill="${counterFill}" stroke="${INK}" stroke-width="3"/>
    <rect x="196" y="252" width="328" height="10" rx="4" fill="${counterFill}" stroke="${INK}" stroke-width="3" opacity="0.9"/>
  </svg>`;
}

// ────────────────────────── 货品图标 ──────────────────────────

export function goodsIconSvg(category, rarity) {
  const border = RARITY_BORDER[rarity] ?? RARITY_BORDER.common;
  let glyph = "";

  switch (category) {
    case "pill":
      glyph = `<circle cx="20" cy="21" r="9.5" fill="#C8402F" stroke="${INK}" stroke-width="2.5"/>
        <circle cx="17" cy="18" r="3.2" fill="#F6C9B8" opacity="0.9"/>`;
      break;
    case "talisman":
      glyph = `<rect x="12" y="9" width="16" height="22" rx="2" fill="${GOLD}" stroke="${INK}" stroke-width="2.5"/>
        <path d="M16 15 h8 M16 20 h8 M16 25 h5" stroke="${INK}" stroke-width="1.8" stroke-linecap="round"/>`;
      break;
    case "weapon":
      glyph = `<path d="M20 7 l4 6 v12 l-4 8 l-4 -8 V13 Z" fill="#CFD8DE" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/>
        <rect x="14" y="25" width="12" height="3" fill="#8B5A3C"/>`;
      break;
    case "artifact":
      glyph = `<path d="M20 9 q9 0 9 10 q0 11 -9 11 q-9 0 -9 -11 q0 -10 9 -10 Z" fill="#4FB3A8" stroke="${INK}" stroke-width="2.5"/>
        <rect x="13" y="29" width="14" height="4" rx="2" fill="#8B5A3C"/>`;
      break;
    case "beast":
      glyph = `<ellipse cx="20" cy="22" rx="9" ry="11" fill="#7B5CD6" stroke="${INK}" stroke-width="2.5"/>
        <path d="M14 22 q6 -6 12 0" fill="none" stroke="#EFE7DA" stroke-width="2.5"/>`;
      break;
    default:
      glyph = `<circle cx="20" cy="20" r="9" fill="#9C8F82" stroke="${INK}" stroke-width="2.5"/>`;
  }

  return `<svg viewBox="0 0 40 40" class="art art-icon" role="img">
    <rect x="1.5" y="1.5" width="37" height="37" rx="7" fill="#2B2521" stroke="${border}" stroke-width="3"/>
    ${glyph}
  </svg>`;
}