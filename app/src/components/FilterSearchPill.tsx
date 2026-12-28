"use client";

import { useRef, useState } from "react";
import { Shuffle, SlidersHorizontal } from "lucide-react";
import { BUDGET_LABELS } from "@/lib/constants";
import type { BudgetTier, Pin } from "@/lib/types";
import BottomSheet from "./BottomSheet";
import MapPicker from "./MapPicker";

export default function FilterSearchPill({ budget, setBudget, radius, setRadius, anchor, setAnchor, canPick, onPick, whoMode = "solo", setWhoMode, goingCount = 0, groupBudgetCap = 0 }: {
  budget: number; setBudget: (budget: number) => void;
  radius: number; setRadius: (radius: number) => void;
  anchor: Pin | null; setAnchor: (anchor: Pin | null) => void;
  canPick: boolean; onPick: () => void;
  whoMode?: "solo" | "group";
  setWhoMode?: (mode: "solo" | "group") => void;
  goingCount?: number;
  groupBudgetCap?: number;
}) {
  const [section, setSection] = useState<"Who" | "Budget" | "Distance" | "All" | null>(null);
  const trigger = useRef<HTMLButtonElement | null>(null);
  const effectiveBudget = budget || (whoMode === "group" ? groupBudgetCap : 0);
  const budgetLabel = effectiveBudget
    ? `≤ ${BUDGET_LABELS[effectiveBudget as BudgetTier]}`
    : "Any budget";
  const distanceLabel = radius ? `< ${radius} km` : "Any km";
  const whoLabel = whoMode === "group" && goingCount > 0 ? `Going (${goingCount})` : "Just Me";

  function close() {
    setSection(null);
    requestAnimationFrame(() => trigger.current?.focus());
  }

  return (
    <>
      <div className="shadow-gw flex items-center gap-1 rounded-full border border-hairline bg-white p-1.5">
        <button type="button" onClick={(event) => { trigger.current = event.currentTarget; setSection("All"); }}
          className="gw-state flex min-h-11 min-w-0 flex-1 items-center gap-2 rounded-full px-3 text-left text-sm font-medium min-[744px]:hidden">
          <SlidersHorizontal size={18} className="shrink-0" /> {whoLabel} · {budgetLabel} · {distanceLabel}
        </button>
        <div className="hidden min-w-0 flex-1 divide-x divide-hairline min-[744px]:flex">
          {([['Who', "Who's coming", whoLabel], ['Budget', 'Max budget', budgetLabel], ['Distance', 'Distance', distanceLabel]] as const).map(([key, label, value]) => (
            <button key={key} type="button" onClick={(event) => { trigger.current = event.currentTarget; setSection(key); }}
              className="gw-state min-h-11 flex-1 px-5 text-left text-sm"><strong className="block">{label}</strong>{value}</button>
          ))}
        </div>
        <button type="button" aria-label="Pick for Me" title="Pick for Me" disabled={!canPick} onClick={onPick}
          className="gw-state gw-orb grid size-12 shrink-0 place-items-center rounded-full bg-primary text-white active:bg-primary-active disabled:bg-primary-disabled"><Shuffle size={21} /></button>
      </div>
      {section && <BottomSheet title="Filters" onClose={close}>
        {(dismiss) => <div className="space-y-4">
          {(section === "Who" || section === "All") && <section className="space-y-2">
            <h3 className="font-semibold">Who’s coming</h3>
            {goingCount > 0 && setWhoMode ? (
              <div className="grid grid-cols-2 gap-2">
                <button type="button" onClick={() => setWhoMode("solo")}
                  className={`min-h-[44px] rounded-[8px] border px-3 text-sm font-medium ${whoMode === "solo" ? "border-highlight bg-mist text-primary-active" : "border-hairline bg-white"}`}>Just Me</button>
                <button type="button" onClick={() => setWhoMode("group")}
                  className={`min-h-[44px] rounded-[8px] border px-3 text-sm font-medium ${whoMode === "group" ? "border-highlight bg-mist text-primary-active" : "border-hairline bg-white"}`}>Everyone coming ({goingCount})</button>
              </div>
            ) : (
              <p className="mt-1 text-sm text-muted">Just Me</p>
            )}
          </section>}
          {(section === "Budget" || section === "All") && <label className="block font-semibold">
            Max budget
            <select className="mt-1 min-h-11 w-full rounded-[8px] border border-hairline px-3 text-[16px] font-normal" value={budget} onChange={(event) => setBudget(Number(event.target.value))}>
              {[0, 1, 2, 3, 4].map((tier) => <option key={tier} value={tier}>{tier ? `Up to ${BUDGET_LABELS[tier as BudgetTier]}` : "Any"}</option>)}
            </select>
          </label>}
          {(section === "Distance" || section === "All") && <section className="space-y-2">
            <h3 className="font-semibold">Distance</h3>
            <MapPicker pin={anchor} onChange={(pin) => { setAnchor(pin); if (!pin) setRadius(0); }} />
            <label className="block text-sm font-medium">Radius
              <select disabled={!anchor} className="mt-1 min-h-11 w-full rounded-[8px] border border-hairline px-3 text-[16px] disabled:bg-sand" value={radius} onChange={(event) => setRadius(Number(event.target.value))}>
                {[0, 3, 10, 30].map((km) => <option key={km} value={km}>{km ? `< ${km} km` : "Any"}</option>)}
              </select>
            </label>
          </section>}
          <button type="button" onClick={dismiss} className="gw-primary w-full">Done</button>
        </div>}
      </BottomSheet>}
    </>
  );
}
