"use client";

import { useLayoutEffect, useRef } from "react";
import { Compass, Plus, Utensils } from "lucide-react";
import type { BoardMode, Place, VoteType } from "@/lib/types";
import PlaceCard, { type VoteSummary } from "./PlaceCard";

interface PlaceCardGridProps {
  boardMode: BoardMode;
  places: Place[];
  onAddPlace: () => void;
  ratings: Map<string, number | null> | null;
  distances: Map<string, number>;
  onOpen: (place: Place) => void;
  getBadgeText?: (place: Place) => string | null;
  getVoteSummary: (place: Place) => VoteSummary | null;
  onVote?: (place: Place, voteType: VoteType | null) => void;
}

export default function PlaceCardGrid({
  boardMode,
  places,
  onAddPlace,
  onOpen,
  ratings, distances,
  getBadgeText, getVoteSummary, onVote,
}: PlaceCardGridProps) {
  const grid = useRef<HTMLDivElement>(null);
  const lastMode = useRef<BoardMode | null>(null);
  const hasPlaces = places.length > 0;
  useLayoutEffect(() => {
    const node = grid.current;
    if (!node || !hasPlaces || lastMode.current === boardMode) return;
    lastMode.current = boardMode;
    Array.from(node.children).slice(0, 8).forEach((child, index) => {
      if (!(child instanceof HTMLElement)) return;
      child.style.setProperty("--gw-card-delay", `${index * 36}ms`);
      child.classList.add("gw-card-enter");
      child.addEventListener("animationend", () => child.classList.remove("gw-card-enter"), { once: true });
    });
  }, [boardMode, hasPlaces]);

  if (places.length === 0) {
    return (
      <div className="flex flex-col items-center justify-center rounded-card bg-sand px-6 py-16 text-center">
        <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-[9999px] bg-white text-muted">
          {boardMode === "eat" ? (
            <Utensils className="h-5 w-5" />
          ) : (
            <Compass className="h-5 w-5" />
          )}
        </div>
        <p className="font-editorial text-xl font-semibold">
          No spots yet in {boardMode === "eat" ? "Eat" : "Trip"} mode.
        </p>
        <p className="mt-1 max-w-sm text-sm text-muted">
          Add your first spot with budget, tags, and optional links.
        </p>
        <button
          type="button"
          onClick={onAddPlace}
          className="gw-state mt-5 inline-flex h-12 items-center justify-center gap-2 rounded-[8px] bg-primary px-6 text-[16px] font-medium text-white active:bg-primary-active"
        >
          <Plus className="h-4 w-4" />
          Add Place
        </button>
      </div>
    );
  }

  return (
    <div ref={grid} className="grid grid-cols-1 gap-4 min-[744px]:grid-cols-2 min-[1128px]:grid-cols-3">
      {places.map((place) => (
        <PlaceCard key={place.id} place={place} onOpen={onOpen} visited={ratings?.has(place.id) ?? false} rating={ratings?.get(place.id) ?? null}
          distance={distances.get(place.id) ?? null}
          badgeText={getBadgeText?.(place)} voteSummary={getVoteSummary?.(place) ?? null} onVote={onVote} />
      ))}
    </div>
  );
}
