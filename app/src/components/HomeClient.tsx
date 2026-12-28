"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { ArrowRight, Compass, MapPin } from "lucide-react";
import {
  readRecentBoards,
  upsertRecentBoard,
  writeStoredSession,
} from "@/lib/constants";
import type { Member, RecentBoard, Workspace } from "@/lib/types";

export default function HomeClient() {
  const router = useRouter();
  const [boardName, setBoardName] = useState("");
  const [displayName, setDisplayName] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [recentBoards, setRecentBoards] = useState<RecentBoard[]>([]);

  useEffect(() => {
    setRecentBoards(readRecentBoards());
  }, []);

  async function handleCreate(event: React.FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setError(null);

    const trimmedBoard = boardName.trim();
    const trimmedName = displayName.trim();
    if (!trimmedBoard || !trimmedName) {
      setError("Please enter both a board name and your name.");
      return;
    }

    setSubmitting(true);
    try {
      const response = await fetch("/api/workspaces", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          name: trimmedBoard,
          displayName: trimmedName,
        }),
      });

      const data = (await response.json()) as {
        workspace?: Workspace;
        member?: Member;
        error?: string;
      };

      if (!response.ok || !data.workspace || !data.member) {
        setError(data.error ?? "Could not create board. Please try again.");
        setSubmitting(false);
        return;
      }

      writeStoredSession(data.workspace.share_code, {
        workspaceId: data.workspace.id,
        memberId: data.member.id,
      });

      upsertRecentBoard({
        shareCode: data.workspace.share_code,
        name: data.workspace.name,
        memberName: data.member.display_name,
      });

      router.push(`/w/${data.workspace.share_code}`);
    } catch {
      setError("Network error. Please try again.");
      setSubmitting(false);
    }
  }

  return (
    <div className="min-h-screen bg-canvas">
      <header className="border-b border-hairline">
        <div className="mx-auto flex h-16 max-w-[1280px] items-center justify-between px-4 sm:h-20 sm:px-6 lg:px-8">
          <Link
            href="/"
            className="flex min-h-11 items-center gap-2 font-editorial text-2xl font-bold tracking-tight text-primary"
          >
            <MapPin className="h-6 w-6 text-highlight" strokeWidth={2.25} />
            <span>GoWhere</span>
          </Link>
        </div>
      </header>

      <main className="mx-auto max-w-[1280px] px-4 py-8 sm:px-6 sm:py-12 lg:px-8 lg:py-16">
        <div className="grid grid-cols-1 gap-8 lg:grid-cols-2 lg:gap-16">
          <section>
            <h1 className="text-4xl font-semibold tracking-tight sm:text-5xl">
              Can&apos;t decide where to go?
            </h1>
            <p className="mt-3 max-w-md text-base leading-relaxed text-muted">
              Save spots you want to try, map where you&apos;ve eaten, spin solo, or vote live with friends. Zero login needed.
            </p>

            <form
              onSubmit={handleCreate}
              className="mt-6 rounded-[16px] border border-hairline bg-white p-6"
            >
              <h2 className="gw-receipt pb-4 text-2xl font-semibold">
                Create a board
              </h2>

              <div className="mt-4 space-y-4">
                <div>
                  <label
                    htmlFor="board-name"
                    className="mb-1.5 block text-[14px] font-medium text-ink"
                  >
                    Board name
                  </label>
                  <input
                    id="board-name"
                    type="text"
                    maxLength={80}
                    placeholder={'e.g. Barkada "Kahit Saan" List or Ame\'s Food Diary'}
                    value={boardName}
                    onChange={(e) => setBoardName(e.target.value)}
                    className="h-14 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
                  />
                </div>

                <div>
                  <label
                    htmlFor="display-name"
                    className="mb-1.5 block text-[14px] font-medium text-ink"
                  >
                    Your name
                  </label>
                  <input
                    id="display-name"
                    type="text"
                    maxLength={40}
                    placeholder="e.g. Ame"
                    value={displayName}
                    onChange={(e) => setDisplayName(e.target.value)}
                    className="h-14 w-full rounded-[8px] border border-hairline bg-white px-3 text-[16px] text-ink placeholder:text-muted focus:border-2 focus:border-ink focus:outline-none"
                  />
                </div>
              </div>

              {error ? (
                <p className="mt-3 text-[14px] text-error" role="alert">
                  {error}
                </p>
              ) : null}

              <button
                type="submit"
                disabled={submitting}
                className="gw-primary mt-5 w-full"
              >
                {submitting ? "Creating..." : "Create Board"}
              </button>
            </form>
          </section>

          <section className="lg:pt-14">
            <h2 className="text-2xl font-semibold">
              Recent boards (this device)
            </h2>

            {recentBoards.length === 0 ? (
              <div className="mt-4 flex flex-col items-start gap-2 rounded-card bg-sand p-6">
                <Compass className="h-5 w-5 text-muted" />
                <p className="text-[14px] text-muted">
                  Boards you create or open appear here automatically.
                </p>
              </div>
            ) : (
              <ul className="mt-4 space-y-3">
                {recentBoards.map((board) => (
                  <li key={board.shareCode}>
                    <Link
                      href={`/w/${board.shareCode}`}
                      className="flex items-center justify-between rounded-card border border-hairline bg-white p-4 hover:shadow-gw"
                    >
                      <div className="min-w-0">
                        <p className="truncate text-[16px] font-semibold text-ink">
                          {board.name}
                        </p>
                        <p className="mt-0.5 truncate text-[13px] text-muted">
                          /w/{board.shareCode} · {board.memberName}
                        </p>
                      </div>
                      <span className="ml-4 inline-flex shrink-0 items-center gap-1 text-[14px] font-medium text-ink">
                        Open
                        <ArrowRight className="h-4 w-4" />
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            )}
          </section>
        </div>
      </main>
    </div>
  );
}
