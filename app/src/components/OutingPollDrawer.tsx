"use client";

import { useEffect, useState } from "react";
import { Lock, Shuffle, Users } from "lucide-react";
import { BUDGET_LABELS } from "@/lib/constants";
import type {
  BoardMode,
  BudgetTier,
  Member,
  Outing,
  Pin,
  Place,
  Rsvp,
  RsvpStatus,
  Vote,
} from "@/lib/types";
import BottomSheet from "./BottomSheet";
import MapPicker from "./MapPicker";
import StarPicker from "./StarPicker";

interface OutingPollDrawerProps {
  mode: "create" | "poll";
  shareCode: string;
  boardMode: BoardMode;
  activeMember: Member;
  outing: Outing | null;
  members: Member[];
  places: Place[];
  rsvps: Rsvp[];
  votes: Vote[];
  visitedIds: Set<string>;
  myRatings: Map<string, number | null>;
  pendingVisitIds: Set<string>;
  onClose: () => void;
  onRefresh: () => Promise<void>;
  onTieBreak: (tiedPlaces: Place[]) => void;
  onMarkWinnerVisited: (place: Place, rating?: number) => Promise<boolean>;
  onSwitchToCreate: () => void;
}

export default function OutingPollDrawer({
  mode,
  shareCode,
  boardMode,
  activeMember,
  outing,
  members,
  places,
  rsvps,
  votes,
  visitedIds,
  myRatings,
  pendingVisitIds,
  onClose,
  onRefresh,
  onTieBreak,
  onMarkWinnerVisited,
  onSwitchToCreate,
}: OutingPollDrawerProps) {
  // Create form state
  const [title, setTitle] = useState("");
  const [anchorLabel, setAnchorLabel] = useState("");
  const [anchorPin, setAnchorPin] = useState<Pin | null>(null);
  const [plannedDate, setPlannedDate] = useState("");
  const [maxVotes, setMaxVotes] = useState(3);
  const [creating, setCreating] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);

  // RSVP form state
  const myRsvp = outing
    ? rsvps.find(
        (r) => r.outing_id === outing.id && r.member_id === activeMember.id
      ) ?? null
    : null;
  const [rsvpBudget, setRsvpBudget] = useState<BudgetTier | null>(
    myRsvp?.max_budget_tier ?? null
  );
  const [dietaryNote, setDietaryNote] = useState(myRsvp?.dietary_note ?? "");
  const [savingRsvp, setSavingRsvp] = useState(false);
  const [feedback, setFeedback] = useState("");
  useEffect(() => {
    setRsvpBudget(myRsvp?.max_budget_tier ?? null);
  }, [outing?.id, activeMember.id, myRsvp?.max_budget_tier]);
  useEffect(() => {
    setDietaryNote(myRsvp?.dietary_note ?? "");
  }, [outing?.id, activeMember.id, myRsvp?.dietary_note]);
  const [actionError, setActionError] = useState<string | null>(null);
  const [lockingId, setLockingId] = useState<string | null>(null);
  const [markingDone, setMarkingDone] = useState(false);

  const memberById = new Map(members.map((m) => [m.id, m]));

  async function handleCreate(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setFormError(null);
    const trimmed = title.trim();
    if (!trimmed) {
      setFormError("Please enter an outing title.");
      return;
    }
    setCreating(true);
    try {
      const res = await fetch(`/api/workspaces/${shareCode}/outings`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          member_id: activeMember.id,
          board_mode: boardMode,
          title: trimmed,
          anchor_label: anchorLabel.trim() || anchorPin?.address || null,
          anchor_lat: anchorPin?.lat ?? null,
          anchor_lng: anchorPin?.lng ?? null,
          planned_date: plannedDate || null,
          max_votes_per_member: maxVotes,
        }),
      });
      const data = (await res.json()) as { error?: string };
      if (!res.ok) {
        setFormError(data.error ?? "Could not create outing.");
        setCreating(false);
        return;
      }
      await onRefresh();
      onClose();
    } catch {
      setFormError("Network error. Please try again.");
      setCreating(false);
    }
  }

  async function saveRsvp(status: RsvpStatus, newBudget?: BudgetTier | null) {
    if (!outing || savingRsvp) return;
    const budgetOnly = newBudget !== undefined;
    setActionError(null);
    setSavingRsvp(true);
    setFeedback("");
    try {
      const res = await fetch(
        `/api/workspaces/${shareCode}/outings/${outing.id}/rsvp`,
        {
          method: "PUT",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            member_id: activeMember.id,
            status,
            max_budget_tier: budgetOnly ? newBudget : rsvpBudget,
            dietary_note: budgetOnly ? myRsvp?.dietary_note : dietaryNote.trim() || null,
          }),
        }
      );
      const data = (await res.json()) as { error?: string };
      if (!res.ok) {
        if (budgetOnly) setRsvpBudget(myRsvp?.max_budget_tier ?? null);
        setActionError(data.error ?? "Could not save RSVP.");
        return;
      }
      await onRefresh();
      setFeedback(budgetOnly ? "Budget saved." : "RSVP saved.");
    } catch {
      if (budgetOnly) setRsvpBudget(myRsvp?.max_budget_tier ?? null);
      setActionError("Network error. Please try again.");
    } finally {
      setSavingRsvp(false);
    }
  }

  async function handleLockWinner(placeId: string) {
    if (!outing || lockingId) return;
    setActionError(null);
    setLockingId(placeId);
    try {
      const res = await fetch(
        `/api/workspaces/${shareCode}/outings/${outing.id}`,
        {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            member_id: activeMember.id,
            status: "locked",
            winner_place_id: placeId,
          }),
        }
      );
      const data = (await res.json()) as { error?: string };
      if (!res.ok) {
        setActionError(data.error ?? "Could not lock winner.");
        return;
      }
      await onRefresh();
    } catch {
      setActionError("Network error. Please try again.");
    } finally {
      setLockingId(null);
    }
  }

  async function handleMarkDone() {
    if (!outing || markingDone) return;
    setActionError(null);
    setMarkingDone(true);
    try {
      const res = await fetch(
        `/api/workspaces/${shareCode}/outings/${outing.id}`,
        {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            member_id: activeMember.id,
            status: "done",
          }),
        }
      );
      if (!res.ok) {
        setActionError("Could not mark outing done.");
        return;
      }
      await onRefresh();
    } catch {
      setActionError("Network error. Please try again.");
    } finally {
      setMarkingDone(false);
    }
  }

  if (mode === "create" || !outing) {
    return (
      <BottomSheet title="New outing" onClose={onClose}>
        <form onSubmit={handleCreate} className="space-y-4">
          <div>
            <label
              htmlFor="outing-title"
              className="mb-1 block text-[14px] font-medium text-ink"
            >
              Outing title *
            </label>
            <input
              id="outing-title"
              type="text"
              maxLength={100}
              placeholder="e.g. Friday Dinner"
              value={title}
              onChange={(e) => setTitle(e.target.value)}
              className="h-12 w-full rounded-[8px] border border-hairline px-3 text-[16px] text-ink focus:border-2 focus:border-ink focus:outline-none"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <label
                htmlFor="outing-date"
                className="mb-1 block text-[14px] font-medium text-ink"
              >
                Date (optional)
              </label>
              <input
                id="outing-date"
                type="date"
                value={plannedDate}
                onChange={(e) => setPlannedDate(e.target.value)}
                className="h-12 w-full rounded-[8px] border border-hairline px-3 text-[16px] text-ink focus:border-2 focus:border-ink focus:outline-none"
              />
            </div>
            <div>
              <label
                htmlFor="outing-max-votes"
                className="mb-1 block text-[14px] font-medium text-ink"
              >
                Votes / person
              </label>
              <input
                id="outing-max-votes"
                type="number"
                min={1}
                max={20}
                value={maxVotes}
                onChange={(e) =>
                  setMaxVotes(
                    Math.min(20, Math.max(1, Number(e.target.value) || 3))
                  )
                }
                className="h-12 w-full rounded-[8px] border border-hairline px-3 text-[16px] text-ink focus:border-2 focus:border-ink focus:outline-none"
              />
            </div>
          </div>

          <div>
            <label
              htmlFor="outing-anchor"
              className="mb-1 block text-[14px] font-medium text-ink"
            >
              Meetup anchor label (optional)
            </label>
            <input
              id="outing-anchor"
              type="text"
              placeholder="e.g. SM North, Office"
              value={anchorLabel}
              onChange={(e) => setAnchorLabel(e.target.value)}
              className="h-12 w-full rounded-[8px] border border-hairline px-3 text-[16px] text-ink focus:border-2 focus:border-ink focus:outline-none"
            />
          </div>

          <div className="space-y-1.5">
            <span className="block text-[14px] font-medium text-ink">
              Anchor pin (optional)
            </span>
            <MapPicker pin={anchorPin} onChange={setAnchorPin} />
          </div>

          {formError ? (
            <p className="text-[14px] text-error" role="alert">
              {formError}
            </p>
          ) : null}

          <button
            type="submit"
            disabled={creating}
            className="gw-primary w-full"
          >
            {creating ? "Creating..." : "Create Outing"}
          </button>
        </form>
      </BottomSheet>
    );
  }

  const outingRsvps = rsvps.filter((r) => r.outing_id === outing.id);
  const goingRsvps = outingRsvps.filter((r) => r.status === "going");
  const outingVotes = votes.filter((v) => v.outing_id === outing.id);
  const myUpvotes = outingVotes.filter(
    (v) => v.member_id === activeMember.id && v.vote_type === "up"
  ).length;
  const votesLeft = Math.max(0, outing.max_votes_per_member - myUpvotes);

  const tally = places
    .filter((p) => p.board_mode === outing.board_mode)
    .map((place) => {
      const placeVotes = outingVotes.filter((v) => v.place_id === place.id);
      const upvoters = placeVotes
        .filter((v) => v.vote_type === "up")
        .map((v) => memberById.get(v.member_id)?.display_name ?? "?");
      const vetoes = placeVotes.filter((v) => v.vote_type === "veto").length;
      return { place, upCount: upvoters.length, upvoters, vetoes };
    })
    .filter((row) => row.upCount > 0 || row.vetoes > 0)
    .sort((a, b) => b.upCount - a.upCount || a.vetoes - b.vetoes);

  const topCount = tally[0]?.upCount ?? 0;
  const topTied =
    topCount > 0
      ? tally.filter((row) => row.upCount === topCount).map((row) => row.place)
      : places.filter((p) => p.board_mode === outing.board_mode);

  const winnerPlace = outing.winner_place_id
    ? places.find((p) => p.id === outing.winner_place_id) ?? null
    : null;

  return (
    <BottomSheet title={outing.title} onClose={onClose}>
      <div className="space-y-5">
        <div className="gw-receipt flex flex-wrap items-center justify-between gap-2 pb-3 text-[13px] text-muted">
          <p>
            {outing.anchor_label ? `Anchor: ${outing.anchor_label}` : "No anchor"}
            {outing.planned_date ? ` · ${outing.planned_date}` : ""}
          </p>
          <span className="rounded-full bg-sand px-2.5 py-0.5 text-[11px] font-semibold uppercase text-ink">
            {outing.status}
          </span>
        </div>

        {winnerPlace ? (
          <section className="space-y-3 rounded-card border border-hairline bg-sand p-4">
            <p className="text-[12px] font-semibold uppercase tracking-wide text-muted">
              Winner
            </p>
            <div className="flex items-start justify-between gap-2">
              <h3 className="font-editorial text-xl font-semibold">
                {winnerPlace.name}
              </h3>
              <span className="text-[14px] font-medium text-ink">
                {BUDGET_LABELS[winnerPlace.budget_tier]}
              </span>
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <button
                type="button"
                disabled={pendingVisitIds.has(winnerPlace.id)}
                onClick={() => onMarkWinnerVisited(winnerPlace)}
                className="gw-secondary"
              >
                {visitedIds.has(winnerPlace.id)
                  ? "Visited ✓"
                  : "Mark Winner Visited"}
              </button>
              {outing.status === "locked" ? (
                <button
                  type="button"
                  disabled={markingDone}
                  onClick={handleMarkDone}
                  className="gw-primary"
                >
                  {markingDone ? "Saving..." : "Mark Outing Done"}
                </button>
              ) : null}
            </div>
            {visitedIds.has(winnerPlace.id) ? (
              <StarPicker
                rating={myRatings.get(winnerPlace.id) ?? null}
                disabled={pendingVisitIds.has(winnerPlace.id)}
                onChange={(stars) => onMarkWinnerVisited(winnerPlace, stars)}
              />
            ) : null}
          </section>
        ) : null}

        <section className="space-y-3">
          <h3 className="text-[14px] font-semibold text-ink">Your RSVP</h3>
          <div className="grid grid-cols-3 gap-2">
            {(["going", "maybe", "out"] as RsvpStatus[]).map((status) => {
              const active = myRsvp?.status === status;
              return (
                <button
                  key={status}
                  type="button"
                  disabled={savingRsvp}
                  onClick={() => saveRsvp(status)}
                  className={`gw-state min-h-[44px] rounded-[8px] border text-[14px] font-medium capitalize ${
                    active
                      ? "border-highlight bg-mist text-primary-active"
                      : "border-hairline bg-white text-ink"
                  }`}
                >
                  {status}
                </button>
              );
            })}
          </div>
          <div className="grid grid-cols-1 gap-2 sm:grid-cols-2">
            <select
              aria-label="Your max budget"
              value={rsvpBudget ?? ""}
              disabled={savingRsvp}
              onChange={(e) => {
                const budget = e.target.value ? Number(e.target.value) as BudgetTier : null;
                setRsvpBudget(budget);
                if (myRsvp) void saveRsvp(myRsvp.status, budget);
              }}
              className="min-h-[44px] w-full rounded-btn border border-hairline px-3 text-[16px] text-ink"
            >
              <option value="">Any max budget</option>
              {([1, 2, 3, 4] as BudgetTier[]).map((tier) => (
                <option key={tier} value={tier}>
                  Max {BUDGET_LABELS[tier]}
                </option>
              ))}
            </select>
            <input
              type="text"
              placeholder="Dietary note (optional)"
              aria-label="Dietary note"
              maxLength={200}
              disabled={savingRsvp}
              value={dietaryNote}
              onChange={(e) => { setFeedback(""); setDietaryNote(e.target.value); }}
              className="min-h-[44px] w-full rounded-btn border border-hairline px-3 text-[16px] text-ink"
            />
          </div>
          <div className="flex items-center justify-between gap-2 text-sm">
            <span role="status" className="text-muted">
              {savingRsvp ? "Saving…" : myRsvp ? feedback : "Choose an RSVP to save your preferences."}
            </span>
            {myRsvp && <button type="button" className="gw-secondary" disabled={savingRsvp}
              onClick={() => saveRsvp(myRsvp.status)}>Save note</button>}
          </div>
        </section>

        <section className="space-y-1.5 border-t border-hairline pt-4">
          <div className="flex items-center justify-between text-[13px]">
            <span className="inline-flex items-center gap-1.5 font-semibold text-ink">
              <Users className="h-4 w-4" />
              Coming ({goingRsvps.length})
            </span>
            <span className="text-muted">
              Votes left: {votesLeft}/{outing.max_votes_per_member}
            </span>
          </div>
          {goingRsvps.length === 0 ? (
            <p className="text-[13px] text-muted">No one marked Going yet.</p>
          ) : (
            <p className="text-[13px] text-muted">
              {goingRsvps
                .map((r) => {
                  const name = memberById.get(r.member_id)?.display_name ?? "?";
                  return r.dietary_note ? `${name} (${r.dietary_note})` : name;
                })
                .join(", ")}
            </p>
          )}
        </section>

        <section className="space-y-2 border-t border-hairline pt-4">
          <h3 className="text-[14px] font-semibold text-ink">
            Live Tally
          </h3>
          {tally.length === 0 ? (
            <p className="text-[13px] text-muted">
              No votes yet. Tap the heart on any place card to vote!
            </p>
          ) : (
            <ul className="space-y-2">
              {tally.map(({ place, upCount, upvoters, vetoes }) => (
                <li
                  key={place.id}
                  className="flex items-center justify-between gap-2 rounded-[10px] border border-hairline px-3 py-2"
                >
                  <div className="min-w-0">
                    <p className="truncate text-[14px] font-semibold text-ink">
                      {place.name}
                    </p>
                    <p className="truncate text-[12px] text-muted">
                      {upCount} up
                      {upvoters.length > 0 ? ` (${upvoters.join(", ")})` : ""}
                      {vetoes > 0 ? ` · ${vetoes} veto` : ""}
                    </p>
                  </div>
                  {outing.status === "open" ? (
                    <button
                      type="button"
                      disabled={lockingId === place.id}
                      onClick={() => handleLockWinner(place.id)}
                      className="inline-flex min-h-[44px] shrink-0 items-center gap-1 rounded-[8px] border border-ink bg-white px-3 text-[13px] font-medium text-ink"
                    >
                      <Lock className="h-3.5 w-3.5" />
                      Lock
                    </button>
                  ) : null}
                </li>
              ))}
            </ul>
          )}
        </section>

        {actionError ? (
          <p className="text-[14px] text-error" role="alert">
            {actionError}
          </p>
        ) : null}

        {outing.status === "open" ? (
          <button
            type="button"
            disabled={topTied.length === 0}
            onClick={() => onTieBreak(topTied)}
            className="gw-primary inline-flex w-full items-center justify-center gap-2"
          >
            <Shuffle className="h-4 w-4" />
            Tie-Breaker Spin ({topTied.length})
          </button>
        ) : (
          <button
            type="button"
            onClick={onSwitchToCreate}
            className="gw-secondary w-full"
          >
            + Start Another Outing
          </button>
        )}
      </div>
    </BottomSheet>
  );
}
