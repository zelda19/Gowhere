"use client";

import { useEffect, useRef, useState } from "react";
import { BookOpen, Bookmark, CheckCircle2, Plus, Star } from "lucide-react";
import { BUDGET_LABELS } from "@/lib/constants";
import { observeScrollReveal } from "@/lib/motion";
import type { BoardMode, Member, Place, PlaceVisit } from "@/lib/types";
import { PlacePhoto } from "./PlaceCard";
import { VisitReview } from "./VisitReview";

interface DiaryProps {
  mode: BoardMode;
  places: Place[];
  visits: PlaceVisit[];
  memberId?: string;
  members: Map<string, Member>;
  onLog: () => void;
  onOpen: (place: Place) => void;
}

const stamp = new Intl.DateTimeFormat("en", { day: "numeric", month: "short", year: "numeric" });

export default function DiaryView({ mode, places, visits, memberId, members, onLog, onOpen }: DiaryProps) {
  const [everyone, setEveryone] = useState(false);
  const timelineRef = useRef<HTMLDivElement>(null);
  const byId = new Map(places.map((place) => [place.id, place]));
  const entries = visits.flatMap((visit) => {
    const place = byId.get(visit.place_id);
    return place && (everyone || visit.member_id === memberId) ? [{ place, visit }] : [];
  }).sort((a, b) => b.visit.visited_at.localeCompare(a.visit.visited_at));

  const timelineKey = entries.map((e) => `${e.place.id}:${e.visit.member_id}`).join(",");
  useEffect(() => {
    if (!timelineRef.current) return;
    return observeScrollReveal(timelineRef.current);
  }, [mode, everyone, timelineKey]);

  const visited = new Set(entries.map(({ place }) => place.id)).size;
  const rated = entries.filter(({ visit }) => visit.rating !== null);
  const average = rated.length
    ? (rated.reduce((sum, { visit }) => sum + (visit.rating ?? 0), 0) / rated.length).toFixed(1)
    : "—";
  // A shared favorite gets one keepsake, using its highest and then newest rating.
  const favorites = new Map<string, (typeof entries)[number]>();
  for (const entry of rated.sort((a, b) => (b.visit.rating ?? 0) - (a.visit.rating ?? 0))) {
    if ((entry.visit.rating ?? 0) < 4 || favorites.size === 4) break;
    if (!favorites.has(entry.place.id)) favorites.set(entry.place.id, entry);
  }

  return (
    <section className="space-y-5">
      <div className="flex items-center justify-between gap-2">
        <h1 className="text-3xl font-semibold tracking-tight">{mode === "eat" ? "Eat" : "Trip"} Diary</h1>
        <button type="button" className="gw-primary gap-1 text-sm" onClick={onLog}><Plus size={16} />Log a spot</button>
      </div>
      <div className="flex rounded-full bg-sand p-1 sm:max-w-sm">
        {["My Diary", "Everyone"].map((label, i) => (
          <button key={label} type="button" aria-pressed={everyone === (i === 1)} onClick={() => setEveryone(i === 1)}
            className="gw-state min-h-11 flex-1 rounded-full text-sm font-semibold text-muted aria-pressed:bg-mist aria-pressed:text-primary-active">
            {label}
          </button>
        ))}
      </div>
      <dl className="grid grid-cols-3 gap-2">
        {([
          ["Visited", visited, CheckCircle2, "text-sage"],
          ["Want to Try", places.length - visited, Bookmark, "text-highlight"],
          ["Avg Rating", average, Star, "text-star"],
        ] as const).map(([label, value, Icon, color]) => (
          <div key={label} className="rounded-card border border-hairline bg-white px-2 py-3 text-center">
            <dt className="text-xs font-semibold text-muted"><Icon size={17} className={`mx-auto mb-1 ${color}`} />{label}</dt>
            <dd className="mt-1 font-editorial text-3xl font-semibold">{value}</dd>
          </div>
        ))}
      </dl>
      {favorites.size > 0 && <section aria-label="Top Favorites">
        <h2 className="mb-3 text-[22px] font-semibold">Top Favorites</h2>
        <div className="flex snap-x snap-mandatory scroll-px-1 gap-3 overflow-x-auto pb-1 sm:grid sm:grid-cols-4">
          {Array.from(favorites.values(), ({ place, visit }) => (
            <button type="button" onClick={() => onOpen(place)} key={place.id} className="gw-state w-36 shrink-0 snap-start rounded-card border border-hairline bg-white p-1.5 text-left sm:w-auto sm:min-w-0">
              <div className="relative aspect-[4/3] overflow-hidden rounded-btn">
                <PlacePhoto place={place} />
                <span className="absolute right-1.5 bottom-1.5 rounded-full bg-white px-2 py-1 text-xs font-bold">
                  <span className="text-star">★</span> {visit.rating}
                </span>
              </div>
              <span className="block truncate px-1 py-2 text-sm font-bold">{place.name}</span>
            </button>
          ))}
        </div>
      </section>}
      {!entries.length ? (
        <div className="rounded-card border border-dashed border-hairline bg-white p-6 text-center">
          <BookOpen className="mx-auto mb-3 text-muted" />
          <h2 className="mb-4 text-xl">Your first entry starts here.</h2>
          <button type="button" onClick={onLog} className="gw-secondary">+ Log your first visited spot</button>
        </div>
      ) : (
        <section aria-label="Visit timeline">
          <h2 className="mb-3 text-[22px] font-semibold">Visit timeline</h2>
          <div ref={timelineRef} className="space-y-4">
            {entries.map(({ place, visit }) => (
              <article key={`${place.id}:${visit.member_id}`} className="relative isolate rounded-card border border-hairline bg-white p-4">
                <div className="gw-receipt mb-3 flex flex-wrap justify-between gap-2 pb-3 text-xs font-semibold text-muted">
                  <time dateTime={visit.visited_at} className="font-mono uppercase tracking-wider">{stamp.format(new Date(`${visit.visited_at}T00:00:00`))}</time>
                  {everyone && <span className="break-all text-sage">{members.get(visit.member_id)?.display_name}</span>}
                </div>
                <div className="flex items-center gap-3">
                  <div className="size-16 shrink-0 overflow-hidden rounded-btn"><PlacePhoto place={place} /></div>
                  <div className="min-w-0 flex-1">
                    <h3 className="font-editorial text-xl leading-tight font-semibold wrap-anywhere"><button type="button" onClick={() => onOpen(place)} className="min-h-11 text-left after:absolute after:inset-0">{place.name}</button></h3>
                    <p className="mt-1 text-sm text-muted wrap-anywhere">{[BUDGET_LABELS[place.budget_tier], ...place.tags].join(" · ")}</p>
                  </div>
                </div>
                <p className="my-2 text-sm font-semibold text-star">{visit.rating ? `★ ${visit.rating}/5` : "Unrated"}</p>
                <VisitReview entry={visit} />
              </article>
            ))}
          </div>
        </section>
      )}
    </section>
  );
}
