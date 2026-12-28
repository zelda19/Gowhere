"use client";

import { useState } from "react";
import { hapticTick } from "@/lib/motion";
import { Star } from "lucide-react";

export default function StarPicker({ rating, disabled, onChange }: {
  rating: number | null;
  disabled?: boolean;
  onChange: (rating: number) => void;
}) {
  const [pop, setPop] = useState({ stars: 0, count: 0 });
  return (
    <div role="group" aria-label="Visit rating" className="text-star">
      <p className="text-sm font-semibold text-muted">{rating === null ? "Rate this visit (optional)" : `★ ${rating}/5`}</p>
      <div className="flex flex-wrap">
        {[1, 2, 3, 4, 5].map((stars) => (
          <button key={stars} type="button" disabled={disabled} aria-pressed={rating === stars}
            aria-label={`${stars} ${stars === 1 ? "star" : "stars"}`}
            onClick={() => {
              hapticTick();
              setPop((current) => ({ stars, count: current.count + 1 }));
              onChange(stars);
            }} className="gw-state grid size-11 place-items-center rounded-[8px] disabled:opacity-50">
            <Star key={pop.stars === stars ? pop.count : 0} className={pop.stars === stars ? "gw-pop" : undefined} aria-hidden="true" size={20} fill={stars <= (rating ?? 0) ? "currentColor" : "none"} />
          </button>
        ))}
      </div>
    </div>
  );
}
