"use client";

import { useState } from "react";
import { BUDGET_LABELS } from "@/lib/constants";
import { isHttpUrl } from "@/lib/place-fields";
import type { Member, Place, PlaceVisit, VisitDetails, VoteType } from "@/lib/types";
import BottomSheet from "./BottomSheet";
import { MapsLink, PlacePhoto, UpvoteButton, type VoteSummary } from "./PlaceCard";
import PhotoUploadField from "./PhotoUploadField";
import StarPicker from "./StarPicker";
import { ReviewFields, VisitReview } from "./VisitReview";

export default function SpotDetailSheet({ place, distance, shareCode, memberId, members, visits, pending, onSave, onJoin, onEdit, onClose, vote, onVote }: {
  place: Place; distance?: number; shareCode: string; memberId: string | null; members: Map<string, Member>;
  visits: PlaceVisit[]; pending: boolean; onSave: (visited: boolean, rating: number | null, details: VisitDetails) => Promise<boolean>;
  onJoin: () => void; onEdit: () => void; onClose: () => void; vote: VoteSummary | null;
  onVote: (place: Place, type: VoteType | null) => void;
}) {
  const mine = visits.find((entry) => entry.member_id === memberId);
  const [visited, setVisited] = useState(Boolean(mine));
  const [rating, setRating] = useState(mine?.rating ?? null);
  const [note, setNote] = useState(mine?.review_note ?? "");
  const [dishes, setDishes] = useState(mine?.dishes ?? []);
  const [photo, setPhoto] = useState(mine?.photo_url ?? "");
  const [uploading, setUploading] = useState(false);
  const [status, setStatus] = useState("");
  const [error, setError] = useState("");
  const friends = visits.filter((entry) => entry.member_id !== memberId);

  return <BottomSheet title={place.name} onClose={onClose}>
    <div className="space-y-4">
      <div className="aspect-[4/3] overflow-hidden rounded-card"><PlacePhoto place={place} /></div>
      <div className="space-y-2">
        <p className="text-sm text-muted">
          {[BUDGET_LABELS[place.budget_tier], place.est_cost_php !== null ? `~${place.est_cost_php} PHP/person` : null,
            distance !== undefined ? `${distance.toFixed(1)} km away` : null, ...place.tags].filter(Boolean).join(" · ")}
        </p>
        {place.address && <p className="text-sm break-words">{place.address}</p>}
        {place.notes && <p className="text-sm whitespace-pre-wrap break-words">{place.notes}</p>}
        <div className="flex flex-wrap items-center gap-3">
          <MapsLink place={place} label="Open Maps" />
          {isHttpUrl(place.source_url) && <a href={place.source_url} target="_blank" rel="noopener noreferrer" className="gw-secondary">Source</a>}
          <button type="button" onClick={onEdit} className="gw-secondary">Edit</button>
        </div>
      </div>
      {vote && <section className="gw-receipt flex flex-wrap items-center gap-3 pb-3" aria-label="Outing votes">
        <UpvoteButton place={place} up={vote.myVote === "up"} pending={vote.pending} onVote={onVote} />
        <button type="button" className="gw-secondary aria-pressed:border-error aria-pressed:text-error"
          disabled={vote.pending} aria-pressed={vote.myVote === "veto"} onClick={() => onVote(place, vote.myVote === "veto" ? null : "veto")}>Veto</button>
        <span className="text-sm text-muted">{vote.upCount} up · {vote.vetoCount} veto</span>
      </section>}
      <form className="gw-receipt space-y-3 pb-4" onChange={() => setStatus("")} onSubmit={async (event) => {
        event.preventDefault();
        if (pending || uploading) return;
        setStatus("");
        setError("");
        if (visited && photo.trim() && !isHttpUrl(photo)) { setError("Use an HTTP or HTTPS photo URL."); return; }
        const saved = await onSave(visited, rating, { review_note: note.trim() || null, dishes, photo_url: photo.trim() || null });
        if (saved) setStatus(visited ? "Diary entry saved." : "Diary entry removed.");
        else setError("Could not save your diary entry. Try again.");
      }}>
        <h3 className="font-editorial text-xl font-semibold">Your Visit Diary</h3>
        {memberId ? <>
          <button type="button" className="gw-secondary aria-pressed:border-sage aria-pressed:text-sage" aria-pressed={visited}
            disabled={uploading || pending} onClick={() => { setStatus(""); setVisited(!visited); }}>{visited ? "Visited ✓" : "Mark visited"}</button>
          {visited && <fieldset disabled={pending} className="min-w-0 space-y-3">
            <StarPicker rating={rating} onChange={(stars) => setRating(rating === stars ? null : stars)} />
            <ReviewFields note={note} setNote={setNote} dishes={dishes} setDishes={setDishes} />
            <PhotoUploadField value={photo} onChange={setPhoto} shareCode={shareCode} memberId={memberId} onBusy={setUploading} />
          </fieldset>}
          {(visited || mine) && <button type="submit" className="gw-primary" disabled={pending || uploading}>Save Diary Entry</button>}
          {status && <p role="status" className="text-sm text-sage">{status}</p>}
          {error && <p role="alert" className="text-sm text-error">{error}</p>}
        </> : <button type="button" className="gw-primary" onClick={onJoin}>Choose member to log a visit</button>}
      </form>
      <section className="space-y-3">
        <h3 className="font-editorial text-xl font-semibold">Friends&apos; Logs</h3>
        {!friends.length && <p className="text-sm text-muted">No other visits logged yet.</p>}
        {friends.map((entry) => <article className="gw-receipt space-y-2 pb-3" key={entry.member_id}>
          <p className="break-words font-semibold">{members.get(entry.member_id)?.display_name ?? "Member"} · {entry.rating ? `★ ${entry.rating}/5` : "Visited"}</p>
          <VisitReview entry={entry} />
        </article>)}
      </section>
    </div>
  </BottomSheet>;
}
