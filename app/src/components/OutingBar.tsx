"use client";

import { Plus, Users } from "lucide-react";
import type { Outing } from "@/lib/types";

interface OutingBarProps {
  outing: Outing | null;
  goingCount: number;
  votesLeft: number;
  previewOpen: boolean;
  onOpenPoll: () => void;
  onNewOuting: () => void;
}

export default function OutingBar({
  outing,
  goingCount,
  votesLeft,
  previewOpen,
  onOpenPoll,
  onNewOuting,
}: OutingBarProps) {
  return (
    <aside aria-label="Group outing" className={`shadow-gw fixed inset-x-4 bottom-[calc(var(--gw-nav-height)+0.625rem)] z-20 mx-auto max-w-md rounded-full border border-hairline bg-white p-1 min-[1128px]:sticky min-[1128px]:inset-x-auto min-[1128px]:top-24 min-[1128px]:bottom-auto min-[1128px]:block min-[1128px]:w-full min-[1128px]:rounded-[16px] min-[1128px]:p-5 ${previewOpen ? "hidden" : ""} ${outing ? "" : "w-fit"}`}>
      {outing ? (
        <div className="flex items-center justify-between gap-3 min-[1128px]:flex-col min-[1128px]:items-stretch min-[1128px]:gap-4">
          <div className="min-w-0 pl-4 min-[1128px]:pl-0">
            <div className="flex items-center gap-2">
              <p className="truncate text-sm font-bold min-[1128px]:font-editorial min-[1128px]:text-xl">
                {outing.title}
              </p>
              <span className="hidden shrink-0 rounded-full bg-sand px-2 py-0.5 text-[11px] font-semibold uppercase min-[1128px]:inline">
                {outing.status}
              </span>
            </div>
            <p className="flex items-center gap-1.5 text-xs text-muted">
              <Users className="h-3.5 w-3.5 shrink-0" />
              <span>{goingCount} going</span>
              {outing.status === "open" ? (
                <>
                  <span>·</span>
                  <span>
                    {votesLeft}/{outing.max_votes_per_member} votes left
                  </span>
                </>
              ) : null}
            </p>
          </div>

          <button
            type="button"
            onClick={onOpenPoll}
            className="gw-state min-h-11 shrink-0 rounded-full bg-primary active:bg-primary-active px-5 text-sm font-semibold text-white min-[1128px]:w-full"
          >
            {outing.status === "open" ? "Poll" : "View Winner"}
          </button>
        </div>
      ) : (
        <div className="flex items-center justify-between gap-3 min-[1128px]:flex-col min-[1128px]:items-stretch min-[1128px]:gap-3">
          <div className="hidden min-w-0 min-[1128px]:block">
            <p className="font-editorial text-xl font-semibold">
              No active outing
            </p>
            <p className="mt-1 text-sm text-muted">
              Start a group poll to RSVP & vote live.
            </p>
          </div>
          <button
            type="button"
            onClick={onNewOuting}
            className="gw-state inline-flex min-h-11 shrink-0 items-center justify-center gap-1.5 rounded-full px-4 text-sm font-semibold min-[1128px]:w-full min-[1128px]:bg-primary min-[1128px]:text-white min-[1128px]:active:bg-primary-active"
          >
            <Plus className="h-4 w-4" />
            <span>Start group poll</span>
          </button>
        </div>
      )}
    </aside>
  );
}
