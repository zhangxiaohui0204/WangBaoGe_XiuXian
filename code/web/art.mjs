/**
 * 万宝阁 Web 验证版 · 立绘层
 *
 * 全部用 SVG 字符串拼出来（不依赖任何图片文件 / 网络）。
 * 风格沿用 GDD §2：Q 版三头身、4px 深色描边、扁平色块、国风低饱和底 + 灵光点缀。
 * 同一角色切换表情靠重新生成（mood 参数），不额外维护表情图。
 */

const INK = "#2B2320";
const SHADOW = "rgba(0,0,0,0.28)";

const RARITY_BORDER = {
  common: "#EFE7DA",
  fine: "#5FA85A",
  rare: "#3F7FC4",
  epic: "#7B5CD6",
  legend: "#E8B33D",
};

// ────────────────────────── 角色 ──────────────────────────

const CAST = {
  owner: {
    skin: "#F6D9C0",
    hair: "#2B2320",
    robe: "#F2EFE6",
    robeShade: "#DCD3C3",
    trim: "#C8402F",
    hairStyle: "bun",
  },
  scattered: {
    skin: "#E8C4A8",
    hair: "#3A2E26",
    robe: "#8B7355",
    robeShade: "#6F5A43",
    trim: "#A98B5F",
    hairStyle: "messy",
  },
  alchemist: {
    skin: "#F1D2B8",
    hair: "#2B2320",
    robe: "#4A5D52",
    robeShade: "#394A40",
    trim: "#C8402F",
    hairStyle: "cap",
  },
  sword: {
    skin: "#F8DFC8",
    hair: "#22201F",
    robe: "#EFEADE",
    robeShade: "#D5CFC0",
    trim: "#3A5A6E",
    hairStyle: "long",
  },
  artificer: {
    skin: "#E8BFA0",
    hair: "#4A3B2A",
    robe: "#6B4A32",
    robeShade: "#54392A",
    trim: "#8B5A3C",
    hairStyle: "band",
  },
  yao: {
    skin: "#F7DECC",
    hair: "#CFC7BC",
    robe: "#EFE7DA",
    robeShade: "#D9D0C2",
    trim: "#7B5CD6",
    hairStyle: "ears",
  },
};

function eyesFor(mood, left, right, y) {
  switch (mood) {
    case "happy":
      return `
        <path d="M${left - 10} ${y} q10 -13 20 0" fill="none" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
        <path d="M${right - 10} ${y} q10 -13 20 0" fill="none" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>`;
    case "thinking":
      return `
        <path d="M${left - 10} ${y - 2} h20" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
        <path d="M${right - 10} ${y - 2} h20" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
        <circle cx="${right + 4}" cy="${y + 7}" r="4" fill="${INK}"/>`;
    case "angry":
      return `
        <path d="M${left - 12} ${y - 8} l22 9" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
        <path d="M${right + 12} ${y - 8} l-22 9" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
        <circle cx="${left}" cy="${y + 6}" r="4.5" fill="${INK}"/>
        <circle cx="${right}" cy="${y + 6}" r="4.5" fill="${INK}"/>`;
    case "ashamed":
      return `
        <path d="M${left - 10} ${y + 4} q10 10 20 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>
        <path d="M${right - 10} ${y + 4} q10 10 20 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
    default: // confused
      return `
        <circle cx="${left}" cy="${y}" r="7" fill="${INK}"/>
        <circle cx="${right}" cy="${y + 2}" r="4.5" fill="${INK}"/>`;
  }
}

function mouthFor(mood) {
  switch (mood) {
    case "happy":
      return `<path d="M91 112 q9 11 18 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
    case "thinking":
      return `<circle cx="100" cy="114" r="3.2" fill="${INK}"/>`;
    case "angry":
      return `<path d="M90 117 q10 -9 20 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
    case "ashamed":
      return `<path d="M94 116 q6 5 12 0" fill="none" stroke="${INK}" stroke-width="3.5" stroke-linecap="round"/>`;
    default:
      return `<path d="M93 113 q7 4 14 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }
}

function blushFor(mood) {
  if (mood === "happy" || mood === "ashamed") {
    return `
      <ellipse cx="70" cy="104" rx="9" ry="5" fill="#E98A7A" opacity="0.5"/>
      <ellipse cx="130" cy="104" rx="9" ry="5" fill="#E98A7A" opacity="0.5"/>`;
  }
  return "";
}

function hairFor(style, color) {
  const cap = `<path d="M56 92 C56 44 144 44 144 92 C130 72 70 72 56 92 Z" fill="${color}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>`;
  switch (style) {
    case "bun":
      return `<circle cx="100" cy="32" r="15" fill="${color}" stroke="${INK}" stroke-width="4"/>${cap}`;
    case "messy":
      return `${cap}<path d="M60 60 l-10 -14 l10 4 l-4 -12 l12 10 Z" fill="${color}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>`;
    case "cap":
      return `${cap}<rect x="62" y="40" width="76" height="14" rx="7" fill="${color}" stroke="${INK}" stroke-width="4"/>`;
    case "long":
      return `${cap}
        <rect x="48" y="84" width="14" height="52" rx="7" fill="${color}" stroke="${INK}" stroke-width="4"/>
        <rect x="138" y="84" width="14" height="52" rx="7" fill="${color}" stroke="${INK}" stroke-width="4"/>`;
    case "band":
      return `${cap}<rect x="58" y="58" width="84" height="10" rx="5" fill="#C8402F" stroke="${INK}" stroke-width="3"/>`;
    case "ears":
      return `${cap}
        <path d="M72 48 l-6 -30 l24 16 Z" fill="${color}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M128 48 l6 -30 l-24 16 Z" fill="${color}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <rect x="48" y="84" width="14" height="58" rx="7" fill="${color}" stroke="${INK}" stroke-width="4"/>`;
    default:
      return cap;
  }
}

function extraFor(style) {
  switch (style) {
    case "owner":
      // 腰间算盘
      return `<rect x="72" y="200" width="34" height="22" rx="4" fill="#8B5A3C" stroke="${INK}" stroke-width="3"/>
        <circle cx="79" cy="207" r="2.4" fill="#E8B33D"/><circle cx="88" cy="207" r="2.4" fill="#E8B33D"/><circle cx="97" cy="207" r="2.4" fill="#E8B33D"/>
        <circle cx="79" cy="215" r="2.4" fill="#E8B33D"/><circle cx="88" cy="215" r="2.4" fill="#E8B33D"/><circle cx="97" cy="215" r="2.4" fill="#E8B33D"/>`;
    case "alchemist":
      // 腰间葫芦
      return `<path d="M132 196 q10 -6 12 6 q0 18 -12 18 q-12 0 -12 -18 q0 -12 12 -6 Z" fill="#C8402F" stroke="${INK}" stroke-width="3"/>`;
    case "sword":
      // 背后剑鞘
      return `<rect x="140" y="150" width="12" height="86" rx="6" transform="rotate(12 146 193)" fill="#3A5A6E" stroke="${INK}" stroke-width="3"/>
        <rect x="138" y="146" width="16" height="10" rx="4" fill="#E8B33D" stroke="${INK}" stroke-width="3"/>`;
    case "artificer":
      // 腰挂工具
      return `<rect x="128" y="198" width="10" height="30" rx="3" fill="#9C8F82" stroke="${INK}" stroke-width="3"/>
        <rect x="118" y="196" width="26" height="8" rx="4" fill="#8B5A3C" stroke="${INK}" stroke-width="3"/>`;
    case "yao":
      // 尾巴
      return `<path d="M138 232 q34 -6 22 -40 q-4 -14 -18 -12 q10 22 -8 32 Z" fill="#CFC7BC" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>`;
    default:
      return "";
  }
}

function personSvg(cast, mood, extraStyle) {
  const { skin, hair, robe, robeShade, trim, hairStyle } = cast;
  return `<svg viewBox="0 0 200 280" class="art art-person" preserveAspectRatio="xMidYMax meet" role="img">
    <ellipse cx="100" cy="266" rx="46" ry="8" fill="${SHADOW}"/>
    <path d="M64 142 C64 128 136 128 136 142 L150 250 Q100 264 50 250 Z" fill="${robe}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
    <ellipse cx="52" cy="192" rx="14" ry="34" fill="${robeShade}" stroke="${INK}" stroke-width="4"/>
    <ellipse cx="148" cy="192" rx="14" ry="34" fill="${robeShade}" stroke="${INK}" stroke-width="4"/>
    <path d="M86 138 L100 160 L114 138" fill="none" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
    <rect x="62" y="196" width="76" height="14" rx="6" fill="${trim}" stroke="${INK}" stroke-width="3"/>
    <rect x="90" y="116" width="20" height="20" fill="${skin}" stroke="${INK}" stroke-width="3"/>
    <circle cx="100" cy="88" r="44" fill="${skin}" stroke="${INK}" stroke-width="4"/>
    ${hairFor(hairStyle, hair)}
    ${blushFor(mood)}
    ${eyesFor(mood, 84, 116, 92)}
    <path d="M100 96 q6 8 0 12" fill="none" stroke="${INK}" stroke-width="3" stroke-linecap="round" opacity="0.55"/>
    ${mouthFor(mood)}
    ${extraStyle ? extraFor(extraStyle) : ""}
  </svg>`;
}

/** 立绘：owner 或顾客的 identity_key */
export function portraitSvg(castKey, mood = "happy") {
  const cast = CAST[castKey] ?? CAST.scattered;
  const extra = castKey === "owner" ? "owner" : castKey;
  return personSvg(cast, mood, extra);
}

// ────────────────────────── 店铺 ──────────────────────────

function lanternSvg(x, y, lit) {
  const body = lit ? "#C8402F" : "#7A3B33";
  return `<line x1="${x}" y1="0" x2="${x}" y2="${y}" stroke="${INK}" stroke-width="3"/>
    <ellipse cx="${x}" cy="${y + 15}" rx="13" ry="17" fill="${body}" stroke="${INK}" stroke-width="3"/>
    <rect x="${x - 6}" y="${y + 30}" width="12" height="7" rx="3" fill="#E8B33D" stroke="${INK}" stroke-width="2"/>`;
}

function shelfSvg(x, planks, premium) {
  const height = 18 * planks + 12;
  let items = "";
  for (let i = 0; i < planks; i += 1) {
    const y = 92 + i * 18;
    items += `<rect x="${x + 10}" y="${y}" width="90" height="6" fill="#6B4230"/>`;
    items += `<rect x="${x + 18}" y="${y - 11}" width="12" height="11" rx="2" fill="#C8402F"/>`;
    items += `<rect x="${x + 42}" y="${y - 13}" width="10" height="13" rx="2" fill="#4FB3A8"/>`;
    items += `<rect x="${x + 66}" y="${y - 10}" width="12" height="10" rx="2" fill="#E8B33D"/>`;
  }
  const frame = premium ? "#B08A3E" : "#8B5A3C";
  return `<rect x="${x}" y="80" width="110" height="${height}" rx="6" fill="${frame}" stroke="${INK}" stroke-width="4"/>
    <rect x="${x + 6}" y="86" width="98" height="${height - 12}" rx="4" fill="#3B2B21"/>${items}`;
}

export function shopSvg(level) {
  const lv = Math.min(5, Math.max(1, Math.floor(Number(level) || 1)));
  const leftPlanks = Math.min(5, 1 + lv);
  const rightPlanks = Math.min(5, lv);
  const lanternCount = Math.max(0, lv - 1);
  const lanternSpots = [210, 268, 372, 430];
  const premium = lv >= 4;
  const signFill = lv >= 5 ? "#B08A3E" : lv >= 3 ? "#8B5A3C" : "#6F5A43";
  const agoFloor = lv >= 5 ? "#8B5A3C" : "#4A3B30";

  let lanterns = "";
  for (let i = 0; i < lanternCount; i += 1) {
    lanterns += lanternSvg(lanternSpots[i], 34, lv >= 4);
  }

  const upperFloor =
    lv >= 5
      ? `<rect x="150" y="6" width="340" height="30" rx="6" fill="#3B2B21" stroke="${INK}" stroke-width="4"/>
         <rect x="166" y="14" width="60" height="14" fill="#E8B33D" opacity="0.5"/>
         <rect x="240" y="14" width="60" height="14" fill="#E8B33D" opacity="0.5"/>
         <rect x="314" y="14" width="60" height="14" fill="#E8B33D" opacity="0.5"/>
         <rect x="388" y="14" width="60" height="14" fill="#E8B33D" opacity="0.5"/>`
      : "";

  return `<svg viewBox="0 0 640 240" class="art art-shop" preserveAspectRatio="xMidYMid slice" role="img">
    <rect x="0" y="0" width="640" height="240" fill="#332B25"/>
    <rect x="0" y="0" width="640" height="26" fill="#2B2521"/>
    ${upperFloor}
    <rect x="0" y="196" width="640" height="44" fill="${agoFloor}"/>
    <rect x="0" y="196" width="640" height="6" fill="#2B2521" opacity="0.6"/>
    <rect x="214" y="40" width="212" height="56" rx="8" fill="${signFill}" stroke="${INK}" stroke-width="5"/>
    <text x="320" y="82" text-anchor="middle" font-size="34" font-family="'Microsoft YaHei','PingFang SC',sans-serif" font-weight="700" fill="#E8B33D" letter-spacing="6">万宝阁</text>
    ${shelfSvg(56, leftPlanks, premium)}
    ${shelfSvg(474, rightPlanks, premium)}
    ${lanterns}
    <rect x="228" y="168" width="184" height="30" rx="8" fill="#8B5A3C" stroke="${INK}" stroke-width="4"/>
    <rect x="236" y="176" width="168" height="6" rx="3" fill="#6B4230"/>
  </svg>`;
}

// ────────────────────────── 货品图标 ──────────────────────────

export function goodsIconSvg(category, rarity) {
  const border = RARITY_BORDER[rarity] ?? RARITY_BORDER.common;
  let glyph = "";

  switch (category) {
    case "pill":
      glyph = `<circle cx="20" cy="20" r="9" fill="#C8402F" stroke="${INK}" stroke-width="2.5"/>
        <circle cx="17" cy="17" r="3" fill="#F6C9B8" opacity="0.85"/>`;
      break;
    case "talisman":
      glyph = `<rect x="12" y="9" width="16" height="22" rx="2" fill="#E8B33D" stroke="${INK}" stroke-width="2.5"/>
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