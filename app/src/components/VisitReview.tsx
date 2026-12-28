"use client";

import { useState } from "react";
import { Plus, X } from "lucide-react";
import { isHttpUrl } from "@/lib/place-fields";
import type { DishVerdict, VisitDetails, VisitDish } from "@/lib/types";

const verdicts: DishVerdict[] = ["loved", "liked", "skip"];
const tone = { loved: "bg-mist text-sage", liked: "bg-sand text-ink", skip: "bg-error/10 text-error" };

export function VisitReview({ entry, showPhoto = true }: { entry: VisitDetails; showPhoto?: boolean }) {
  return <div className="space-y-2">
    {entry.review_note && <blockquote className="border-l-2 border-hairline pl-3 text-sm break-words italic">“{entry.review_note}”</blockquote>}
    {entry.dishes?.length > 0 && <ul className="flex flex-wrap gap-2">
      {entry.dishes.map((dish, i) => <li key={i} className={`rounded-full px-3 py-1 text-xs font-semibold break-all ${tone[dish.verdict]}`}>
        <span className="capitalize">{dish.verdict}</span> · {dish.name}
      </li>)}
    </ul>}
    {showPhoto && isHttpUrl(entry.photo_url) && (
      // eslint-disable-next-line @next/next/no-img-element
      <img src={entry.photo_url} alt="Visit photo" loading="lazy" className="max-h-56 w-full rounded-card object-cover" />
    )}
  </div>;
}

export function ReviewFields({ note, dishes, setNote, setDishes }: {
  note: string; dishes: VisitDish[]; setNote: (note: string) => void; setDishes: (dishes: VisitDish[]) => void;
}) {
  const [name, setName] = useState("");
  const [verdict, setVerdict] = useState<DishVerdict>("loved");
  function addDish() {
    if (!name.trim() || dishes.length === 15) return;
    setDishes([...dishes, { name: name.trim(), verdict }]);
    setName("");
  }
  return <div className="space-y-3">
    <label className="block text-sm font-semibold">Review note
      <textarea value={note} onChange={(event) => setNote(event.target.value)} maxLength={500} rows={3}
        className="mt-1 w-full rounded-btn border border-hairline p-3 text-[16px] font-normal" placeholder="What would you tell a friend?" />
    </label>
    <div className="space-y-2">
      <p className="text-sm font-semibold">Dish tags</p>
      {dishes.map((dish, i) => <div key={i} className={`flex items-center justify-between rounded-btn pl-3 text-sm ${tone[dish.verdict]}`}>
        <span className="break-all">{dish.name} · <span className="capitalize">{dish.verdict}</span></span>
        <button type="button" aria-label={`Remove ${dish.name}`} className="gw-state grid size-11 shrink-0 place-items-center" onClick={() => setDishes(dishes.filter((_, index) => i !== index))}><X size={16} /></button>
      </div>)}
      {dishes.length < 15 && <>
        <div className="flex gap-2">
          <input aria-label="Dish name" value={name} maxLength={60} onChange={(event) => setName(event.target.value)}
            onKeyDown={(event) => { if (event.key === "Enter") { event.preventDefault(); addDish(); } }}
            placeholder="Dish name" className="min-h-11 min-w-0 flex-1 rounded-btn border border-hairline px-3 text-[16px]" />
          <button type="button" className="gw-secondary gap-1" disabled={!name.trim()} onClick={addDish}><Plus size={16} />Add dish</button>
        </div>
        <div className="flex gap-2" aria-label="Dish verdict">
          {verdicts.map((choice) => <button key={choice} type="button" aria-pressed={verdict === choice} onClick={() => setVerdict(choice)}
            className={`gw-state min-h-11 rounded-full border px-3 text-sm capitalize ${verdict === choice ? `border-highlight ${tone[choice]}` : "border-hairline"}`}>{choice}</button>)}
        </div>
      </>}
    </div>
  </div>;
}
