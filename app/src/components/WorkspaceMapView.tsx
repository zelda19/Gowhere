"use client";

import dynamic from "next/dynamic";
import { useEffect, useMemo, useRef, useState } from "react";
import { LocateFixed, MapPin, MapPinOff, Plus, X } from "lucide-react";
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
  draftPin: Pin | null;
  onSelect: (id: string | null) => void;
  onDraftPin: (pin: Pin | null) => void;
  onAddAtPin: (pin: Pin) => void;
  onPinExisting: (place: Place, pin: Pin) => void;
  onEdit: (place: Place) => void;
  onOpen: (place: Place) => void;
  onVote?: (place: Place, vote: VoteType | null) => void;
  currentVotes: Map<string, VoteType>;
  pendingVotes: Set<string>;
}

export default function WorkspaceMapView({
  places, ratings, distances, meetup, selectedId, draftPin, onSelect, onDraftPin, onAddAtPin, onPinExisting, onEdit, onOpen, onVote, currentVotes, pendingVotes,
}: MapViewProps) {
  const [filter, setFilter] = useState("All");
  const [showList, setShowList] = useState(false);
  const [locating, setLocating] = useState(false);
  const [locateNote, setLocateNote] = useState("");
  const mounted = useRef(true);
  useEffect(() => () => { mounted.current = false; }, []);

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

  function locateMe() {
    if (locating) return;
    if (!navigator.geolocation) {
      setLocateNote("Location unavailable in this browser. Tap the map to pin.");
      return;
    }
    setLocating(true);
    setLocateNote("");
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => {
        if (!mounted.current) return;
        setLocating(false);
        onSelect(null);
        onDraftPin({ lat: coords.latitude, lng: coords.longitude, address: "My location" });
      },
      () => {
        if (!mounted.current) return;
        setLocating(false);
        setLocateNote("Could not get your location. Tap the map to pin.");
      },
      { timeout: 10000 }
    );
  }

  return (
    <section aria-label="Saved spots" className="relative isolate h-[calc(100dvh-230px)] min-h-[420px] rounded-[16px] bg-sand">
      <SpotsLeafletMap
        spots={pins}
        ratings={ratings}
        meetup={meetup}
        selectedId={selectedId}
        draftPin={draftPin}
        onSelect={(id) => {
          if (id) onDraftPin(null);
          onSelect(id);
        }}
        onPinChange={(pin) => {
          setLocateNote("");
          onSelect(null);
          onDraftPin(pin);
        }}
      />
      <div className="pointer-events-none absolute inset-x-2 top-2 z-10 flex flex-col items-center gap-1.5">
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
        <div className="flex flex-wrap items-center justify-center gap-2 text-xs font-semibold">
          <span className="shadow-gw rounded-full bg-white px-3 py-2" role="status">{pins.length} pinned</span>
          {unpinned.length > 0 && <button type="button" onClick={() => setShowList(true)}
            className="gw-state shadow-gw pointer-events-auto flex min-h-11 items-center gap-1 rounded-full bg-white px-3">
            <MapPinOff size={14} />{unpinned.length} unpinned
          </button>}
          <button type="button" disabled={locating} onClick={locateMe}
            className="gw-state shadow-gw pointer-events-auto flex min-h-11 items-center gap-1 rounded-full bg-white px-3 text-ink disabled:opacity-60">
            <LocateFixed size={14} />{locating ? "Locating…" : "Near me"}
          </button>
        </div>
        {locateNote ? (
          <p role="status" className="shadow-gw rounded-full bg-white px-3 py-1 text-xs font-medium text-error">{locateNote}</p>
        ) : !selected && !draftPin ? (
          <p className="rounded-full bg-white/90 px-3 py-1 text-xs font-medium text-muted">Tap map anywhere to drop a pin</p>
        ) : null}
      </div>
      {selected && (
        <article aria-label="Spot preview" className="shadow-gw absolute inset-x-2 bottom-6 z-20 mx-auto max-w-md space-y-2 rounded-[16px] bg-white p-3">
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
      {!selected && draftPin && (
        <article aria-label="Pinned location" className="shadow-gw absolute inset-x-2 bottom-6 z-20 mx-auto max-w-md space-y-3 rounded-[16px] bg-white p-3">
          <div className="flex items-start gap-2">
            <div className="grid size-11 shrink-0 place-items-center rounded-full bg-mist text-primary">
              <MapPin size={20} />
            </div>
            <div className="min-w-0 flex-1">
              <h2 className="text-base font-semibold">
                {draftPin.address ? draftPin.address : "Dropped pin"}
              </h2>
              <p className="text-xs text-muted">
                {draftPin.lat.toFixed(4)}, {draftPin.lng.toFixed(4)} · Drag pin or tap map to move
              </p>
            </div>
            <button type="button" aria-label="Clear dropped pin" className="gw-state grid size-11 shrink-0 place-items-center rounded-full bg-sand" onClick={() => onDraftPin(null)}>
              <X size={18} />
            </button>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <button type="button" onClick={() => onAddAtPin(draftPin)} className="gw-primary flex-1 gap-1.5">
              <Plus size={18} />Add spot here
            </button>
            {unpinned.length > 0 && (
              <button type="button" onClick={() => setShowList(true)} className="gw-secondary">
                Pin existing ({unpinned.length})
              </button>
            )}
          </div>
        </article>
      )}
      {showList && <BottomSheet title={draftPin ? "Pin an unpinned spot here" : "Unpinned spots"} onClose={() => setShowList(false)}>
        {unpinned.map((place) => <div key={place.id} className="gw-receipt flex items-center justify-between gap-2 py-2">
          <span className="truncate">{place.name}</span>
          <button type="button" className="gw-secondary shrink-0" onClick={() => {
            setShowList(false);
            if (draftPin) onPinExisting(place, draftPin);
            else onEdit(place);
          }}>{draftPin ? "Use this pin" : "Edit / Pin"}</button>
        </div>)}
      </BottomSheet>}
    </section>
  );
}
