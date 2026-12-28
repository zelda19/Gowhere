"use client";

import { useState } from "react";
import { X } from "lucide-react";
import { Sheet } from "./BottomSheet";
import type { Member } from "@/lib/types";

interface MemberPickerSheetProps {
  open: boolean;
  shareCode: string;
  members: Member[];
  canClose: boolean;
  onClose: () => void;
  onSelectMember: (member: Member) => void;
  onMemberCreated: (member: Member) => void;
}

export default function MemberPickerSheet({
  open,
  shareCode,
  members,
  canClose,
  onClose,
  onSelectMember,
  onMemberCreated,
}: MemberPickerSheetProps) {
  const [name, setName] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  if (!open) return null;

  async function handleJoin(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);

    const trimmed = name.trim();
    if (!trimmed) {
      setError("Please enter your name.");
      return;
    }

    setSubmitting(true);
    try {
      const response = await fetch(`/api/workspaces/${shareCode}/members`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ displayName: trimmed }),
      });

      const data = (await response.json()) as {
        member?: Member;
        error?: string;
      };

      if (!response.ok || !data.member) {
        setError(data.error ?? "Could not join board.");
        setSubmitting(false);
        return;
      }

      setName("");
      setSubmitting(false);
      onMemberCreated(data.member);
    } catch {
      setError("Network error. Please try again.");
      setSubmitting(false);
    }
  }

  return (
    <Sheet labelledBy="member-picker-title" onClose={canClose ? onClose : undefined}
      className={`px-6 pb-[max(1rem,env(safe-area-inset-bottom))] min-[744px]:max-w-[440px] min-[744px]:pt-6 ${canClose ? "" : "pt-6"}`}>
      {(dismiss) => <>
        <div className="flex items-start justify-between gap-4">
          <div>
            <h2
              id="member-picker-title"
              className="text-[20px] font-semibold text-ink"
            >
              Who are you?
            </h2>
            <p className="mt-1 text-[14px] text-muted">
              Tap your name or join this board.
            </p>
          </div>
          {canClose ? (
            <button
              type="button"
              onClick={dismiss}
              className="gw-state flex h-11 w-11 items-center justify-center rounded-[9999px] bg-sand text-ink"
              aria-label="Close"
            >
              <X className="h-4 w-4" />
            </button>
          ) : null}
        </div>

        {members.length > 0 ? (
          <div className="mt-5 flex flex-wrap gap-2">
            {members.map((member) => (
              <button
                key={member.id}
                type="button"
                onClick={() => onSelectMember(member)}
                className="gw-state inline-flex h-11 items-center gap-2 rounded-[9999px] bg-sand px-3.5 text-[14px] font-medium text-ink hover:bg-mist"
              >
                <span
                  className="flex h-6 w-6 items-center justify-center rounded-[9999px] text-[11px] font-semibold text-white"
                  style={{ backgroundColor: member.avatar_color ?? "var(--color-ink)" }}
                >
                  {member.display_name[0]?.toUpperCase() ?? "?"}
                </span>
                <span>{member.display_name}</span>
              </button>
            ))}
          </div>
        ) : null}

        <div className="my-5 flex items-center gap-3 text-[13px] text-muted">
          <span className="h-px flex-1 bg-hairline" />
          <span>or new here?</span>
          <span className="h-px flex-1 bg-hairline" />
        </div>

        <form onSubmit={handleJoin} className="space-y-3">
          <input
            type="text"
            maxLength={40}
            placeholder="Enter your name"
            value={name}
            onChange={(e) => setName(e.target.value)}
            className="h-14 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
          />

          {error ? (
            <p className="text-[14px] text-error" role="alert">
              {error}
            </p>
          ) : null}

          <button
            type="submit"
            disabled={submitting}
            className="gw-state flex h-12 w-full items-center justify-center rounded-[8px] bg-primary px-6 text-[16px] font-medium text-white active:bg-primary-active disabled:cursor-not-allowed disabled:bg-primary-disabled"
          >
            {submitting ? "Joining..." : "Join Board"}
          </button>
        </form>
      </>}
    </Sheet>
  );
}
