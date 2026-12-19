/**
 * 主线 / 当前目标：只读游戏状态，不直接发钱或改经济。
 *
 * story.json 是唯一内容源；本模块负责目标进度、自动推进与旗标。
 * 目标全部满足才进入下一步，允许一次推进多步。
 */

export function defaultStory() {
  return { step: 0, flags: [], completed: [] };
}

function uniqueStrings(values) {
  const result = [];
  for (const value of Array.isArray(values) ? values : []) {
    const text = String(value ?? "").trim();
    if (text && !result.includes(text)) result.push(text);
  }
  return result;
}

export function ensureStory(state) {
  if (!state.story || typeof state.story !== "object") state.story = defaultStory();
  state.story.step = Math.max(0, Math.floor(Number(state.story.step ?? 0) || 0));
  state.story.flags = uniqueStrings(state.story.flags);
  state.story.completed = uniqueStrings(state.story.completed);
  return state.story;
}

export function sanitizeStory(raw) {
  const story = defaultStory();
  if (!raw || typeof raw !== "object") return story;
  story.step = Math.max(0, Math.floor(Number(raw.step ?? 0) || 0));
  story.flags = uniqueStrings(raw.flags);
  story.completed = uniqueStrings(raw.completed);
  return story;
}

function asArray(value) {
  return Array.isArray(value) ? value : [];
}

function num(value) {
  const n = Number(value);
  return Number.isFinite(n) ? n : 0;
}

export function objectiveValue(state, objective, endingsData = []) {
  const story = ensureStory(state);
  switch (String(objective?.type ?? "")) {
    case "money":
      return Math.max(0, Math.floor(num(state.money)));
    case "reputation":
      return num(state.reputation);
    case "shop_level":
      return num(state.shopLevel);
    case "realm_index":
      return num(state.realmIndex);
    case "day":
      return num(state.day);
    case "total_revenue":
      return num(state.totals?.revenue);
    case "total_deals":
      return num(state.totals?.deals);
    case "total_days":
      return num(state.totals?.days);
    case "commission_reward":
      return num(state.totals?.commissionReward);
    case "employees":
      return asArray(state.employees).length;
    case "building_level": {
      const wanted = String(objective?.building ?? "any");
      const production = state.production ?? {};
      if (wanted === "any") {
        let best = 0;
        for (const item of Object.values(production)) best = Math.max(best, num(item?.level));
        return best;
      }
      return num(production?.[wanted]?.level);
    }
    case "sect_favor":
      return num(state.sect?.favor);
    case "auction_wins":
      return num(state.totals?.auctionWins);
    case "region_visited": {
      const wanted = String(objective?.region ?? "");
      return asArray(state.region?.unlocked).includes(wanted) ? 1 : 0;
    }
    case "market_share":
      return num(state.market?.share);
    case "cultivation":
      // 按历史最高修为判定：参悟会消耗当前修为，但不倒退主线进度（M14-2）。
      return Math.max(
        Math.max(0, Math.floor(num(state.cultivationPeak))),
        Math.max(0, Math.floor(num(state.cultivation))),
      );
    case "ending_ready": {
      const endings = Array.isArray(endingsData) ? endingsData : [];
      const ready = endings.some((ending) => {
        const requirements = asArray(ending?.requirements);
        return requirements.length > 0 && requirements.every((requirement) => {
          const target = Math.max(0, Math.floor(num(requirement?.value)));
          return Math.max(0, Math.floor(objectiveValue(state, requirement, []))) >= target;
        });
      });
      return ready ? 1 : 0;
    }
    case "flag":
      return story.flags.includes(String(objective?.flag ?? "")) ? 1 : 0;
    default:
      return 0;
  }
}

export function objectiveProgress(state, objective, endingsData = []) {
  const target = Math.max(0, Math.floor(num(objective?.value)));
  const current = Math.max(0, Math.floor(objectiveValue(state, objective, endingsData)));
  return {
    id: String(objective?.id ?? ""),
    type: String(objective?.type ?? ""),
    label: String(objective?.label ?? ""),
    current,
    target,
    done: current >= target,
    percent: target > 0 ? Math.min(100, Math.round((current * 100) / target)) : 100,
  };
}

export function storySteps(storyData) {
  return Array.isArray(storyData) ? storyData : [];
}

export function storyStep(state, storyData) {
  const story = ensureStory(state);
  const steps = storySteps(storyData);
  return story.step >= 0 && story.step < steps.length ? steps[story.step] : null;
}

export function storyStatus(state, storyData, endingsData = []) {
  const story = ensureStory(state);
  const steps = storySteps(storyData);
  const current = storyStep(state, steps);
  const objectives = current ? asArray(current.objectives).map((item) => objectiveProgress(state, item, endingsData)) : [];
  const doneCount = objectives.filter((item) => item.done).length;
  return {
    step: story.step,
    completed: Math.min(story.step, steps.length),
    total: steps.length,
    flags: [...story.flags],
    finished: current === null,
    chapter: Number(current?.chapter ?? 0),
    chapter_title: String(current?.chapter_title ?? ""),
    title: String(current?.title ?? ""),
    desc: String(current?.desc ?? ""),
    reward: current?.reward ?? null,
    objectives,
    doneCount,
    objectiveCount: objectives.length,
  };
}

export function syncStory(state, storyData, endingsData = []) {
  const story = ensureStory(state);
  const steps = storySteps(storyData);
  const advanced = [];

  let guard = 0;
  while (story.step < steps.length && guard < steps.length + 4) {
    guard += 1;
    const step = steps[story.step];
    const objectives = asArray(step?.objectives);
    const done = objectives.length > 0 && objectives.every((item) => objectiveProgress(state, item, endingsData).done);
    if (!done) break;

    const id = String(step.id ?? `story_${story.step + 1}`);
    if (!story.completed.includes(id)) story.completed.push(id);
    for (const flag of uniqueStrings(step?.reward?.flags)) {
      if (!story.flags.includes(flag)) story.flags.push(flag);
    }
    const money = Math.max(0, Math.floor(num(step?.reward?.money)));
    if (money > 0) state.money = Math.max(0, Number(state.money ?? 0) + money);
    advanced.push({
      id,
      chapter: Number(step.chapter ?? 0),
      chapter_title: String(step.chapter_title ?? ""),
      title: String(step.title ?? ""),
      reward: step.reward ?? null,
      money,
    });
    story.step += 1;
  }

  return { advanced, status: storyStatus(state, steps, endingsData) };
}

export function storyProgressText(state, storyData) {
  const status = storyStatus(state, storyData);
  if (status.finished) return "主线已全部完成";
  return `第 ${status.chapter} 章 · ${status.title} ${status.doneCount}/${status.objectiveCount}`;
}
