"use client";

import dynamic from "next/dynamic";
import { useEffect, useMemo, useState } from "react";
import { MapPinOff, X } from "lucide-react";
import { BUDGET_LABELS } from "@/lib/constants";
import type { Pin, Place, VoteType } from "@/lib/types";
import BottomSheet from "./BottomSheet";
import { MapsLink, PlacePhoto, UpvoteButton } from "./PlaceCard";
import type { PinnedPlace } from "./SpotsLeafletMap";

const SpotsLeafletMap = dynamic(() => import("./SpotsLeafletMap"), {
  ssr: false,
  loading: () => <p role="status" className="grid h-full place-items-center text-sm text-muted">Loading map…</p>,
});

interface MapViewProps {
  places: Place[];
  ratings: Map<string, number | null>;
  distances: Map<string, number>;
  meetup: Pin | null;
  selectedId: string | null;
  onSelect: (id: string | null) => void;
  onEdit: (place: Place) => void;
  onOpen: (place: Place) => void;
  onVote?: (place: Place, vote: VoteType | null) => void;
  currentVotes: Map<string, VoteType>;
  pendingVotes: Set<string>;
}

export default function WorkspaceMapView({
  places, ratings, distances, meetup, selectedId, onSelect, onEdit, onOpen, onVote, currentVotes, pendingVotes,
}: MapViewProps) {
  const [filter, setFilter] = useState("All");
  const [showList, setShowList] = useState(false);
  const unpinned = places.filter((p) => p.lat === null || p.lng === null);
  const pins = useMemo(() => places.filter((place): place is PinnedPlace =>
    place.lat !== null && place.lng !== null &&
    (filter === "All" || ratings.has(place.id) === (filter === "Visited"))
  ), [places, ratings, filter]);
  const selected = pins.find((place) => place.id === selectedId);
  useEffect(() => {
    if (selectedId && !selected) onSelect(null);
  }, [selectedId, selected, onSelect]);
  const distance = selected && distances.get(selected.id);

  return (
    <section aria-label="Saved spots" className="relative isolate h-[calc(100dvh-230px)] min-h-[420px] rounded-[16px] bg-sand">
      <SpotsLeafletMap spots={pins} ratings={ratings} meetup={meetup} selectedId={selectedId} onSelect={onSelect} />
      <div className="pointer-events-none absolute inset-x-2 top-2 flex flex-col items-center gap-1.5">
        <div className="shadow-gw pointer-events-auto flex max-w-full rounded-full bg-white p-1">
          {["All", "Visited", "Want to Try"].map((label) => (
            <button type="button" key={label} aria-pressed={label === filter}
              onClick={() => { setFilter(label); onSelect(null); }}
              className="gw-state flex min-h-11 items-center gap-1.5 rounded-full px-3 text-[13px] font-semibold aria-pressed:bg-mist aria-pressed:text-primary-active">
              {label !== "All" && <span className={`size-2.5 rounded-full ${label === "Visited" ? "bg-sage" : "bg-highlight"}`} />}
              {label}
            </button>
          ))}
        </div>
        <div className="flex items-center gap-2 text-xs font-semibold">
          <span className="rounded-full bg-white px-3 py-2" role="status">{pins.length} pinned</span>
          {unpinned.length > 0 && <button type="button" onClick={() => setShowList(true)}
            className="gw-state pointer-events-auto flex min-h-11 items-center gap-1 rounded-full bg-white px-3">
            <MapPinOff size={14} />{unpinned.length} unpinned
          </button>}
        </div>
      </div>
      {selected && (
        <article aria-label="Spot preview" className="shadow-gw absolute inset-x-2 bottom-6 mx-auto max-w-md space-y-2 rounded-[16px] bg-white p-3">
          <div className="flex items-start gap-2">
            <div className="size-16 shrink-0 overflow-hidden rounded-btn"><PlacePhoto place={selected} /></div>
            <div className="min-w-0 flex-1">
              <h2 className="truncate text-lg font-semibold">{selected.name}</h2>
              <p className="text-xs font-semibold">{BUDGET_LABELS[selected.budget_tier]}{distance !== undefined && ` · ${distance.toFixed(1)} km away`}</p>
              <p className="truncate text-xs text-muted">{selected.tags.join(", ")}</p>
            </div>
            {onVote && <UpvoteButton place={selected} up={currentVotes.get(selected.id) === "up"} pending={pendingVotes.has(selected.id)} onVote={onVote} />}
            <button type="button" aria-label="Close preview" className="gw-state grid size-11 shrink-0 place-items-center rounded-full bg-sand" onClick={() => onSelect(null)}><X size={18} /></button>
          </div>
          <div className="flex flex-wrap items-center justify-between gap-x-2 [&_[role=group]]:order-last [&_[role=group]]:w-full">
            <button type="button" onClick={() => onOpen(selected)} className="gw-primary">Open details</button>
            <MapsLink place={selected} />
          </div>
        </article>
      )}
      {showList && <BottomSheet title="Unpinned spots" onClose={() => setShowList(false)}>
        {unpinned.map((place) => <div key={place.id} className="gw-receipt flex items-center justify-between gap-2 py-2">
          <span className="truncate">{place.name}</span>
          <button type="button" className="gw-secondary shrink-0" onClick={() => { setShowList(false); onEdit(place); }}>Edit / Pin</button>
        </div>)}
      </BottomSheet>}
    </section>
  );
}
