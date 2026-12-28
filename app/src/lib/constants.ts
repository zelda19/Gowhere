import type { BudgetTier, RecentBoard, StoredMemberSession } from "./types";

export const BUDGET_LABELS: Record<BudgetTier, string> = {
  1: "Budget",
  2: "Mid",
  3: "Pricey",
  4: "Splurge",
};

export const AVATAR_COLORS = [
  "#3b6fd8",
  "#1c2029",
  "#460479",
  "#92174d",
  "#0f766e",
  "#2b58b8",
  "#b45309",
] as const;

export const PRESET_TAGS = {
  eat: ["ramen", "cafe", "fast-food", "coffee", "samgyup", "street-food", "dessert", "bar", "solo"],
  trip: ["beach", "hike", "staycation", "park", "mall", "museum", "roadtrip"],
} as const;

export const RECENT_BOARDS_KEY = "gowhere:recent-boards";

export function memberSessionKey(shareCode: string): string {
  return `gowhere:session:${shareCode}`;
}

export function pickAvatarColor(seed: string): string {
  let hash = 0;
  for (let i = 0; i < seed.length; i += 1) {
    hash = (hash * 31 + seed.charCodeAt(i)) >>> 0;
  }
  return AVATAR_COLORS[hash % AVATAR_COLORS.length];
}

export function readStoredSession(
  shareCode: string
): StoredMemberSession | null {
  if (typeof window === "undefined") return null;
  try {
    const raw = window.localStorage.getItem(memberSessionKey(shareCode));
    if (!raw) return null;
    const parsed = JSON.parse(raw) as Partial<StoredMemberSession>;
    if (
      typeof parsed.workspaceId === "string" &&
      typeof parsed.memberId === "string"
    ) {
      return { workspaceId: parsed.workspaceId, memberId: parsed.memberId };
    }
    return null;
  } catch {
    return null;
  }
}

export function writeStoredSession(
  shareCode: string,
  session: StoredMemberSession
): void {
  if (typeof window === "undefined") return;
  try {
    window.localStorage.setItem(
      memberSessionKey(shareCode),
      JSON.stringify(session)
    );
  } catch {
    // Ignore storage quota or private-mode failures.
  }
}

export function readRecentBoards(): RecentBoard[] {
  if (typeof window === "undefined") return [];
  try {
    const raw = window.localStorage.getItem(RECENT_BOARDS_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? (parsed as RecentBoard[]) : [];
  } catch {
    return [];
  }
}

export function upsertRecentBoard(entry: Omit<RecentBoard, "visitedAt">): void {
  if (typeof window === "undefined") return;
  try {
    const existing = readRecentBoards().filter(
      (b) => b.shareCode !== entry.shareCode
    );
    const next: RecentBoard[] = [
      { ...entry, visitedAt: new Date().toISOString() },
      ...existing,
    ].slice(0, 12);
    window.localStorage.setItem(RECENT_BOARDS_KEY, JSON.stringify(next));
  } catch {
    // Ignore storage quota or private-mode failures.
  }
}
