"use client";

import { useEffect, useState } from "react";
import { BUDGET_LABELS } from "@/lib/constants";
import { isHttpUrl } from "@/lib/place-fields";
import type { Place } from "@/lib/types";
import { hapticTick, reducedMotion } from "@/lib/motion";
import BottomSheet from "./BottomSheet";
import { PlacePhoto } from "./PlaceCard";

export default function SpinnerModal({ pool, storageKey, onClose, hasMember, visited, pending, onVisit, title = "Pick for Me", onAccept, pollClosed }: {
  pool: Place[];
  storageKey: string;
  onClose: () => void;
  hasMember: boolean;
  visited: Set<string>;
  pending: Set<string>;
  onVisit: (place: Place) => Promise<boolean>;
  title?: string;
  onAccept?: (place: Place) => Promise<boolean>;
  pollClosed?: boolean;
}) {
  const [round, setRound] = useState(0);
  const [index, setIndex] = useState(0);
  const [winner, setWinner] = useState<Place | null>(null);
  const [accepted, setAccepted] = useState(false);
  const [locking, setLocking] = useState(false);
  const [lockFailed, setLockFailed] = useState(false);
  const [visitError, setVisitError] = useState(false);

  useEffect(() => {
    const pick = pool[Math.floor(Math.random() * pool.length)];
    const delays = [65, 90, 130, 190, 260];
    let timer: number;
    const preference = matchMedia("(prefers-reduced-motion: reduce)");

    function land() {
      window.clearTimeout(timer);
      setWinner(pick);
      hapticTick();
    }

    function roll(step: number) {
      if (step >= delays.length) { land(); return; }
      timer = window.setTimeout(() => {
        setIndex((current) => (current + 1) % pool.length);
        roll(step + 1);
      }, delays[step]);
    }

    function onPreferenceChange() {
      if (preference.matches) land();
    }

    if (winner) return;
    if (pool.length === 1 || reducedMotion()) land();
    else roll(0);
    preference.addEventListener("change", onPreferenceChange);
    return () => {
      window.clearTimeout(timer);
      preference.removeEventListener("change", onPreferenceChange);
    };
  }, [pool, round, winner]);

  const place = winner ?? pool[index];
  const maps = isHttpUrl(place.maps_url) ? place.maps_url : place.lat !== null && place.lng !== null
    ? `https://www.google.com/maps?q=${place.lat},${place.lng}` : null;

  return (
    <BottomSheet title={title} onClose={onClose}>
      <div className="space-y-3">
        <p role="status" className="text-sm text-muted">{accepted ? `You picked ${place.name}!` : winner ? `Your pick is ${place.name}!` : "Picking a spot…"}</p>
        <div key={winner ? "winner" : "rolling"} className={`overflow-hidden rounded-card bg-sand ${winner ? "gw-winner" : ""}`}>
          {winner && <div className="h-40"><PlacePhoto place={place} /></div>}
          <div className="p-4">
            <div className="flex items-start justify-between gap-2"><h3 className="font-editorial text-[22px] font-semibold wrap-anywhere">{place.name}</h3><span>{BUDGET_LABELS[place.budget_tier]}</span></div>
            {place.tags.length > 0 && <p className="text-sm text-muted">{place.tags.join(", ")}</p>}
          </div>
        </div>
        {winner && <>
          {pollClosed && !accepted && !locking && <p role="status">This poll has closed. Check the winner in the poll.</p>}
          {lockFailed && !pollClosed && <p role="alert" className="text-error">Could not lock the winner. Try again.</p>}
          {!accepted && !pollClosed && <button type="button" disabled={locking} className="gw-primary w-full" onClick={async () => {
            if (onAccept) {
              setLocking(true);
              setLockFailed(false);
              const locked = await onAccept(winner);
              setLocking(false);
              if (!locked) { setLockFailed(true); return; }
            } else localStorage.setItem(storageKey, winner.id);
            setAccepted(true);
          }}>{onAccept ? locking ? "Locking…" : "Lock Winner" : "Let's Go!"}</button>}
          {accepted && hasMember && <button type="button" className="gw-primary w-full" disabled={visited.has(place.id) || pending.has(place.id)}
            onClick={async () => { setVisitError(!(await onVisit(place))); }}>
            {visited.has(place.id) ? "Visited ✓" : "Mark visited"}
          </button>}
          {visitError && <p role="alert" className="text-sm text-error">Could not save visit. Try again.</p>}
          <div className="grid auto-cols-fr grid-flow-col gap-2">
            {isHttpUrl(maps) ? <a className="gw-secondary" href={maps} target="_blank" rel="noreferrer">Open Maps</a>
              : <button type="button" className="gw-secondary" disabled>No map available</button>}
            {!pollClosed && !(onAccept && accepted) && <button type="button" disabled={locking} className="gw-secondary" onClick={() => {
              setWinner(null);
              setLockFailed(false);
              setAccepted(false);
              setVisitError(false);
              setRound((current) => current + 1);
            }}>Spin Again</button>}
          </div>
        </>}
      </div>
    </BottomSheet>
  );
}
