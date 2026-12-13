/**
 * 万宝阁 Web 验证版 · 立绘层（梦幻西游 Q 版取向 · M3 重绘）
 *
 * 依据检索到的 Q 版规范（docs/M3_PLAN.md §3.1）：
 *   三头身 = 脸 1 : 躯干 1 : 腿 1（画布 240×300，每段 76）
 *   头型宽高 84 : 76（1 : 0.9），下巴收弧
 *   眼睛位于头中线偏下、单眼宽 22、三层结构
 *   材质用 SVG 渐变、体积用半透明暗部、装饰用云纹/回纹/绣边
 *   姿态 3/4 侧身（整体 -2° + 肩线一高一低）
 *
 * 动画交给 CSS：body-layer 呼吸、eye-layer 眨眼、head-layer 点头。
 * 5 组表情预置在同一张 SVG 内，靠 data-mood 切换，节点不重建。
 */

const INK = "#2B2320";

const RARITY_BORDER = {
  common: "#EFE7DA",
  fine: "#5FA85A",
  rare: "#3F7FC4",
  epic: "#7B5CD6",
  legend: "#E8B33D",
};

const MOODS = ["happy", "thinking", "angry", "confused", "ashamed"];

const CAST = {
  owner: {
    skin: "#F9DFC6", skinLight: "#FFEFDC",
    hair: "#2B2320", hairLight: "#4A413C",
    robe: "#F6F1E6", robeLight: "#FFFBF2", robeDark: "#D9CFBD",
    inner: "#EFE6D4", trim: "#C8402F", boot: "#3A2E26", accent: "#E8B33D",
    style: "bun",
  },
  scattered: {
    skin: "#EECDAE", skinLight: "#FBE3CC",
    hair: "#3B2E25", hairLight: "#5E4C3B",
    robe: "#A98B5F", robeLight: "#C4A679", robeDark: "#87693F",
    inner: "#D9C39B", trim: "#6B5540", boot: "#4A3B2A", accent: "#A98B5F",
    style: "messy",
  },
  alchemist: {
    skin: "#F5D8BD", skinLight: "#FFEBD6",
    hair: "#2B2320", hairLight: "#4A413C",
    robe: "#55705F", robeLight: "#6E8C79", robeDark: "#3E5546",
    inner: "#E3D5B3", trim: "#C8402F", boot: "#2F3A32", accent: "#8FA98F",
    style: "cap",
  },
  sword: {
    skin: "#FCE5CF", skinLight: "#FFF2E4",
    hair: "#221F1E", hairLight: "#4C4542",
    robe: "#F5F0E3", robeLight: "#FFFDF5", robeDark: "#D3CCBC",
    inner: "#E9F0F3", trim: "#3A5A6E", boot: "#2A3A45", accent: "#9FC4D4",
    style: "long",
  },
  artificer: {
    skin: "#EFC7A6", skinLight: "#FBDCBE",
    hair: "#4A3B2A", hairLight: "#73593E",
    robe: "#855C39", robeLight: "#A1714A", robeDark: "#61412A",
    inner: "#D3B184", trim: "#C98A3E", boot: "#3A2A1E", accent: "#C9A87F",
    style: "band",
  },
  yao: {
    skin: "#FCE3D0", skinLight: "#FFF2E6",
    hair: "#DDD5C9", hairLight: "#F6F1E9",
    robe: "#F4EEE0", robeLight: "#FFFBF1", robeDark: "#D8CFBE",
    inner: "#EDE5F5", trim: "#7B5CD6", boot: "#4A3B62", accent: "#B49BF0",
    style: "ears",
  },
};

// 势力店主：沿用 owner 的体型与道具，只换袍色/饰色。
CAST.owner_immortal = {
  ...CAST.owner,
  robe: "#E7F0E4", robeLight: "#F7FFF6", robeDark: "#BFD2C2",
  inner: "#DCEAD8", trim: "#4F8A72", accent: "#E8B33D", boot: "#2F3A32",
  style: "bun",
};
CAST.owner_demon = {
  ...CAST.owner,
  robe: "#3B2323", robeLight: "#5A3333", robeDark: "#221212",
  inner: "#5E2A2A", trim: "#B23A2A", accent: "#D9A441", boot: "#241617",
  style: "long",
};
CAST.owner_ghost = {
  ...CAST.owner,
  robe: "#3A3348", robeLight: "#524B63", robeDark: "#221E2D",
  inner: "#2E293B", trim: "#6E5A8C", accent: "#9C8F82", boot: "#1F1B28",
  style: "long",
};

// ────────────────────────── 五官 ──────────────────────────

const EYE_L = 102;
const EYE_R = 138;
const EYE_Y = 116;

function eyesGroup(mood) {
  if (mood === "thinking") {
    return `
      <path d="M${EYE_L - 12} ${EYE_Y - 6} h24" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>
      <path d="M${EYE_R - 12} ${EYE_Y - 6} h24" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>
      <ellipse cx="${EYE_L + 2}" cy="${EYE_Y + 2}" rx="9" ry="6" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${EYE_L + 6}" cy="${EYE_Y + 2}" r="4" fill="${INK}"/>
      <circle cx="${EYE_L + 7.4}" cy="${EYE_Y}" r="1.5" fill="#FFFFFF"/>
      <ellipse cx="${EYE_R}" cy="${EYE_Y + 2}" rx="9" ry="6" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${EYE_R + 4}" cy="${EYE_Y + 2}" r="4" fill="${INK}"/>
      <circle cx="${EYE_R + 5.4}" cy="${EYE_Y}" r="1.5" fill="#FFFFFF"/>`;
  }

  if (mood === "angry") {
    return `
      <path d="M${EYE_L - 12} ${EYE_Y - 15} l24 10" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
      <path d="M${EYE_R + 12} ${EYE_Y - 15} l-24 10" stroke="${INK}" stroke-width="5" stroke-linecap="round"/>
      <ellipse cx="${EYE_L}" cy="${EYE_Y + 3}" rx="9" ry="6" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${EYE_L}" cy="${EYE_Y + 3}" r="4.2" fill="${INK}"/>
      <ellipse cx="${EYE_R}" cy="${EYE_Y + 3}" rx="9" ry="6" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${EYE_R}" cy="${EYE_Y + 3}" r="4.2" fill="${INK}"/>`;
  }

  if (mood === "ashamed") {
    return `
      <path d="M${EYE_L - 11} ${EYE_Y + 5} q11 8 22 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>
      <path d="M${EYE_R - 11} ${EYE_Y + 5} q11 8 22 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }

  if (mood === "confused") {
    return `
      <ellipse cx="${EYE_L}" cy="${EYE_Y}" rx="10" ry="9.5" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${EYE_L + 2}" cy="${EYE_Y + 1}" r="5.4" fill="${INK}"/>
      <circle cx="${EYE_L + 3.8}" cy="${EYE_Y - 2}" r="2.1" fill="#FFFFFF"/>
      <ellipse cx="${EYE_R}" cy="${EYE_Y}" rx="7" ry="7" fill="#FFFFFF" stroke="${INK}" stroke-width="3"/>
      <circle cx="${EYE_R}" cy="${EYE_Y}" r="3.2" fill="${INK}"/>
      <circle cx="${EYE_R + 1}" cy="${EYE_Y - 2}" r="1.3" fill="#FFFFFF"/>`;
  }

  // happy：闭眼笑，但眼型更大
  return `
    <path d="M${EYE_L - 12} ${EYE_Y - 1} q12 -13 24 0" fill="none" stroke="${INK}" stroke-width="4.5" stroke-linecap="round"/>
    <path d="M${EYE_R - 12} ${EYE_Y - 1} q12 -13 24 0" fill="none" stroke="${INK}" stroke-width="4.5" stroke-linecap="round"/>`;
}

function mouthGroup(mood) {
  if (mood === "happy") {
    return `<path d="M109 130 q11 14 22 0" fill="#C8402F" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>`;
  }
  if (mood === "thinking") {
    return `<path d="M112 134 h16" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }
  if (mood === "angry") {
    return `<path d="M109 136 q11 -9 22 0" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>`;
  }
  if (mood === "ashamed") {
    return `<path d="M112 132 q8 6 16 0" fill="none" stroke="${INK}" stroke-width="3.5" stroke-linecap="round"/>`;
  }
  return `<ellipse cx="120" cy="133" rx="4.4" ry="5.4" fill="${INK}"/>`;
}

function faceGroups() {
  return `
    <path d="M96 104 q8 -5 16 0" fill="none" stroke="${INK}" stroke-width="3" stroke-linecap="round" opacity="0.75"/>
    <path d="M128 104 q8 -5 16 0" fill="none" stroke="${INK}" stroke-width="3" stroke-linecap="round" opacity="0.75"/>
    <g class="eye-layer">
      ${MOODS.map((mood) => `<g class="eyes eyes-${mood}">${eyesGroup(mood)}</g>`).join("")}
    </g>
    <circle cx="120" cy="126" r="1.6" fill="${INK}" opacity="0.35"/>
    <g class="mouth-layer">
      ${MOODS.map((mood) => `<g class="mood-mouth mouth-${mood}">${mouthGroup(mood)}</g>`).join("")}
    </g>`;
}

// ────────────────────────── 头发 ──────────────────────────

function hairFor(c) {
  const cap = `<path d="M76 96 C76 56 164 56 164 96 C150 72 90 72 76 96 Z" fill="${c.hair}" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>`;
  const shine = `<path d="M96 72 q26 -14 48 4" fill="none" stroke="${c.hairLight}" stroke-width="6" stroke-linecap="round" opacity="0.85"/>`;
  const fringe = `<path d="M80 88 q26 -18 50 -11 q-20 7 -22 25 Z" fill="${c.hair}" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>`;
  const tuft = `<path d="M118 58 q6 -18 16 -10 q-10 3 -8 12" fill="${c.hair}" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>`;

  switch (c.style) {
    case "bun":
      return `${cap}${fringe}${shine}${tuft}
        <circle cx="120" cy="44" r="16" fill="${c.hair}" stroke="${INK}" stroke-width="4"/>
        <rect x="110" y="52" width="20" height="10" rx="5" fill="${c.trim}" stroke="${INK}" stroke-width="2.5"/>`;
    case "long":
      return `${cap}${fringe}${shine}
        <rect x="64" y="88" width="17" height="78" rx="8" fill="${c.hair}" stroke="${INK}" stroke-width="4"/>
        <rect x="159" y="88" width="17" height="78" rx="8" fill="${c.hair}" stroke="${INK}" stroke-width="4"/>
        <rect x="82" y="66" width="76" height="9" rx="4" fill="${c.trim}" stroke="${INK}" stroke-width="2.5"/>`;
    case "cap":
      return `${cap}${fringe}${shine}
        <path d="M84 56 q36 -16 72 0 q-8 12 -36 12 q-28 0 -36 -12 Z" fill="${c.robeDark}" stroke="${INK}" stroke-width="3.5"/>`;
    case "messy":
      return `${cap}${fringe}${shine}
        <path d="M82 62 l-12 -18 l15 6 l-4 -16 l14 14 Z" fill="${c.hair}" stroke="${INK}" stroke-width="3.5" stroke-linejoin="round"/>`;
    case "band":
      return `${cap}${fringe}${shine}
        <rect x="74" y="72" width="92" height="12" rx="6" fill="${c.trim}" stroke="${INK}" stroke-width="3"/>
        <circle cx="120" cy="78" r="4" fill="${c.accent}" stroke="${INK}" stroke-width="2"/>`;
    case "ears":
      return `${cap}
        <path d="M82 62 l-10 -36 l30 20 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M158 62 l10 -36 l-30 20 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M84 56 l-5 -19 l16 11 Z" fill="${c.accent}" opacity="0.75"/>
        <path d="M156 56 l5 -19 l-16 11 Z" fill="${c.accent}" opacity="0.75"/>
        ${fringe}${shine}`;
    default:
      return `${cap}${fringe}${shine}`;
  }
}

// ────────────────────────── 身体 ──────────────────────────

function propsFor(key, c, id) {
  switch (key) {
    case "owner":
      return `<g class="prop">
        <rect x="78" y="216" width="38" height="24" rx="4" fill="#9C6B3F" stroke="${INK}" stroke-width="3"/>
        ${[0, 1, 2].map((col) => [0, 1].map((row) => `<circle cx="${85 + col * 10}" cy="${224 + row * 9}" r="2.6" fill="${c.accent}"/>`).join("")).join("")}
        <path d="M118 224 q10 -6 12 6 q0 12 -12 12" fill="none" stroke="${INK}" stroke-width="2" opacity="0.5"/>
      </g>`;
    case "alchemist":
      return `<g class="prop">
        <path d="M150 214 q12 -8 14 8 q0 22 -14 22 q-14 0 -14 -22 q0 -16 14 -8 Z" fill="#C8402F" stroke="${INK}" stroke-width="3"/>
        <rect x="144" y="210" width="12" height="7" rx="3" fill="#9C6B3F" stroke="${INK}" stroke-width="2"/>
      </g>`;
    case "sword":
      return `<g class="prop">
        <rect x="162" y="150" width="14" height="110" rx="7" transform="rotate(9 169 205)" fill="#3A5A6E" stroke="${INK}" stroke-width="3"/>
        <rect x="160" y="146" width="18" height="11" rx="5" fill="${c.accent}" stroke="${INK}" stroke-width="2.5"/>
        <path d="M169 142 q-7 13 0 20 q7 -7 0 -20" fill="#C8402F" stroke="${INK}" stroke-width="2"/>
      </g>`;
    case "artificer":
      return `<g class="prop">
        <rect x="150" y="216" width="12" height="36" rx="3" fill="#9C8F82" stroke="${INK}" stroke-width="3"/>
        <rect x="140" y="212" width="32" height="10" rx="4" fill="#9C6B3F" stroke="${INK}" stroke-width="3"/>
        <rect x="62" y="200" width="18" height="10" rx="4" fill="${c.trim}" stroke="${INK}" stroke-width="2.5"/>
      </g>`;
    case "yao":
      return `<g class="prop">
        <path d="M150 228 q44 -10 28 -52 q-6 -18 -24 -14 q12 28 -10 42 Z" fill="${c.hair}" stroke="${INK}" stroke-width="4" stroke-linejoin="round"/>
        <path d="M150 228 q32 -8 24 -32" fill="none" stroke="${c.accent}" stroke-width="5" stroke-linecap="round" opacity="0.85"/>
      </g>`;
    case "scattered":
      return `<g class="prop">
        <rect x="46" y="188" width="32" height="38" rx="7" fill="#87693F" stroke="${INK}" stroke-width="3"/>
        <path d="M46 192 q16 -13 32 0" fill="none" stroke="${INK}" stroke-width="3"/>
      </g>`;
    case "owner_immortal":
    case "owner_demon":
    case "owner_ghost":
      return propsFor("owner", c, id);
    default:
      return "";
  }
}

function bodyFor(key, c, id) {
  return `
    <g class="body-layer">
      <rect x="104" y="202" width="18" height="66" rx="9" fill="${c.robeDark}" stroke="${INK}" stroke-width="3"/>
      <rect x="128" y="202" width="18" height="66" rx="9" fill="${c.robeDark}" stroke="${INK}" stroke-width="3"/>
      <ellipse cx="111" cy="280" rx="18" ry="9" fill="${c.boot}" stroke="${INK}" stroke-width="3"/>
      <ellipse cx="137" cy="280" rx="18" ry="9" fill="${c.boot}" stroke="${INK}" stroke-width="3"/>

      ${propsFor(key, c, id)}

      <path d="M86 140 C86 132 154 132 154 140 L166 210 Q120 224 74 210 Z" fill="url(#${id}-robe)" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>
      <path d="M104 144 L120 176 L136 144 Z" fill="${c.inner}" stroke="${INK}" stroke-width="3" stroke-linejoin="round"/>
      <path d="M104 144 L120 176" stroke="${c.trim}" stroke-width="6" stroke-linecap="round"/>
      <path d="M136 144 L120 176" stroke="${c.trim}" stroke-width="6" stroke-linecap="round"/>

      <path d="M140 140 L154 140 L166 210 Q150 214 138 214 Z" fill="${INK}" opacity="0.1"/>

      <ellipse cx="78" cy="180" rx="15" ry="34" transform="rotate(8 78 180)" fill="${c.robeDark}" stroke="${INK}" stroke-width="4"/>
      <ellipse cx="162" cy="172" rx="15" ry="34" transform="rotate(-13 162 172)" fill="${c.robeDark}" stroke="${INK}" stroke-width="4"/>
      <circle cx="68" cy="214" r="10" fill="${c.skin}" stroke="${INK}" stroke-width="3"/>
      <circle cx="174" cy="200" r="10" fill="${c.skin}" stroke="${INK}" stroke-width="3"/>

      <rect x="82" y="186" width="76" height="15" rx="6" fill="${c.trim}" stroke="${INK}" stroke-width="3"/>
      <circle cx="120" cy="193" r="7" fill="${c.accent}" stroke="${INK}" stroke-width="2.5"/>
      <path d="M90 193 q7 -5 14 0 q7 -5 14 0" fill="none" stroke="${INK}" stroke-width="1.6" opacity="0.45"/>

      <path d="M78 206 q21 10 42 10 q21 0 42 -10" fill="none" stroke="${INK}" stroke-width="2" opacity="0.35"/>
    </g>`;
}

function headFor(c, id) {
  return `
    <g class="head-layer">
      <rect x="106" y="130" width="28" height="18" fill="${c.skin}" stroke="${INK}" stroke-width="3"/>
      <path d="M78 92 C78 60 162 60 162 92 C162 116 148 136 120 136 C92 136 78 116 78 92 Z"
            fill="url(#${id}-skin)" stroke="${INK}" stroke-width="5" stroke-linejoin="round"/>
      <ellipse cx="86" cy="124" rx="9" ry="5.5" fill="#E98A7A" opacity="0.4"/>
      <ellipse cx="154" cy="124" rx="9" ry="5.5" fill="#E98A7A" opacity="0.4"/>
      ${hairFor(c)}
      <path d="M78 100 q6 -14 14 -18" fill="none" stroke="${INK}" stroke-width="4" stroke-linecap="round"/>
      ${faceGroups()}
    </g>`;
}

export function portraitSvg(castKey, mood = "happy") {
  const c = CAST[castKey] ?? CAST.scattered;
  const id = `p-${castKey}`;
  return `<svg viewBox="0 0 240 300" class="art art-person" data-mood="${mood}" preserveAspectRatio="xMidYMax meet" role="img">
    <defs>
      <linearGradient id="${id}-robe" x1="0" y1="0" x2="0.2" y2="1">
        <stop offset="0" stop-color="${c.robeLight}"/>
        <stop offset="0.55" stop-color="${c.robe}"/>
        <stop offset="1" stop-color="${c.robeDark}"/>
      </linearGradient>
      <radialGradient id="${id}-skin" cx="0.38" cy="0.3" r="0.8">
        <stop offset="0" stop-color="${c.skinLight}"/>
        <stop offset="1" stop-color="${c.skin}"/>
      </radialGradient>
    </defs>
    <g transform="rotate(-2 120 288)">
      <ellipse cx="120" cy="292" rx="58" ry="9" fill="rgba(0,0,0,0.28)"/>
      ${bodyFor(castKey, c, id)}
      ${headFor(c, id)}
    </g>
  </svg>`;
}

// ────────────────────────── 店铺 ──────────────────────────

function lantern(x, y, lit) {
  return `<line x1="${x}" y1="26" x2="${x}" y2="${y}" stroke="${INK}" stroke-width="3"/>
    <ellipse cx="${x}" cy="${y + 17}" rx="15" ry="19" fill="${lit ? "#D94B36" : "#B0563F"}" stroke="${INK}" stroke-width="3"/>
    <rect x="${x - 14}" y="${y + 2}" width="28" height="5" rx="2" fill="#E8B33D" opacity="0.9"/>
    <rect x="${x - 6}" y="${y + 34}" width="12" height="8" rx="3" fill="#E8B33D" stroke="${INK}" stroke-width="2"/>`;
}

function shelf(x, planks) {
  const height = 20 * planks + 14;
  let items = "";
  for (let i = 0; i < planks; i += 1) {
    const y = 122 + i * 20;
    items += `<rect x="${x + 10}" y="${y}" width="92" height="6" fill="#7A5334"/>`;
    items += `<rect x="${x + 18}" y="${y - 12}" width="13" height="12" rx="2" fill="#C8402F"/>`;
    items += `<rect x="${x + 42}" y="${y - 14}" width="11" height="14" rx="2" fill="#4FB3A8"/>`;
    items += `<rect x="${x + 68}" y="${y - 11}" width="13" height="11" rx="2" fill="#E8B33D"/>`;
  }
  return `<rect x="${x}" y="110" width="112" height="${height}" rx="7" fill="#A1714A" stroke="${INK}" stroke-width="4"/>
    <rect x="${x + 7}" y="117" width="98" height="${height - 14}" rx="4" fill="#5A3E28"/>${items}`;
}

export function shopSvg(level) {
  const lv = Math.min(5, Math.max(1, Math.floor(Number(level) || 1)));
  const planksLeft = Math.min(6, 1 + lv);
  const planksRight = Math.min(6, lv);
  const lanternCount = Math.max(0, lv - 1);
  const spots = [186, 534, 262, 458];
  const premium = lv >= 4;
  const signFill = lv >= 5 ? "#D9A441" : lv >= 3 ? "#B23A2A" : "#8C6239";
  const columnFill = lv >= 3 ? "#B23A2A" : "#8C6239";

  let lanterns = "";
  for (let i = 0; i < lanternCount; i += 1) lanterns += lantern(spots[i], 44, lv >= 4);

  const upper = lv >= 5
    ? `<rect x="150" y="6" width="420" height="26" rx="6" fill="#8C6239" stroke="${INK}" stroke-width="4"/>
       ${[164, 256, 348, 440, 500].map((x) => `<rect x="${x}" y="13" width="52" height="12" rx="2" fill="#E8B33D" opacity="0.5"/>`).join("")}`
    : "";

  return `<svg viewBox="0 0 720 300" class="art art-shop" preserveAspectRatio="xMidYMid slice" role="img">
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

    ${upper}

    <rect x="24" y="18" width="672" height="236" rx="8" fill="#F2E4C8" stroke="${INK}" stroke-width="5"/>
    <rect x="40" y="34" width="640" height="204" fill="#E6D3B0"/>
    ${[120, 200, 280, 360, 440, 520, 600].map((x) => `<line x1="${x}" y1="34" x2="${x}" y2="238" stroke="#CDB893" stroke-width="2"/>`).join("")}

    <rect x="46" y="18" width="26" height="236" fill="${columnFill}" stroke="${INK}" stroke-width="4"/>
    <rect x="648" y="18" width="26" height="236" fill="${columnFill}" stroke="${INK}" stroke-width="4"/>
    <rect x="40" y="76" width="38" height="10" rx="3" fill="#E8B33D" opacity="0.85"/>
    <rect x="642" y="76" width="38" height="10" rx="3" fill="#E8B33D" opacity="0.85"/>

    <rect x="18" y="8" width="684" height="30" rx="6" fill="#5F7A6B" stroke="${INK}" stroke-width="4"/>
    ${Array.from({ length: 12 }, (_, i) => `<path d="M${30 + i * 56} 8 q14 16 28 0" fill="none" stroke="#3F5A4C" stroke-width="3"/>`).join("")}

    <rect x="246" y="52" width="228" height="60" rx="7" fill="${signFill}" stroke="#E8B33D" stroke-width="5"/>
    <text x="360" y="97" text-anchor="middle" font-size="36" font-family="'Microsoft YaHei','PingFang SC',sans-serif" font-weight="700" fill="#F7E3A8" letter-spacing="8">万宝阁</text>

    <rect x="486" y="122" width="150" height="96" rx="6" fill="#A9C3CE" stroke="${INK}" stroke-width="4"/>
    <path d="M486 178 l42 -28 l36 22 l32 -28 l40 32 L636 220 L486 220 Z" fill="#8FB6A8" opacity="0.9"/>
    <path d="M486 196 l48 -18 l38 14 l42 -20 l42 22 L636 220 L486 220 Z" fill="#5E8B78" opacity="0.9"/>
    <rect x="520" y="124" width="6" height="92" fill="#6E4A2C" stroke="${INK}" stroke-width="2"/>
    <rect x="596" y="124" width="6" height="92" fill="#6E4A2C" stroke="${INK}" stroke-width="2"/>
    <rect x="486" y="168" width="150" height="6" fill="#6E4A2C" stroke="${INK}" stroke-width="2"/>

    ${shelf(40, planksLeft)}
    ${shelf(164, planksRight)}
    ${lanterns}

    <rect x="0" y="254" width="720" height="46" fill="url(#shop-floor)"/>
    ${Array.from({ length: 10 }, (_, i) => `<line x1="0" y1="${260 + i * 4}" x2="720" y2="${260 + i * 4}" stroke="#5A3E28" stroke-width="1.5" opacity="0.5"/>`).join("")}

    <rect x="232" y="206" width="256" height="34" rx="8" fill="#B23A2A" stroke="${INK}" stroke-width="4"/>
    <rect x="240" y="212" width="240" height="7" rx="3" fill="#8C2A1E"/>
    <rect x="216" y="240" width="288" height="13" rx="5" fill="#B23A2A" stroke="${INK}" stroke-width="3"/>
    <rect x="200" y="253" width="320" height="11" rx="4" fill="#A1714A" stroke="${INK}" stroke-width="3" opacity="0.95"/>
    ${premium ? `<rect x="200" y="253" width="320" height="11" rx="4" fill="none" stroke="#E8B33D" stroke-width="2"/>` : ""}
  </svg>`;
}

function decorationOverlay(owned, style) {
  const set = new Set(Array.isArray(owned) ? owned : []);
  const palette = {
    classic: { accent: "#8C6239", glow: "#F6DE9A", tone: "#C9A46B" },
    crimson: { accent: "#B23A2A", glow: "#FFD07A", tone: "#D98E6E" },
    jade: { accent: "#4F8B7A", glow: "#B8F0E2", tone: "#9CC9B4" },
  }[style] ?? { accent: "#8C6239", glow: "#F6DE9A", tone: "#C9A46B" };
  const parts = [];

  if (set.has("deco_lantern")) {
    parts.push(`<g><rect x="150" y="34" width="4" height="18" fill="${INK}"/><ellipse cx="152" cy="66" rx="15" ry="19" fill="#C8402F" stroke="${INK}" stroke-width="3"/><rect x="142" y="44" width="20" height="5" fill="${palette.glow}"/></g>`);
    parts.push(`<g><rect x="566" y="34" width="4" height="18" fill="${INK}"/><ellipse cx="568" cy="66" rx="15" ry="19" fill="#C8402F" stroke="${INK}" stroke-width="3"/><rect x="558" y="44" width="20" height="5" fill="${palette.glow}"/></g>`);
  }
  if (set.has("deco_sign")) {
    parts.push(`<rect x="256" y="56" width="208" height="52" rx="6" fill="none" stroke="${palette.glow}" stroke-width="4"/>`);
  }
  if (set.has("deco_incense")) {
    parts.push(`<g><ellipse cx="640" cy="238" rx="24" ry="7" fill="#5A3E28"/><path d="M640 230 q-8 -18 0 -30 q8 12 0 30" fill="none" stroke="#D9D2C4" stroke-width="2.5"/></g>`);
  }
  if (set.has("deco_carpet")) {
    parts.push(`<path d="M250 262 h220 l-14 30 h-192 Z" fill="${palette.tone}" stroke="${INK}" stroke-width="3" opacity="0.9"/>`);
  }
  if (set.has("deco_scroll")) {
    parts.push(`<g><rect x="60" y="70" width="70" height="34" rx="3" fill="#EFE7DA" stroke="${INK}" stroke-width="3"/><path d="M70 82 h50 M70 90 h36" stroke="${INK}" stroke-width="2"/></g>`);
  }
  if (set.has("deco_arrays")) {
    parts.push(`<g opacity="0.8"><circle cx="360" cy="246" r="44" fill="none" stroke="${palette.glow}" stroke-width="2.5" stroke-dasharray="7 9"/><circle cx="360" cy="246" r="28" fill="none" stroke="${palette.glow}" stroke-width="2" stroke-dasharray="5 7"/></g>`);
  }
  if (set.has("deco_lattice")) {
    parts.push(`<g>${[0, 1, 2, 3].map((i) => `<path d="M496 ${132 + i * 22} l36 -8 l32 14 l30 -6" fill="none" stroke="${INK}" stroke-width="2" opacity="0.7"/>`).join("")}</g>`);
  }
  if (set.has("deco_jade_screen")) {
    parts.push(`<g><path d="M70 232 v-84 q0 -8 8 -8 h84 q8 0 8 8 v84 Z" fill="#9AD3C4" stroke="${INK}" stroke-width="4" opacity="0.95"/><path d="M84 220 v-64 M104 220 v-64 M124 220 v-64 M144 220 v-64" stroke="#5E9C8A" stroke-width="2"/></g>`);
  }
  if (set.has("deco_spirit_spring")) {
    parts.push(`<g><ellipse cx="606" cy="246" rx="52" ry="14" fill="#7FB7D6" stroke="${INK}" stroke-width="3"/><path d="M580 242 q10 -8 20 0 q10 8 20 0" fill="none" stroke="#D6F1FF" stroke-width="3"/></g>`);
  }
  if (style !== "classic") {
    parts.push(`<rect x="46" y="18" width="26" height="236" fill="${palette.accent}" stroke="${INK}" stroke-width="4" opacity="0.55"/>`);
    parts.push(`<rect x="648" y="18" width="26" height="236" fill="${palette.accent}" stroke="${INK}" stroke-width="4" opacity="0.55"/>`);
  }
  return parts.join("");
}

export function shopSceneSvg(level, decorations = null, style = "classic") {
  const base = shopSvg(level);
  if (!decorations || decorationArrayEmpty(decorations)) return base;
  const overlay = decorationOverlay(decorations, style);
  return base.replace("</svg>", `${overlay}</svg>`);
}

function decorationArrayEmpty(owned) {
  return !Array.isArray(owned) || owned.length === 0;
}

// ────────────────────────── 货品图标 ──────────────────────────

const CATEGORY_GLYPH = {
  pill: `<circle cx="20" cy="21" r="9.5" fill="#C8402F" stroke="${INK}" stroke-width="2.5"/><circle cx="17" cy="18" r="3.2" fill="#F6C9B8" opacity="0.9"/>`,
  talisman: `<rect x="12" y="9" width="16" height="22" rx="2" fill="#E8B33D" stroke="${INK}" stroke-width="2.5"/><path d="M16 15 h8 M16 20 h8 M16 25 h5" stroke="${INK}" stroke-width="1.8" stroke-linecap="round"/>`,
  weapon: `<path d="M20 7 l4 6 v12 l-4 8 l-4 -8 V13 Z" fill="#CFD8DE" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/><rect x="14" y="25" width="12" height="3" fill="#8B5A3C"/>`,
  artifact: `<path d="M20 9 q9 0 9 10 q0 11 -9 11 q-9 0 -9 -11 q0 -10 9 -10 Z" fill="#4FB3A8" stroke="${INK}" stroke-width="2.5"/><rect x="13" y="29" width="14" height="4" rx="2" fill="#8B5A3C"/>`,
  manual: `<rect x="8" y="11" width="24" height="18" rx="3" fill="#EFE7DA" stroke="${INK}" stroke-width="2.5"/><path d="M20 11 v18" stroke="${INK}" stroke-width="2"/><path d="M12 16 h5 M12 20 h5 M23 16 h5 M23 20 h5" stroke="#8B5A3C" stroke-width="1.6" stroke-linecap="round"/>`,
  puppet: `<rect x="12" y="10" width="16" height="14" rx="3" fill="#9C8F82" stroke="${INK}" stroke-width="2.5"/><rect x="17" y="24" width="6" height="6" fill="#6B4A32"/><path d="M8 14 h4 M28 14 h4" stroke="${INK}" stroke-width="2.5" stroke-linecap="round"/>`,
  herb: `<path d="M20 31 q-9 -8 -9 -16 q0 -6 9 -8 q9 2 9 8 q0 8 -9 16 Z" fill="#5FA85A" stroke="${INK}" stroke-width="2.5"/><path d="M20 12 v18" stroke="#2F6B33" stroke-width="1.8"/>`,
  material: `<path d="M9 17 l11 -8 l11 8 v10 l-11 8 l-11 -8 Z" fill="#9AA6AE" stroke="${INK}" stroke-width="2.5" stroke-linejoin="round"/><path d="M9 17 l11 8 l11 -8" fill="none" stroke="${INK}" stroke-width="1.8"/>`,
  beast: `<ellipse cx="20" cy="22" rx="9" ry="11" fill="#7B5CD6" stroke="${INK}" stroke-width="2.5"/><path d="M14 22 q6 -6 12 0" fill="none" stroke="#EFE7DA" stroke-width="2.5"/>`,
};

export function goodsIconSvg(category, rarity) {
  const border = RARITY_BORDER[rarity] ?? RARITY_BORDER.common;
  const glyph = CATEGORY_GLYPH[category] ?? `<circle cx="20" cy="20" r="9" fill="#9C8F82" stroke="${INK}" stroke-width="2.5"/>`;
  return `<svg viewBox="0 0 40 40" class="art art-icon" role="img">
    <rect x="1.5" y="1.5" width="37" height="37" rx="7" fill="#2B2521" stroke="${border}" stroke-width="3"/>
    ${glyph}
  </svg>`;
}

// ────────────────────────── 外部 PNG 素材 ──────────────────────────
//
// 与 Godot 共用 code/assets/art/。只有 happy 立绘提供 PNG，其他表情继续走 SVG；
// 店铺 5 档与 45 个图标全部有 PNG，缺失时由 ui.mjs 的 <img onerror> 回退。

const ART_ROOT = "/assets/art";
// 已知有外部 PNG 的角色；势力店主暂用 SVG 配色，补图后把 owner_* 加进来即可。
const EXTERNAL_CASTS = new Set([
  "owner", "owner_immortal", "owner_demon", "owner_ghost",
  "scattered", "alchemist", "sword", "artificer", "yao",
]);

export function portraitPng(castKey, mood = "happy") {
  if (mood !== "happy") return "";
  const key = CAST[castKey] ? castKey : "scattered";
  if (!EXTERNAL_CASTS.has(key)) return "";
  return `${ART_ROOT}/portraits/${key}_${mood}.png`;
}

export function shopPng(level) {
  const lv = Math.min(5, Math.max(1, Math.floor(Number(level) || 1)));
  return `${ART_ROOT}/shop/lv${lv}.png`;
}

export function goodsIconPng(category, rarity) {
  const cat = CATEGORY_GLYPH[category] ? category : "material";
  const rar = RARITY_BORDER[rarity] ? rarity : "common";
  return `${ART_ROOT}/icons/${cat}_${rar}.png`;
}