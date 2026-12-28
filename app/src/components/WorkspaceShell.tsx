"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  readStoredSession,
  upsertRecentBoard,
  writeStoredSession,
} from "@/lib/constants";
import { getSupabaseBrowser } from "@/lib/supabase/browser";
import { haversineKm } from "@/lib/haversine";
import type {
  BoardMode,
  Member,
  Outing,
  Pin,
  Place,
  PlaceVisit,
  VisitDetails,
  Rsvp,
  Vote,
  VoteType,
  WorkspacePayload,
} from "@/lib/types";
import BoardHeader from "./BoardHeader";
import BottomNav, { type WorkspaceTab } from "./BottomNav";
import DiaryView from "./DiaryView";
import WorkspaceMapView from "./WorkspaceMapView";
import FilterSearchPill from "./FilterSearchPill";
import MemberPickerSheet from "./MemberPickerSheet";
import OutingBar from "./OutingBar";
import OutingPollDrawer from "./OutingPollDrawer";
import PlaceCardGrid from "./PlaceCardGrid";
import PlaceFormModal from "./PlaceFormModal";
import SpotDetailSheet from "./SpotDetailSheet";
import SpinnerModal from "./SpinnerModal";
import TagCategoryStrip, { type TagState, type VisitFilter } from "./TagCategoryStrip";

interface WorkspaceShellProps {
  initialData: WorkspacePayload;
}

export default function WorkspaceShell({ initialData }: WorkspaceShellProps) {
  const { workspace } = initialData;
  const [members, setMembers] = useState<Member[]>(initialData.members);
  const [places, setPlaces] = useState<Place[]>(initialData.places);
  const [visits, setVisits] = useState<PlaceVisit[]>(initialData.place_visits);
  const [outings, setOutings] = useState<Outing[]>(initialData.outings);
  const [rsvps, setRsvps] = useState<Rsvp[]>(initialData.rsvps);
  const [votes, setVotes] = useState<Vote[]>(initialData.votes);
  const [pendingVisits, setPendingVisits] = useState(new Set<string>());
  const [pendingVotes, setPendingVotes] = useState(new Set<string>());
  const [actionError, setActionError] = useState("");
  const [budget, setBudget] = useState(0);
  const [radius, setRadius] = useState(0);
  const [anchorOverride, setAnchorOverride] = useState<Pin | null | undefined>(undefined);
  const [visitFilter, setVisitFilter] = useState<VisitFilter>("all");
  const [whoMode, setWhoMode] = useState<"solo" | "group">("solo");
  const [tagStates, setTagStates] = useState<Partial<Record<string, TagState>>>({});
  const [spinPool, setSpinPool] = useState<Place[] | null>(null);
  const [tieOutingId, setTieOutingId] = useState<string | null>(null);
  const [activeTab, setActiveTab] = useState<WorkspaceTab>("board");
  const [detailId, setDetailId] = useState<string | null>(null);
  const detailPlace = places.find((place) => place.id === detailId);
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [draftPin, setDraftPin] = useState<Pin | null>(null);
  const [boardMode, setBoardMode] = useState<BoardMode>("eat");
  const [activeMember, setActiveMember] = useState<Member | null>(null);
  const [memberPickerOpen, setMemberPickerOpen] = useState(false);
  const [placeModalOpen, setPlaceModalOpen] = useState(false);
  const [editingPlace, setEditingPlace] = useState<Place | null>(null);
  const [modalInitialPin, setModalInitialPin] = useState<Pin | null>(null);
  const [outingDrawerMode, setOutingDrawerMode] = useState<"create" | "poll" | null>(null);
  const refetchTimer = useRef<number | null>(null);

  const refreshWorkspace = useCallback(async () => {
    try {
      const res = await fetch(`/api/workspaces/${workspace.share_code}`, {
        cache: "no-store",
      });
      if (!res.ok) return;
      const data = (await res.json()) as WorkspacePayload;
      setMembers(data.members);
      setPlaces(data.places);
      setVisits(data.place_visits);
      setOutings(data.outings);
      setRsvps(data.rsvps);
      setVotes(data.votes);
    } catch {
      // Non-fatal; next broadcast or action will sync.
    }
  }, [workspace.share_code]);

  useEffect(() => {
    const stored = readStoredSession(workspace.share_code);
    if (stored && stored.workspaceId === workspace.id) {
      const matched = members.find((m) => m.id === stored.memberId) ?? null;
      if (matched) {
        setActiveMember(matched);
        upsertRecentBoard({
          shareCode: workspace.share_code,
          name: workspace.name,
          memberName: matched.display_name,
        });
        return;
      }
    }
    setMemberPickerOpen(true);
    // Run only on mount for this workspace.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [workspace.id, workspace.share_code]);

  useEffect(() => {
    const supabase = getSupabaseBrowser();
    if (!supabase) return;

    const channel = supabase
      .channel(`workspace:${workspace.share_code}`)
      .on("broadcast", { event: "workspace-updated" }, () => {
        if (refetchTimer.current) window.clearTimeout(refetchTimer.current);
        refetchTimer.current = window.setTimeout(() => {
          void refreshWorkspace();
        }, 250);
      })
      .subscribe();

    return () => {
      if (refetchTimer.current) window.clearTimeout(refetchTimer.current);
      void supabase.removeChannel(channel);
    };
  }, [workspace.share_code, refreshWorkspace]);

  const activeOuting =
    outings.find((o) => o.board_mode === boardMode && o.status === "open") ??
    outings.find((o) => o.board_mode === boardMode && o.status === "locked") ??
    null;

  const outingRsvps = activeOuting
    ? rsvps.filter((r) => r.outing_id === activeOuting.id)
    : [];
  const goingIds = outingRsvps
    .filter((r) => r.status === "going")
    .map((r) => r.member_id);
  const goingSet = new Set(goingIds);
  const groupBudgetCaps = outingRsvps
    .filter((r) => r.status === "going" && r.max_budget_tier !== null)
    .map((r) => r.max_budget_tier as number);
  const groupBudgetCap =
    groupBudgetCaps.length > 0 ? Math.min(...groupBudgetCaps) : 0;

  const outingVotes = activeOuting
    ? votes.filter((v) => v.outing_id === activeOuting.id)
    : [];
  const myUpvotes = activeMember
    ? outingVotes.filter(
        (v) => v.member_id === activeMember.id && v.vote_type === "up"
      ).length
    : 0;
  const votesLeft = activeOuting
    ? Math.max(0, activeOuting.max_votes_per_member - myUpvotes)
    : 0;

  const effectiveWho = whoMode === "group" && goingIds.length > 0 ? "group" : "solo";
  const effectiveBudget = budget || (effectiveWho === "group" ? groupBudgetCap : 0);
  const meetup = useMemo<Pin | null>(() =>
    activeOuting &&
    activeOuting.anchor_lat !== null &&
    activeOuting.anchor_lng !== null
      ? {
          lat: activeOuting.anchor_lat,
          lng: activeOuting.anchor_lng,
          address: activeOuting.anchor_label ?? undefined,
        }
      : null, [activeOuting]);
  const effectiveAnchor = anchorOverride === undefined ? meetup : anchorOverride;

  const memberById = new Map(members.map((m) => [m.id, m]));
  const boardPlaces = useMemo(() => places.filter((place) => place.board_mode === boardMode), [places, boardMode]);
  const tags = [...new Set(boardPlaces.flatMap((place) => place.tags))].sort();
  const selectedTags = Object.entries(tagStates);
  const ratings = useMemo(() => new Map(
    visits
      .filter((visit) => visit.member_id === activeMember?.id)
      .map((visit) => [visit.place_id, visit.rating])
  ), [activeMember?.id, visits]);
  const visited = new Set(ratings.keys());

  const distances = new Map<string, number>();
  if (effectiveAnchor) {
    for (const place of boardPlaces) {
      if (place.lat !== null && place.lng !== null) {
        distances.set(
          place.id,
          haversineKm(
            effectiveAnchor.lat,
            effectiveAnchor.lng,
            place.lat,
            place.lng
          )
        );
      }
    }
  }

  function countGoingVisited(placeId: string): number {
    return visits.filter(
      (v) => v.place_id === placeId && goingSet.has(v.member_id)
    ).length;
  }

  const visiblePlaces = boardPlaces.filter((place) => {
    const budgetOk = !effectiveBudget || place.budget_tier <= effectiveBudget;
    const visitOk =
      visitFilter === "all" ||
      (effectiveWho === "group"
        ? visitFilter === "new"
          ? countGoingVisited(place.id) === 0
          : countGoingVisited(place.id) > 0
        : visited.has(place.id) === (visitFilter === "visited"));
    const distOk = !radius || (distances.get(place.id) ?? Infinity) < radius;
    const tagsOk = selectedTags.every(([tag, state]) =>
      state === "include" ? place.tags.includes(tag) : !place.tags.includes(tag)
    );
    return budgetOk && visitOk && distOk && tagsOk;
  });

  function clearFilters() {
    setBudget(0);
    setRadius(0);
    setAnchorOverride(undefined);
    setVisitFilter("all");
    setWhoMode("solo");
    setTagStates({});
  }

  function cycleTag(tag: string) {
    setTagStates((current) => {
      const next = { ...current };
      const state = Object.hasOwn(current, tag) ? current[tag] : undefined;
      if (state === "exclude") delete next[tag];
      else return { ...next, [tag]: state === "include" ? "exclude" : "include" };
      return next;
    });
  }

  function toggleVisit(place: Place, rating?: number) {
    return saveVisit(place, rating !== undefined || !visited.has(place.id), rating);
  }

  async function saveVisit(place: Place, markVisited: boolean, rating?: number | null, details?: VisitDetails) {
    if (!activeMember || pendingVisits.has(place.id)) return false;
    const memberId = activeMember.id;
    setActionError("");
    setPendingVisits((current) => new Set(current).add(place.id));
    try {
      const response = await fetch(
        `/api/workspaces/${workspace.share_code}/places/${place.id}/visit`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            member_id: memberId,
            visited: markVisited,
            ...(markVisited ? details : undefined),
            rating,
          }),
        }
      );
      if (!response.ok) throw new Error("Visit update failed");
      const { visit }: { visit: PlaceVisit | null } = await response.json();
      setVisits((current) => {
        const remaining = current.filter(
          (row) => row.place_id !== place.id || row.member_id !== memberId
        );
        return visit ? [...remaining, visit] : remaining;
      });
      return true;
    } catch {
      setActionError(`Could not save your visit for ${place.name}. Try again.`);
      return false;
    } finally {
      setPendingVisits((current) => {
        const next = new Set(current);
        next.delete(place.id);
        return next;
      });
    }
  }

  function getVoteSummary(place: Place) {
    if (activeOuting?.status !== "open") return null;
    const rows = outingVotes.filter((vote) => vote.place_id === place.id);
    return {
      upCount: rows.filter((vote) => vote.vote_type === "up").length,
      vetoCount: rows.filter((vote) => vote.vote_type === "veto").length,
      myVote: rows.find((vote) => vote.member_id === activeMember?.id)?.vote_type ?? null,
      pending: pendingVotes.has(place.id),
    };
  }

  async function handleVote(place: Place, voteType: VoteType | null) {
    if (!activeMember) {
      setMemberPickerOpen(true);
      return;
    }
    if (!activeOuting || activeOuting.status !== "open") return;
    if (pendingVotes.has(place.id)) return;

    setActionError("");
    setPendingVotes((current) => new Set(current).add(place.id));
    try {
      const res = await fetch(
        `/api/workspaces/${workspace.share_code}/outings/${activeOuting.id}/votes`,
        {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            member_id: activeMember.id,
            place_id: place.id,
            vote_type: voteType,
          }),
        }
      );
      const data = (await res.json()) as { vote?: Vote | null; error?: string };
      if (!res.ok) {
        setActionError(data.error ?? "Could not save vote.");
        return;
      }
      setVotes((current) => {
        const remaining = current.filter(
          (v) =>
            !(
              v.outing_id === activeOuting.id &&
              v.place_id === place.id &&
              v.member_id === activeMember.id
            )
        );
        return data.vote ? [...remaining, data.vote] : remaining;
      });
    } catch {
      setActionError("Network error while voting. Try again.");
    } finally {
      setPendingVotes((current) => {
        const next = new Set(current);
        next.delete(place.id);
        return next;
      });
    }
  }

  async function handleLockWinner(place: Place): Promise<boolean> {
    if (!activeMember || activeOuting?.status !== "open" || activeOuting.id !== tieOutingId) return false;
    setActionError("");
    try {
      const res = await fetch(
        `/api/workspaces/${workspace.share_code}/outings/${activeOuting.id}`,
        {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            member_id: activeMember.id,
            status: "locked",
            winner_place_id: place.id,
          }),
        }
      );
      const data: { outing?: Outing; error?: string } = await res.json();
      const locked = data.outing;
      if (!res.ok || locked?.status !== "locked" || locked.winner_place_id !== place.id) {
        setActionError(data.error ?? "Could not lock winner.");
        return false;
      }
      setOutings((current) => current.map((outing) => outing.id === locked.id ? locked : outing));
      return true;
    } catch {
      setActionError("Could not lock winner.");
      return false;
    }
  }

  function handleSelectMember(member: Member) {
    setActiveMember(member);
    writeStoredSession(workspace.share_code, {
      workspaceId: workspace.id,
      memberId: member.id,
    });
    upsertRecentBoard({
      shareCode: workspace.share_code,
      name: workspace.name,
      memberName: member.display_name,
    });
    setMemberPickerOpen(false);
  }

  function handleMemberCreated(member: Member) {
    setMembers((prev) =>
      prev.some((m) => m.id === member.id)
        ? prev.map((m) => (m.id === member.id ? member : m))
        : [...prev, member]
    );
    handleSelectMember(member);
  }

  function handleOpenAddPlace(pin: Pin | null = null) {
    if (!activeMember) {
      setMemberPickerOpen(true);
      return;
    }
    setEditingPlace(null);
    setModalInitialPin(pin);
    setPlaceModalOpen(true);
  }

  function handleOpenEditPlace(place: Place, pin: Pin | null = null) {
    if (!activeMember) {
      setMemberPickerOpen(true);
      return;
    }
    setEditingPlace(place);
    setModalInitialPin(pin);
    setPlaceModalOpen(true);
  }

  function handlePlaceSaved(
    saved: Place,
    isEdit: boolean,
    visit?: PlaceVisit | null,
    warning?: string
  ) {
    if (visit) {
      setVisits((current) => {
        const remaining = current.filter(
          (row) => row.place_id !== visit.place_id || row.member_id !== visit.member_id
        );
        return [...remaining, visit];
      });
    }
    if (warning) {
      setActionError(warning);
      clearFilters();
    }
    setPlaces((prev) =>
      isEdit || prev.some((p) => p.id === saved.id)
        ? prev.map((p) => (p.id === saved.id ? saved : p))
        : [saved, ...prev]
    );
    if (saved.board_mode !== boardMode) setTagStates({});
    setBoardMode(saved.board_mode);
    setPlaceModalOpen(false);
    setEditingPlace(null);
    setModalInitialPin(null);
    setDraftPin(null);
  }

  return (
    <div className="min-h-screen bg-canvas pb-[calc(var(--gw-nav-height)+5rem)] min-[1128px]:pb-12">
      <BoardHeader
        workspaceName={workspace.name}
        boardMode={boardMode}
        onModeChange={(mode) => {
          if (mode !== boardMode) {
            setTagStates({});
            setSelectedId(null);
            setDraftPin(null);
            window.scrollTo(0, 0);
          }
          setBoardMode(mode);
        }}
        activeMember={activeMember}
        onOpenMemberPicker={() => setMemberPickerOpen(true)}
      />

      <main className="mx-auto max-w-[1280px] px-4 pt-4 sm:px-6 lg:px-8">
        <div className="flex items-center justify-between gap-4 min-[1128px]:mb-6">
          <div className={`min-w-0 ${activeTab === "board" ? "mb-5 min-[1128px]:mb-0" : "hidden min-[1128px]:block"}`}>
            <h1 className="truncate text-3xl font-semibold tracking-tight min-[1128px]:text-4xl">
              {workspace.name}
            </h1>
            <p className="mt-1 text-sm text-muted">
              {activeTab === "board" ? visiblePlaces.length : boardPlaces.length} saved · {boardMode === "eat" ? "Eat" : "Trip"}
            </p>
          </div>
          <BottomNav activeTab={activeTab} onAdd={() => handleOpenAddPlace()} onChange={(tab) => {
            setSelectedId(null);
            setDraftPin(null);
            setActiveTab(tab);
            window.scrollTo(0, 0);
          }} />
        </div>

        {actionError && !spinPool && <p role="alert" className="mb-3 text-sm text-error">{actionError}</p>}
        <div className="grid grid-cols-1 gap-6 min-[1128px]:grid-cols-[minmax(0,1fr)_300px] min-[1128px]:items-start">
          {activeTab === "board" && <div className="gw-view min-w-0">
            <FilterSearchPill
              budget={budget}
              setBudget={setBudget}
              radius={radius}
              setRadius={setRadius}
              anchor={effectiveAnchor}
              setAnchor={setAnchorOverride}
              canPick={visiblePlaces.length > 0}
              onPick={() => {
                setTieOutingId(null);
                setSpinPool(visiblePlaces);
              }}
              whoMode={effectiveWho}
              setWhoMode={setWhoMode}
              goingCount={goingIds.length}
              groupBudgetCap={groupBudgetCap}
            />
            <TagCategoryStrip
              tags={[...new Set([...tags, ...Object.keys(tagStates)])]}
              states={tagStates}
              visitFilter={visitFilter}
              groupMode={effectiveWho === "group"}
              onVisitFilter={(filter) =>
                activeMember || filter === "all"
                  ? setVisitFilter(filter)
                  : setMemberPickerOpen(true)
              }
              onTag={cycleTag}
            />
            {boardPlaces.length > 0 && !visiblePlaces.length && (
              <div className="space-y-3 rounded-[14px] bg-sand p-8 text-center">
                <p>No spots match these filters.</p>
                <button
                  type="button"
                  className="gw-secondary"
                  onClick={clearFilters}
                >
                  Clear filters
                </button>
              </div>
            )}
            <div hidden={boardPlaces.length > 0 && !visiblePlaces.length}>
              <PlaceCardGrid
                boardMode={boardMode}
                places={visiblePlaces}
                onAddPlace={() => handleOpenAddPlace()}
                onOpen={(place) => setDetailId(place.id)}
                ratings={activeMember ? ratings : null}
                distances={distances}
                getBadgeText={
                  effectiveWho === "group"
                    ? (place) => {
                        const count = countGoingVisited(place.id);
                        return count === 0
                          ? "New to all"
                          : `Visited by ${count} of ${goingIds.length} going`;
                      }
                    : undefined
                }
                getVoteSummary={getVoteSummary}
                onVote={handleVote}
              />
            </div>
          </div>}

          {activeTab === "map" && <div className="gw-view min-w-0">
            <WorkspaceMapView places={boardPlaces} ratings={ratings} distances={distances} meetup={meetup}
              selectedId={selectedId} draftPin={draftPin} onSelect={setSelectedId} onDraftPin={setDraftPin}
              onAddAtPin={(pin) => handleOpenAddPlace(pin)}
              onPinExisting={(place, pin) => handleOpenEditPlace(place, pin)}
              onEdit={handleOpenEditPlace}
              onOpen={(place) => setDetailId(place.id)} pendingVotes={pendingVotes}
              onVote={activeOuting?.status === "open" ? handleVote : undefined}
              currentVotes={new Map(outingVotes.filter((vote) => vote.member_id === activeMember?.id)
                .map((vote) => [vote.place_id, vote.vote_type]))} />
          </div>}

          {activeTab === "diary" && <div className="gw-view min-w-0">
            <DiaryView mode={boardMode} places={boardPlaces} visits={visits} memberId={activeMember?.id}
              members={memberById} onLog={() => handleOpenAddPlace()}
              onOpen={(place) => setDetailId(place.id)} />
          </div>}

          <OutingBar
            previewOpen={activeTab === "map" && (selectedId !== null || draftPin !== null)}
            outing={activeOuting}
            goingCount={goingIds.length}
            votesLeft={votesLeft}
            onOpenPoll={() => {
              if (!activeMember) {
                setMemberPickerOpen(true);
                return;
              }
              setOutingDrawerMode("poll");
            }}
            onNewOuting={() => {
              if (!activeMember) {
                setMemberPickerOpen(true);
                return;
              }
              setOutingDrawerMode("create");
            }}
          />
        </div>
      </main>

      {outingDrawerMode && activeMember && (
        <OutingPollDrawer
          mode={outingDrawerMode}
          shareCode={workspace.share_code}
          boardMode={boardMode}
          activeMember={activeMember}
          outing={activeOuting}
          members={members}
          places={places}
          rsvps={rsvps}
          votes={votes}
          visitedIds={visited}
          myRatings={ratings}
          pendingVisitIds={pendingVisits}
          onClose={() => setOutingDrawerMode(null)}
          onRefresh={refreshWorkspace}
          onSwitchToCreate={() => setOutingDrawerMode("create")}
          onMarkWinnerVisited={toggleVisit}
          onTieBreak={(tied) => {
            setOutingDrawerMode(null);
            setTieOutingId(activeOuting?.id ?? null);
            setSpinPool(tied);
          }}
        />
      )}

      {spinPool && (
        <SpinnerModal
          pool={spinPool}
          title={
            tieOutingId
              ? `Tie-breaker (${spinPool.length} spots)`
              : "Pick for Me"
          }
          storageKey={`gowhere:pick:${workspace.id}:${activeMember?.id ?? "solo"}`}
          onClose={() => {
            setSpinPool(null);
            setTieOutingId(null);
          }}
          hasMember={Boolean(activeMember)}
          visited={visited}
          pending={pendingVisits}
          onVisit={toggleVisit}
          onAccept={tieOutingId ? handleLockWinner : undefined}
          pollClosed={!!tieOutingId && (activeOuting?.id !== tieOutingId || activeOuting.status !== "open")}
        />
      )}

      {detailPlace && <SpotDetailSheet key={`${detailPlace.id}:${activeMember?.id ?? "guest"}`} place={detailPlace}
        distance={distances.get(detailPlace.id)} shareCode={workspace.share_code} memberId={activeMember?.id ?? null}
        members={memberById} visits={visits.filter((visit) => visit.place_id === detailPlace.id)}
        pending={pendingVisits.has(detailPlace.id)} vote={getVoteSummary(detailPlace)} onVote={handleVote}
        onSave={(mark, rating, details) => saveVisit(detailPlace, mark, rating, details)}
        onJoin={() => { setDetailId(null); setMemberPickerOpen(true); }}
        onEdit={() => { setDetailId(null); handleOpenEditPlace(detailPlace); }} onClose={() => setDetailId(null)} />}

      <MemberPickerSheet
        open={memberPickerOpen}
        shareCode={workspace.share_code}
        members={members}
        canClose={Boolean(activeMember)}
        onClose={() => setMemberPickerOpen(false)}
        onSelectMember={handleSelectMember}
        onMemberCreated={handleMemberCreated}
      />

      <PlaceFormModal
        open={placeModalOpen}
        shareCode={workspace.share_code}
        activeMemberId={activeMember?.id ?? null}
        defaultMode={boardMode}
        defaultVisited={activeTab === "diary" || visitFilter === "visited"}
        editingPlace={editingPlace}
        initialPin={modalInitialPin}
        onClose={() => {
          setPlaceModalOpen(false);
          setEditingPlace(null);
          setModalInitialPin(null);
        }}
        onSaved={handlePlaceSaved}
        onDeleted={(id) => {
          setPlaces((rows) => rows.filter((place) => place.id !== id));
          setVisits((rows) => rows.filter((visit) => visit.place_id !== id));
          setVotes((rows) => rows.filter((vote) => vote.place_id !== id));
          setOutings((rows) => rows.map((outing) => outing.winner_place_id === id
            ? { ...outing, winner_place_id: null } : outing));
          setSelectedId(null);
          setDraftPin(null);
          setDetailId(null);
          setEditingPlace(null);
          setModalInitialPin(null);
          setPlaceModalOpen(false);
        }}
        onNeedMember={() => {
          setPlaceModalOpen(false);
          setModalInitialPin(null);
          setMemberPickerOpen(true);
        }}
      />
    </div>
  );
}
