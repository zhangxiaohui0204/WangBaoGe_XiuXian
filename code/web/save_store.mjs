/**
 * Web 版存档槽：localStorage 读写、槽位列表、旧档迁移。
 *
 * 只做存储与元数据整理；不计算游戏规则。storage 可注入，方便 Node 测试。
 */

import { deserialize, serialize } from "./game.mjs";
import { sanitizeLegacy, mergeLegacy } from "./endings.mjs";

export const AUTO_SLOT = "auto";
export const MANUAL_SLOTS = ["slot_1", "slot_2", "slot_3"];
export const ALL_SLOTS = [AUTO_SLOT, ...MANUAL_SLOTS];

const KEY_PREFIX = "tobegod_shop_save_v2_";
const LEGACY_KEY = "tobegod_shop_save_v1";
const LEGACY_BACKUP_KEY = "tobegod_shop_save_v1_backup";
const LEGACY_STORE_KEY = "tobegod_shop_legacy_v1";

const SLOT_LABELS = {
  auto: "自动存档",
  slot_1: "存档 1",
  slot_2: "存档 2",
  slot_3: "存档 3",
};

export function slotLabel(slot) {
  return SLOT_LABELS[slot] ?? slot;
}

export function slotKind(slot) {
  return slot === AUTO_SLOT ? "auto" : "manual";
}

function store(storage) {
  if (storage) return storage;
  try {
    return globalThis.localStorage ?? null;
  } catch {
    return null;
  }
}

function keyFor(slot) {
  return `${KEY_PREFIX}${slot}`;
}

export function createMemoryStorage() {
  const map = new Map();
  return {
    getItem(key) {
      return map.has(key) ? map.get(key) : null;
    },
    setItem(key, value) {
      map.set(key, String(value));
    },
    removeItem(key) {
      map.delete(key);
    },
  };
}

export function hasStorage(storage) {
  const target = store(storage);
  if (!target) return false;
  try {
    const probe = "__tobegod_probe__";
    target.setItem(probe, "1");
    target.removeItem(probe);
    return true;
  } catch {
    return false;
  }
}

export function readSlot(slot, storage) {
  const target = store(storage);
  if (!target) return null;
  try {
    const raw = target.getItem(keyFor(slot));
    if (!raw) return null;
    return JSON.parse(raw);
  } catch {
    return null;
  }
}

export function readSlotState(slot, storage) {
  const payload = readSlot(slot, storage);
  return payload && payload.state && typeof payload.state === "object" ? payload.state : null;
}

export function writeSlot(slot, state, storage) {
  const target = store(storage);
  if (!target) return null;
  const payload = serialize(state);
  payload.slot = slot;
  try {
    target.setItem(keyFor(slot), JSON.stringify(payload));
    return payload;
  } catch {
    return null;
  }
}

export function deleteSlot(slot, storage) {
  const target = store(storage);
  if (!target) return false;
  try {
    target.removeItem(keyFor(slot));
    return true;
  } catch {
    return false;
  }
}

/** 全局结局图鉴：不依赖当前存档，标题界面也能读到。 */
export function readLegacy(storage) {
  const target = store(storage);
  if (!target) return sanitizeLegacy(null);
  try {
    const raw = target.getItem(LEGACY_STORE_KEY);
    return sanitizeLegacy(raw ? JSON.parse(raw) : null);
  } catch {
    return sanitizeLegacy(null);
  }
}

export function writeLegacy(legacy, storage) {
  const target = store(storage);
  if (!target) return false;
  try {
    target.setItem(LEGACY_STORE_KEY, JSON.stringify(sanitizeLegacy(legacy)));
    return true;
  } catch {
    return false;
  }
}

export function recordLegacy(legacy, storage) {
  const merged = mergeLegacy(readLegacy(storage), legacy);
  writeLegacy(merged, storage);
  return merged;
}

export function clearLegacy(storage) {
  const target = store(storage);
  if (!target) return false;
  try {
    target.removeItem(LEGACY_STORE_KEY);
    return true;
  } catch {
    return false;
  }
}

function slotMeta(slot, payload) {
  const kind = slotKind(slot);
  const label = slotLabel(slot);
  if (!payload) {
    return { slot, kind, label, empty: true, corrupt: false };
  }
  const state = payload.state;
  if (!state || typeof state !== "object") {
    return { slot, kind, label, empty: false, corrupt: true };
  }
  return {
    slot,
    kind,
    label,
    empty: false,
    corrupt: false,
    version: Number(payload.version ?? 0),
    savedAt: String(payload.savedAt ?? ""),
    day: Math.max(0, Math.floor(Number(state.day ?? 0))),
    shopLevel: Math.max(0, Math.floor(Number(state.shopLevel ?? 0))),
    realmIndex: Math.max(0, Math.floor(Number(state.realmIndex ?? 0))),
    factionId: String(state.faction?.id ?? ""),
    money: Math.max(0, Math.floor(Number(state.money ?? 0))),
  };
}

export function listSlots(storage) {
  return ALL_SLOTS.map((slot) => slotMeta(slot, readSlot(slot, storage)));
}

export function hasAnySave(storage) {
  return listSlots(storage).some((item) => !item.empty && !item.corrupt);
}

function savedAtValue(item) {
  const value = Date.parse(item.savedAt);
  return Number.isFinite(value) ? value : 0;
}

export function mostRecentSlot(storage) {
  const items = listSlots(storage)
    .filter((item) => !item.empty && !item.corrupt)
    .sort((a, b) => savedAtValue(b) - savedAtValue(a));
  return items[0] ?? null;
}

/**
 * 旧版单槽迁移：
 * - 没有旧档 → 什么也不做；
 * - slot_1 已有新档 → 旧档改名备份，不覆盖；
 * - 旧档可解析 → 重新序列化为 v10 写入 slot_1，删除旧键。
 */
export function migrateLegacy(storage, goodsList, shopLevels) {
  const target = store(storage);
  if (!target) return { migrated: false, reason: "no-storage" };

  let raw = null;
  try {
    raw = target.getItem(LEGACY_KEY);
  } catch {
    return { migrated: false, reason: "read-failed" };
  }
  if (!raw) return { migrated: false, reason: "empty" };

  let payload = null;
  try {
    payload = JSON.parse(raw);
  } catch {
    return { migrated: false, reason: "invalid" };
  }

  const existing = readSlot("slot_1", storage);
  if (existing) {
    try {
      target.setItem(LEGACY_BACKUP_KEY, raw);
      target.removeItem(LEGACY_KEY);
    } catch {
      // 备份失败也不影响新槽
    }
    return { migrated: false, reason: "slot1-exists", backup: true };
  }

  const loaded = deserialize(payload, goodsList, shopLevels);
  if (!loaded) return { migrated: false, reason: "incompatible" };

  const next = writeSlot("slot_1", loaded, storage);
  if (!next) return { migrated: false, reason: "write-failed" };

  try {
    target.removeItem(LEGACY_KEY);
  } catch {
    // 迁移已成功，旧键删除失败下次只会在 slot_1 已存在时走备份分支
  }
  return { migrated: true, slot: "slot_1" };
}