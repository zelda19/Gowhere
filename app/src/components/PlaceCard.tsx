"use client";

import { useEffect, useRef, useState } from "react";
import { isHttpUrl } from "@/lib/place-fields";
import { Coffee, Compass, ExternalLink, Heart, Soup, Utensils } from "lucide-react";
import { BUDGET_LABELS } from "@/lib/constants";
import type { Place, VoteType } from "@/lib/types";

import { hapticTick } from "@/lib/motion";

export interface VoteSummary {
  upCount: number;
  vetoCount: number;
  myVote: VoteType | null;
  pending: boolean;
}

interface PlaceCardProps {
  place: Place;
  onOpen: (place: Place) => void;
  visited: boolean;
  rating: number | null;
  distance: number | null;
  badgeText?: string | null;
  voteSummary?: VoteSummary | null;
  onVote?: (place: Place, voteType: VoteType | null) => void;
}

export default function PlaceCard({ place, onOpen, visited, rating, distance, badgeText, voteSummary, onVote }: PlaceCardProps) {
  return <article className="relative isolate overflow-hidden rounded-[16px] border border-hairline bg-white hover:shadow-gw">
    <div className="relative aspect-[4/3] w-full overflow-hidden bg-sand">
      <PlacePhoto place={place} />
      <span className="absolute top-3 left-3 max-w-[75%] rounded-full bg-white px-3 py-1 text-xs font-semibold">
        {badgeText ?? (visited ? rating === null ? "Visited ✓" : `★ ${rating}/5` : "Want to try")}
      </span>
    </div>
    {voteSummary && onVote && <div className="absolute top-3 right-3 z-10">
      <UpvoteButton place={place} up={voteSummary.myVote === "up"} pending={voteSummary.pending} onVote={onVote} />
    </div>}
    <div className="space-y-1.5 p-4">
      <div className="flex items-start justify-between gap-2">
        <h3 className="min-w-0 flex-1 truncate font-editorial text-[21px] font-semibold leading-tight">
          <button type="button" onClick={() => onOpen(place)} className="min-h-11 max-w-full truncate text-left after:absolute after:inset-0">{place.name}</button>
        </h3>
        <span className="shrink-0 whitespace-nowrap rounded-full bg-sand px-2 py-1 text-xs font-semibold">{BUDGET_LABELS[place.budget_tier]}</span>
      </div>
      <p className="truncate text-sm text-muted">{[distance === null ? null : `${distance.toFixed(1)} km away`, ...place.tags].filter(Boolean).join(" · ")}</p>
      <div className="flex flex-wrap justify-between gap-2 text-xs font-semibold text-muted">
        <span>{rating !== null ? `★ ${rating}/5` : visited ? "Visit logged" : "Tap to log"}</span>
        {voteSummary && <span>{voteSummary.upCount} up · {voteSummary.vetoCount} veto</span>}
      </div>
    </div>
  </article>;
}

export function MapsLink({ place, label = "Maps" }: { place: Place; label?: string }) {
  const query = place.lat !== null && place.lng !== null
    ? `${place.lat},${place.lng}` : encodeURIComponent([place.name, place.address].filter(Boolean).join(", "));
  const url = isHttpUrl(place.maps_url) ? place.maps_url : `https://www.google.com/maps?q=${query}`;
  if (!isHttpUrl(url)) return null;
  return <a className="gw-state inline-flex min-h-11 items-center gap-1 text-sm font-semibold" href={url} target="_blank" rel="noopener noreferrer">
    {label} <ExternalLink size={14} />
  </a>;
}

export function UpvoteButton({ place, up, pending, onVote }: {
  place: Place; up: boolean; pending: boolean; onVote: (place: Place, vote: VoteType | null) => void;
}) {
  return <button type="button" disabled={pending} aria-label={`Upvote ${place.name}`} aria-pressed={up}
    className="gw-state shadow-gw grid size-11 shrink-0 place-items-center rounded-full bg-white hover:bg-sand"
    onClick={() => { hapticTick(); onVote(place, up ? null : "up"); }}>
    <Heart size={18} className={up ? "fill-primary text-primary" : "text-ink"} />
  </button>;
}

export function PlacePhoto({ place }: { place: Place }) {
  const [failedImage, setFailedImage] = useState<string | null>(null);
  const imageRef = useRef<HTMLImageElement>(null);
  useEffect(() => {
    const image = imageRef.current;
    if (image?.complete && image.naturalWidth === 0) setFailedImage(place.image_url);
  }, [place.image_url]);

  if (isHttpUrl(place.image_url) && failedImage !== place.image_url) {
    return (
      // eslint-disable-next-line @next/next/no-img-element
      <img ref={imageRef} src={place.image_url} alt={place.name}
        onError={() => setFailedImage(place.image_url)} className="h-full w-full object-cover" />
    );
  }
  const Icon = place.board_mode === "trip" ? Compass
    : place.tags.includes("ramen") ? Soup
    : place.tags.includes("coffee") || place.tags.includes("cafe") ? Coffee : Utensils;
  return (
    <div aria-hidden="true" className="gw-stamp flex h-full w-full items-center justify-center bg-sand text-muted">
      <div className="flex -rotate-6 flex-col items-center justify-center rounded-full border border-dashed border-current">
        <Icon strokeWidth={1.5} />
        <span className="max-w-[85%] truncate font-editorial font-semibold capitalize">{place.tags[0] || place.board_mode}</span>
      </div>
    </div>
  );
}
