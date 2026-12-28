"use client";

import { BookOpen, LayoutGrid, Map, Plus } from "lucide-react";

const tabs = [
  ["board", "Board", LayoutGrid],
  ["map", "Map", Map],
  ["diary", "Diary", BookOpen],
] as const;
export type WorkspaceTab = (typeof tabs)[number][0];

export default function BottomNav({ activeTab, onChange, onAdd }: {
  activeTab: WorkspaceTab;
  onChange: (tab: WorkspaceTab) => void;
  onAdd: () => void;
}) {
  return (
    <nav aria-label="Workspace" className="fixed inset-x-0 bottom-0 z-40 flex h-[var(--gw-nav-height)] items-center justify-evenly gap-1 border-t border-hairline bg-white px-4 pt-2 pb-[max(0.5rem,env(safe-area-inset-bottom))] min-[1128px]:static min-[1128px]:z-auto min-[1128px]:h-auto min-[1128px]:rounded-full min-[1128px]:border min-[1128px]:p-1">
      {tabs.map(([value, label, Icon]) => (
        <button key={value} type="button" aria-current={activeTab === value ? "page" : undefined}
          onClick={() => onChange(value)}
          className="gw-state flex min-h-11 flex-1 flex-col items-center justify-center gap-1 rounded-full px-3 text-xs font-semibold text-muted aria-[current=page]:bg-mist aria-[current=page]:text-primary-active min-[1128px]:flex-row min-[1128px]:gap-2 min-[1128px]:px-4 min-[1128px]:text-sm">
          <Icon size={20} strokeWidth={activeTab === value ? 2.5 : 1.75} />
          {label}
        </button>
      ))}
      <button type="button" onClick={onAdd} aria-label="Add Place"
        className="gw-state gw-orb ml-2 flex size-12 shrink-0 items-center justify-center gap-1 rounded-full bg-primary text-sm font-semibold whitespace-nowrap text-white active:bg-primary-active min-[1128px]:h-11 min-[1128px]:w-auto min-[1128px]:px-5">
        <Plus size={22} /><span className="hidden min-[1128px]:inline">Add Place</span>
      </button>
    </nav>
  );
}
