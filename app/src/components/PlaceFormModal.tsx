"use client";

import { useEffect, useState } from "react";
import { X } from "lucide-react";
import { BUDGET_LABELS, PRESET_TAGS } from "@/lib/constants";
import type { BoardMode, BudgetTier, Pin, Place, PlaceVisit, VisitDish } from "@/lib/types";

import { Sheet } from "./BottomSheet";
import { hapticTick } from "@/lib/motion";
import { isShortMapsUrl, parseGoogleMapsCoords } from "@/lib/maps-parser";
import StarPicker from "./StarPicker";
import PhotoUploadField from "./PhotoUploadField";
import { ReviewFields } from "./VisitReview";
import MapPicker from "./MapPicker";

interface PlaceFormModalProps {
  open: boolean;
  shareCode: string;
  activeMemberId: string | null;
  defaultMode: BoardMode;
  defaultVisited?: boolean;
  editingPlace: Place | null;
  initialPin?: Pin | null;
  onClose: () => void;
  onDeleted: (id: string) => void;
  onSaved: (place: Place, isEdit: boolean, visit?: PlaceVisit | null, warning?: string) => void;
  onNeedMember: () => void;
}

export default function PlaceFormModal({
  open,
  shareCode,
  activeMemberId,
  defaultMode,
  defaultVisited = false,
  editingPlace,
  initialPin = null,
  onClose,
  onDeleted,
  onSaved,
  onNeedMember,
}: PlaceFormModalProps) {
  const [boardMode, setBoardMode] = useState<BoardMode>(defaultMode);
  const [name, setName] = useState("");
  const [budgetTier, setBudgetTier] = useState<BudgetTier>(2);
  const [estCostPhp, setEstCostPhp] = useState("");
  const [tags, setTags] = useState<string[]>([]);
  const [customTag, setCustomTag] = useState("");
  const [imageUrl, setImageUrl] = useState("");
  const [mapsUrl, setMapsUrl] = useState("");
  const [sourceUrl, setSourceUrl] = useState("");
  const [pin, setPin] = useState<Pin | null>(null);
  const [address, setAddress] = useState("");
  const [notes, setNotes] = useState("");
  const [markVisited, setMarkVisited] = useState(defaultVisited);
  const [rating, setRating] = useState<number | null>(null);
  const [review, setReview] = useState("");
  const [dishes, setDishes] = useState<VisitDish[]>([]);
  const [uploading, setUploading] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!open) return;
    setConfirmDelete(false);
    setError(null);
    setMarkVisited(defaultVisited);
    setRating(null);
    setReview("");
    setDishes([]);
    setUploading(false);
    const seedPin =
      initialPin ??
      (editingPlace && editingPlace.lat !== null && editingPlace.lng !== null
        ? { lat: editingPlace.lat, lng: editingPlace.lng, address: editingPlace.address ?? undefined }
        : null);
    setAddress(
      editingPlace?.address ??
        (seedPin?.address && seedPin.address !== "My location" ? seedPin.address : "")
    );
    setPin(seedPin);
    if (editingPlace) {
      setBoardMode(editingPlace.board_mode);
      setName(editingPlace.name);
      setBudgetTier(editingPlace.budget_tier);
      setEstCostPhp(
        editingPlace.est_cost_php !== null
          ? String(editingPlace.est_cost_php)
          : ""
      );
      setTags(editingPlace.tags ?? []);
      setCustomTag("");
      setImageUrl(editingPlace.image_url ?? "");
      setMapsUrl(editingPlace.maps_url ?? "");
      setSourceUrl(editingPlace.source_url ?? "");
      setNotes(editingPlace.notes ?? "");
    } else {
      setBoardMode(defaultMode);
      setName("");
      setBudgetTier(2);
      setEstCostPhp("");
      setTags([]);
      setCustomTag("");
      setImageUrl("");
      setMapsUrl("");
      setSourceUrl("");
      setNotes("");
    }
  }, [open, editingPlace, initialPin, defaultMode, defaultVisited]);

  if (!open) return null;

  const detected = parseGoogleMapsCoords(mapsUrl);

  async function deletePlace() {
    if (!editingPlace || !confirmDelete || submitting || uploading) return;
    if (!activeMemberId) return onNeedMember();
    setSubmitting(true);
    setError(null);
    try {
      const response = await fetch(`/api/workspaces/${shareCode}/places/${editingPlace.id}`, {
        method: "DELETE",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ member_id: activeMemberId }),
      });
      const result = await response.json();
      if (!response.ok || result.deletedId !== editingPlace.id) {
        setError(result.error ?? "Could not delete place.");
        return;
      }
      onDeleted(editingPlace.id);
    } catch {
      setError("Could not delete place. Check your connection.");
    } finally {
      setSubmitting(false);
    }
  }

  function toggleTag(tag: string) {
    setTags((prev) =>
      prev.includes(tag) ? prev.filter((t) => t !== tag) : [...prev, tag]
    );
  }

  function addCustomTag() {
    const cleaned = customTag.trim().toLowerCase();
    if (!cleaned) return;
    if (!tags.includes(cleaned)) {
      setTags((prev) => [...prev, cleaned]);
    }
    setCustomTag("");
  }

  async function handleSubmit(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (uploading || submitting || confirmDelete) return;
    setError(null);

    if (!activeMemberId) {
      onNeedMember();
      return;
    }

    const trimmedName = name.trim();
    if (!trimmedName) {
      setError("Place name is required.");
      return;
    }

    const parsedCost =
      estCostPhp.trim() === "" ? null : Number.parseInt(estCostPhp.trim(), 10);
    if (
      parsedCost !== null &&
      (!Number.isInteger(parsedCost) || parsedCost < 0)
    ) {
      setError("Estimated cost must be a whole number (0 or higher).");
      return;
    }

    setSubmitting(true);
    try {
      const isEdit = Boolean(editingPlace);
      const endpoint = isEdit
        ? `/api/workspaces/${shareCode}/places/${editingPlace!.id}`
        : `/api/workspaces/${shareCode}/places`;

      const payload = {
        board_mode: boardMode,
        name: trimmedName,
        budget_tier: budgetTier,
        est_cost_php: parsedCost,
        tags,
        lat: pin?.lat ?? null,
        lng: pin?.lng ?? null,
        address: address.trim() || null,
        image_url: imageUrl.trim() || null,
        maps_url: mapsUrl.trim() || null,
        source_url: sourceUrl.trim() || null,
        notes: notes.trim() || null,
        ...(isEdit
          ? { member_id: activeMemberId }
          : { added_by: activeMemberId, mark_visited: markVisited, rating: markVisited ? rating : null,
              ...(markVisited ? { review_note: review.trim() || null, dishes, photo_url: imageUrl.trim() || null } : {}) }),
      };

      const response = await fetch(endpoint, {
        method: isEdit ? "PATCH" : "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });

      const data = (await response.json()) as {
        place?: Place;
        visit?: PlaceVisit | null;
        warning?: string;
        error?: string;
      };

      if (!response.ok || !data.place) {
        setError(data.error ?? "Could not save place.");
        setSubmitting(false);
        return;
      }

      setSubmitting(false);
      onSaved(data.place, isEdit, data.visit, data.warning);
    } catch {
      setError("Network error. Please try again.");
      setSubmitting(false);
    }
  }

  const presetTags = PRESET_TAGS[boardMode];

  return (
    <Sheet labelledBy="place-modal-title" onClose={onClose} className="flex flex-col min-[744px]:max-w-[560px]">
      {(dismiss) => <>
        <div className="gw-receipt flex items-center justify-between px-6 py-3">
          <button
            type="button"
            onClick={dismiss}
            className="gw-state flex h-11 w-11 items-center justify-center rounded-full bg-sand text-ink"
            aria-label="Close"
          >
            <X className="h-4 w-4" />
          </button>
          <h2
            id="place-modal-title"
            className="text-xl font-semibold text-ink"
          >
            {editingPlace ? "Edit place" : "Add a place"}
          </h2>
          <div className="w-11" />
        </div>

        <form onSubmit={handleSubmit} className="overflow-y-auto overscroll-contain px-6 pt-5 pb-[max(1rem,env(safe-area-inset-bottom))]">
          <div className="space-y-4">
            <div>
              <span className="mb-1.5 block text-[14px] font-medium text-ink">
                Mode
              </span>
              <div className="inline-flex rounded-full bg-sand p-1">
                {(["eat", "trip"] as const).map((mode) => (
                  <button
                    key={mode}
                    type="button"
                    onClick={() => setBoardMode(mode)}
                    className={`gw-state min-h-11 rounded-[9999px] px-4 py-1.5 text-[14px] font-medium capitalize ${
                      boardMode === mode
                        ? "bg-mist text-primary-active"
                        : "text-muted"
                    }`}
                  >
                    {mode}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <label
                htmlFor="place-name"
                className="mb-1.5 block text-[14px] font-medium text-ink"
              >
                Place name *
              </label>
              <input
                id="place-name"
                type="text"
                maxLength={120}
                placeholder="e.g. Mendokoro Ramenba"
                value={name}
                onChange={(e) => setName(e.target.value)}
                className="h-14 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
              />
            </div>

            {!editingPlace && <div>
              <button type="button" aria-pressed={markVisited} disabled={submitting}
                className="gw-secondary aria-pressed:border-sage aria-pressed:bg-sage aria-pressed:text-white"
                onClick={() => { hapticTick(); setMarkVisited(!markVisited); }}>
                {markVisited && <span aria-hidden="true" className="gw-pop mr-1">✓</span>}I&apos;ve been here already
              </button>
              {markVisited && <div className="mt-2 space-y-3">
                <StarPicker rating={rating} disabled={submitting} onChange={(stars) => setRating(rating === stars ? null : stars)} />
                <ReviewFields note={review} setNote={setReview} dishes={dishes} setDishes={setDishes} />
              </div>}
            </div>}

            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div>
                <span className="mb-1.5 block text-[14px] font-medium text-ink">
                  Budget tier *
                </span>
                <div className="grid grid-cols-2 gap-2">
                  {([1, 2, 3, 4] as BudgetTier[]).map((tier) => (
                    <button
                      key={tier}
                      type="button"
                      onClick={() => setBudgetTier(tier)}
                      className={`gw-state min-h-11 rounded-full border px-3 text-[13px] font-medium whitespace-nowrap ${
                        budgetTier === tier
                          ? "border-highlight bg-mist text-primary-active"
                          : "border-hairline bg-white text-ink"
                      }`}
                    >
                      {BUDGET_LABELS[tier]}
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <label
                  htmlFor="est-cost"
                  className="mb-1.5 block text-[14px] font-medium text-ink"
                >
                  Est. cost (PHP/person)
                </label>
                <input
                  id="est-cost"
                  type="number"
                  min={0}
                  step={1}
                  placeholder="450"
                  value={estCostPhp}
                  onChange={(e) => setEstCostPhp(e.target.value)}
                  className="h-11 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
                />
              </div>
            </div>

            <div>
              <span className="mb-1.5 block text-[14px] font-medium text-ink">
                Tags (cuisine / vibe)
              </span>
              <div className="flex flex-wrap gap-2">
                {Array.from(new Set([...presetTags, ...tags])).map((tag) => {
                  const active = tags.includes(tag);
                  return (
                    <button
                      key={tag}
                      type="button"
                      onClick={() => toggleTag(tag)}
                      className={`gw-state min-h-11 rounded-[9999px] px-3 py-1.5 text-[13px] font-medium ${
                        active
                          ? "bg-mist text-primary-active"
                          : "bg-sand text-ink hover:bg-hairline"
                      }`}
                    >
                      {tag}
                    </button>
                  );
                })}
              </div>
              <div className="mt-2 flex gap-2">
                <input
                  type="text"
                  placeholder="Add custom tag"
                  value={customTag}
                  onChange={(e) => setCustomTag(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === "Enter") {
                      e.preventDefault();
                      addCustomTag();
                    }
                  }}
                  className="h-11 min-w-0 flex-1 rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
                />
                <button
                  type="button"
                  onClick={addCustomTag}
                  className="gw-state h-11 rounded-[8px] border border-ink bg-white px-4 text-[14px] font-medium text-ink"
                >
                  Add
                </button>
              </div>
            </div>

            <div className="space-y-2">
              <h3 className="text-sm font-medium">Location (optional)</h3>
              <MapPicker pin={pin} onChange={(next) => {
                setPin(next);
                if (next?.address && next.address !== "My location") setAddress(next.address);
              }} />
              <label className="block text-sm font-medium">
                Address (optional)
                <input value={address} onChange={(event) => setAddress(event.target.value)}
                  className="mt-1 min-h-11 w-full rounded-[8px] border border-hairline px-3 text-[16px]" />
              </label>
            </div>

            <PhotoUploadField value={imageUrl} onChange={setImageUrl} shareCode={shareCode}
              memberId={activeMemberId} onBusy={setUploading} disabled={submitting} />

            <div>
              <label
                htmlFor="maps-url"
                className="mb-1.5 block text-[14px] font-medium text-ink"
              >
                Google Maps URL (optional)
              </label>
              <input
                id="maps-url"
                type="url"
                placeholder="https://maps.google.com/..."
                value={mapsUrl}
                onChange={(e) => {
                  const url = e.target.value;
                  setMapsUrl(url);
                  if (!pin) setPin(parseGoogleMapsCoords(url));
                }}
                className="h-12 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
              />
              <p role="status" className="mt-1 text-sm text-muted">
                {detected ? "Pin detected from Maps link" : isShortMapsUrl(mapsUrl)
                  ? "Short Maps links don't include coordinates. Tap Pick on map or search above to pin." : null}
              </p>
              {detected && (pin?.lat !== detected.lat || pin?.lng !== detected.lng) && (
                <button type="button" className="gw-secondary mt-2" onClick={() => setPin(detected)}>
                  Update pin from Maps link
                </button>
              )}
            </div>

            <div>
              <label
                htmlFor="source-url"
                className="mb-1.5 block text-[14px] font-medium text-ink"
              >
                Source URL (TikTok / IG / blog, optional)
              </label>
              <input
                id="source-url"
                type="url"
                placeholder="https://..."
                value={sourceUrl}
                onChange={(e) => setSourceUrl(e.target.value)}
                className="h-12 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
              />
            </div>

            <div>
              <label
                htmlFor="place-notes"
                className="mb-1.5 block text-[14px] font-medium text-ink"
              >
                Notes (optional)
              </label>
              <textarea
                id="place-notes"
                rows={2}
                placeholder="Order the shoyu, parking tips..."
                value={notes}
                onChange={(e) => setNotes(e.target.value)}
                className="w-full rounded-[8px] border border-hairline bg-white px-3 py-2.5 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
              />
            </div>

            {error ? (
              <p className="text-[14px] text-error" role="alert">
                {error}
              </p>
            ) : null}

            <button
              type="submit"
              disabled={submitting || uploading || confirmDelete}
              className="gw-state flex h-12 w-full items-center justify-center rounded-[8px] bg-primary px-6 text-[16px] font-medium text-white active:bg-primary-active disabled:cursor-not-allowed disabled:bg-primary-disabled"
            >
              {submitting && !confirmDelete
                ? "Saving..."
                : editingPlace
                  ? "Save Changes"
                  : "Save Place"}
            </button>
            {editingPlace && <div className="border-t border-hairline pt-3 text-center text-sm">
              {confirmDelete ? <>
                <p className="mb-2 wrap-anywhere">Delete {editingPlace.name} and everyone’s visits and votes for it? This can’t be undone.</p>
                <div className="flex justify-center gap-3">
                  <button type="button" className="gw-secondary" disabled={submitting}
                    onClick={() => setConfirmDelete(false)}>Cancel</button>
                  <button type="button" className="gw-state min-h-11 rounded-btn bg-error px-4 font-semibold text-white"
                    disabled={submitting || uploading} onClick={deletePlace}>
                    {submitting ? "Deleting…" : "Confirm delete"}
                  </button>
                </div>
              </> : <button type="button" className="gw-state min-h-11 px-4 font-semibold text-error"
                disabled={submitting || uploading} onClick={() => setConfirmDelete(true)}>Delete place</button>}
            </div>}
          </div>
        </form>
      </>}
    </Sheet>
  );
}
