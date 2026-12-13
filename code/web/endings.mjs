/**
 * 三结局与二周目继承。
 *
 * endings.json 是唯一内容源；结局条件复用 story 的目标判定，只读游戏状态。
 * 达成任一套条件后由玩家自行选择；选择写入 ending 与 legacy，不改经济。
 */

import { objectiveProgress } from "./story.mjs";

export function defaultEnding() {
  return { chosen: "", day: 0 };
}

export function defaultLegacy() {
  return { runs: 0, endings: [] };
}

function uniqueStrings(values) {
  const result = [];
  for (const value of Array.isArray(values) ? values : []) {
    const text = String(value ?? "").trim();
    if (text && !result.includes(text)) result.push(text);
  }
  return result;
}

export function ensureEnding(state) {
  if (!state.ending || typeof state.ending !== "object") state.ending = defaultEnding();
  state.ending.chosen = String(state.ending.chosen ?? "");
  state.ending.day = Math.max(0, Math.floor(Number(state.ending.day ?? 0) || 0));
  return state.ending;
}

export function sanitizeEnding(raw) {
  const ending = defaultEnding();
  if (!raw || typeof raw !== "object") return ending;
  ending.chosen = String(raw.chosen ?? "");
  ending.day = Math.max(0, Math.floor(Number(raw.day ?? 0) || 0));
  return ending;
}

export function ensureLegacy(state) {
  if (!state.legacy || typeof state.legacy !== "object") state.legacy = defaultLegacy();
  state.legacy.runs = Math.max(0, Math.floor(Number(state.legacy.runs ?? 0) || 0));
  state.legacy.endings = uniqueStrings(state.legacy.endings);
  return state.legacy;
}

export function sanitizeLegacy(raw) {
  const legacy = defaultLegacy();
  if (!raw || typeof raw !== "object") return legacy;
  legacy.runs = Math.max(0, Math.floor(Number(raw.runs ?? 0) || 0));
  legacy.endings = uniqueStrings(raw.endings);
  return legacy;
}

export function endingList(endingData) {
  return Array.isArray(endingData) ? endingData : [];
}

export function endingProgress(state, endingData) {
  return endingList(endingData)
    .filter((item) => item && typeof item === "object")
    .map((item) => {
      const requirements = (Array.isArray(item.requirements) ? item.requirements : [])
        .map((requirement) => objectiveProgress(state, requirement));
      return {
        id: String(item.id ?? ""),
        name: String(item.name ?? ""),
        title: String(item.title ?? ""),
        desc: String(item.desc ?? ""),
        reward: item.reward ?? null,
        requirements,
        unlocked: requirements.length > 0 && requirements.every((requirement) => requirement.done),
      };
    });
}

export function endingStatus(state, endingData) {
  const ending = ensureEnding(state);
  const legacy = ensureLegacy(state);
  const endings = endingProgress(state, endingData);
  const chosen = endings.find((item) => item.id === ending.chosen) ?? null;
  return {
    endings,
    unlockedCount: endings.filter((item) => item.unlocked).length,
    chosen: ending.chosen,
    chosenEnding: chosen,
    day: ending.day,
    legacy: { runs: legacy.runs, endings: [...legacy.endings] },
    seenCount: legacy.endings.length,
  };
}

export function chooseEnding(state, endingId, endingData) {
  const ending = ensureEnding(state);
  const legacy = ensureLegacy(state);
  const target = endingProgress(state, endingData).find((item) => item.id === String(endingId ?? ""));
  if (!target) return { ok: false, reason: "未知结局" };
  if (ending.chosen) return { ok: false, reason: "本局已经择道" };
  if (!target.unlocked) return { ok: false, reason: "结局条件尚未达成" };

  ending.chosen = target.id;
  ending.day = Math.max(1, Math.floor(Number(state.day ?? 1) || 1));
  if (!legacy.endings.includes(target.id)) legacy.endings.push(target.id);
  legacy.runs += 1;
  return { ok: true, ending: target };
}

/** 合并两份结局图鉴：取较多次数，结局取并集。 */
export function mergeLegacy(a, b) {
  const left = sanitizeLegacy(a);
  const right = sanitizeLegacy(b);
  return {
    runs: Math.max(left.runs, right.runs),
    endings: uniqueStrings([...left.endings, ...right.endings]),
  };
}

/** 二周目继承：只带通关记录，不带经济。 */
export function newGamePlusLegacy(state) {
  return sanitizeLegacy(state?.legacy);
}