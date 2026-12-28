"use client";

import { useEffect, useLayoutEffect, useRef, useState } from "react";
import Link from "next/link";
import { Check, ChevronDown, Compass, MapPin, Share2, Utensils } from "lucide-react";
import type { BoardMode, Member } from "@/lib/types";

import { attachRipple, SpringTo } from "@/lib/motion";

interface BoardHeaderProps {
  workspaceName: string;
  boardMode: BoardMode;
  onModeChange: (mode: BoardMode) => void;
  activeMember: Member | null;
  onOpenMemberPicker: () => void;
}

export default function BoardHeader({
  workspaceName,
  boardMode,
  onModeChange,
  activeMember,
  onOpenMemberPicker,
}: BoardHeaderProps) {
  const [copied, setCopied] = useState(false);
  const [scrolled, setScrolled] = useState(false);

  const sentinel = useRef<HTMLDivElement>(null);
  const eat = useRef<HTMLButtonElement>(null);
  const trip = useRef<HTMLButtonElement>(null);
  const underline = useRef<HTMLSpanElement>(null);
  const motion = useRef<SpringTo | null>(null);
  const target = useRef(boardMode === "eat" ? 0 : 1);

  useEffect(() => attachRipple(document.documentElement), []);
  useEffect(() => {
    const node = sentinel.current;
    if (!node || typeof IntersectionObserver === "undefined") return;
    const observer = new IntersectionObserver(
      ([entry]) => setScrolled(!entry.isIntersecting),
      { threshold: 0 }
    );
    observer.observe(node);
    return () => observer.disconnect();
  }, []);
  useLayoutEffect(() => {
    const first = eat.current;
    const second = trip.current;
    const mark = underline.current;
    if (!first || !second || !mark) return;
    let start = 0;
    let end = 0;
    let startWidth = 0;
    let endWidth = 0;
    const spring = new SpringTo(mark, (x) =>
      `translateX(${start + (end - start) * x}px) scaleX(${startWidth + (endWidth - startWidth) * x})`);
    function measure() {
      if (!first || !second) return;
      start = first.offsetLeft;
      end = second.offsetLeft;
      startWidth = first.offsetWidth;
      endWidth = second.offsetWidth;
      spring.snap(target.current);
    }
    measure();
    motion.current = spring;
    const observer = new ResizeObserver(measure);
    observer.observe(first);
    observer.observe(second);
    observer.observe(first.parentElement!);
    return () => { observer.disconnect(); spring.stop(); motion.current = null; };
  }, []);

  useLayoutEffect(() => {
    target.current = boardMode === "eat" ? 0 : 1;
    motion.current?.to(target.current);
  }, [boardMode]);

  async function handleShare() {
    const url = window.location.href;
    if (navigator.share && window.matchMedia("(max-width: 743px), (pointer: coarse)").matches) {
      try {
        await navigator.share({ title: workspaceName, url });
        return;
      } catch (error) {
        if (error instanceof DOMException && error.name === "AbortError") return;
      }
    }
    try {
      await navigator.clipboard.writeText(url);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      window.prompt("Copy this board link:", url);
    }
  }

  return (
    <>
    <div ref={sentinel} aria-hidden="true" className="h-px w-full" />
    <header
      data-scrolled={scrolled ? "true" : undefined}
      className={`sticky top-0 z-30 border-b border-hairline transition-[background-color,box-shadow] duration-200 ${
        scrolled ? "bg-canvas/90 backdrop-blur-md shadow-gw" : "bg-canvas"
      }`}
    >
      <div className="mx-auto flex h-16 max-w-[1280px] items-center justify-between gap-2 px-4 sm:h-20 sm:px-6 lg:px-8">
        <div className="flex min-w-0 items-center gap-3">
          <Link
            href="/"
            className="flex min-h-11 min-w-11 shrink-0 items-center justify-center gap-1.5 font-editorial text-2xl font-bold tracking-tight text-primary"
            aria-label="GoWhere home"
          >
            <MapPin className="text-highlight" size={25} strokeWidth={2.25} />
            <span className="hidden sm:inline">GoWhere</span>
          </Link>
          <span className="hidden truncate text-sm text-muted min-[768px]:inline min-[1128px]:hidden">
            / {workspaceName}
          </span>
        </div>

        <nav
          aria-label="Board mode"
          className="relative flex h-full shrink-0 items-center gap-3 sm:gap-8"
        >
          <button
            type="button"
            ref={eat}
            aria-pressed={boardMode === "eat"}
            onClick={() => onModeChange("eat")}
            className={`gw-state relative flex h-full items-center gap-1.5 text-[15px] font-semibold sm:text-[16px] ${
              boardMode === "eat" ? "text-ink" : "text-muted"
            }`}
          >
            <Utensils className="h-4 w-4" />
            <span>Eat</span>
          </button>

          <button
            type="button"
            ref={trip}
            aria-pressed={boardMode === "trip"}
            onClick={() => onModeChange("trip")}
            className={`gw-state relative flex h-full items-center gap-1.5 text-[15px] font-semibold sm:text-[16px] ${
              boardMode === "trip" ? "text-ink" : "text-muted"
            }`}
          >
            <Compass className="h-4 w-4" />
            <span>Trip</span>
          </button>
          <span ref={underline} aria-hidden="true" className="pointer-events-none absolute bottom-0 left-0 h-[2px] w-px origin-left bg-primary" />
        </nav>

        <div className="flex shrink-0 items-center gap-2">
          <button
            type="button"
            onClick={onOpenMemberPicker}
            className="gw-state inline-flex h-11 min-w-11 items-center gap-1.5 rounded-full border border-hairline bg-white px-2 text-[13px] font-medium hover:bg-sand sm:text-sm"
          >
            <span
              className="flex h-5 w-5 items-center justify-center rounded-[9999px] text-[11px] font-semibold text-white"
              style={{
                backgroundColor: activeMember?.avatar_color ?? "var(--color-ink)",
              }}
            >
              {(activeMember?.display_name?.[0] ?? "?").toUpperCase()}
            </span>
            <span className="max-w-[52px] truncate sm:max-w-[110px]">
              {activeMember?.display_name ?? "Join"}
            </span>
            <ChevronDown className="h-3.5 w-3.5 text-muted" />
          </button>

          <button
            type="button"
            onClick={handleShare}
            className="gw-state inline-flex h-11 min-w-11 items-center justify-center gap-1.5 rounded-full border border-hairline bg-white px-3 text-sm font-medium hover:bg-sand"
            aria-label={copied ? "Link copied" : "Share board"}
          >
            {copied ? (
              <>
                <Check className="h-4 w-4 text-ink" />
                <span className="hidden sm:inline">Copied</span>
              </>
            ) : (
              <>
                <Share2 className="h-4 w-4 text-ink" />
                <span className="hidden sm:inline">Share</span>
              </>
            )}
          </button>
        </div>
      </div>
    </header>
    </>
  );
}
