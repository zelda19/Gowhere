"use client";

import { useLayoutEffect, useId, useRef, type PointerEvent, type ReactNode } from "react";
import { X } from "lucide-react";
import { animateSheet, reducedMotion, SpringTo } from "@/lib/motion";

export function Sheet({ labelledBy, onClose, className, children }: {
  labelledBy: string;
  onClose?: () => void;
  className: string;
  children: (dismiss: () => void) => ReactNode;
}) {
  const ref = useRef<HTMLDialogElement>(null);
  const spring = useRef<SpringTo | null>(null);
  const entering = useRef<Animation | null>(null);
  const closing = useRef<Animation | null>(null);
  const drag = useRef<{ id: number; origin: number; x: number; v: number; time: number } | null>(null);

  useLayoutEffect(() => {
    const dialog = ref.current;
    if (!dialog) return;
    dialog.showModal();
    const motion = new SpringTo(dialog, (x) => `translateY(${Math.max(0, x)}px)`);
    spring.current = motion;
    if (matchMedia("(max-width: 743px)").matches && !reducedMotion() && typeof dialog.animate === "function") {
      dialog.style.willChange = "transform";
      entering.current = animateSheet(dialog, [
        { transform: "translateY(100%)" }, { transform: "translateY(0)" },
      ], true);
      entering.current.onfinish = () => { dialog.style.willChange = ""; };
    }
    return () => {
      motion.stop();
      entering.current?.cancel();
      entering.current = null;
      closing.current?.cancel();
      closing.current = null;
      dialog.style.willChange = "";
      delete dialog.dataset.closing;
      dialog.close();
    };
  }, []);

  function dismiss() {
    const dialog = ref.current;
    if (!dialog || !onClose || closing.current) return;
    if (reducedMotion() || !dialog.animate) { onClose(); return; }
    const mobile = matchMedia("(max-width: 743px)").matches;
    const transform = getComputedStyle(dialog).transform;
    entering.current?.cancel();
    spring.current?.stop();
    dialog.dataset.closing = "";
    dialog.style.willChange = mobile ? "transform" : "opacity";
    closing.current = animateSheet(dialog, [
      { transform, opacity: 1 },
      mobile ? { transform: "translateY(100%)", opacity: 1 } : { transform, opacity: 0 },
    ], false);
    closing.current.onfinish = () => { dialog.style.willChange = ""; onClose(); };
  }

  function startDrag(event: PointerEvent<HTMLDivElement>) {
    if (event.pointerType !== "touch" || !event.isPrimary || closing.current) return;
    event.currentTarget.setPointerCapture(event.pointerId);
    const dialog = ref.current;
    const x = dialog ? Math.max(0, dialog.getBoundingClientRect().bottom - window.innerHeight) : 0;
    drag.current = { id: event.pointerId, origin: event.clientY - x, x, v: 0, time: event.timeStamp };
    entering.current?.cancel();
    if (!reducedMotion() && dialog) {
      dialog.style.willChange = "transform";
      spring.current?.snap(x);
    }
  }

  function moveDrag(event: PointerEvent<HTMLDivElement>) {
    const current = drag.current;
    if (!current || current.id !== event.pointerId) return;
    const x = Math.max(0, event.clientY - current.origin);
    const elapsed = event.timeStamp - current.time;
    if (elapsed > 0) current.v = (x - current.x) * 1000 / elapsed;
    current.x = x;
    current.time = event.timeStamp;
    if (!reducedMotion()) spring.current?.snap(x);
  }

  function endDrag(event: PointerEvent<HTMLDivElement>) {
    const current = drag.current;
    if (!current || current.id !== event.pointerId) return;
    drag.current = null;
    const v = event.timeStamp - current.time < 80 ? current.v : 0;
    const distance = Math.max(0, event.clientY - current.origin, current.x);
    if (event.type === "pointerup" && (distance > 90 || (distance > 12 && v > 550))) {
      dismiss();
    } else {
      const animation = spring.current?.to(0, { x: current.x, v });
      const dialog = ref.current;
      if (dialog && animation) animation.onfinish = () => { dialog.style.willChange = ""; };
      else if (dialog) dialog.style.willChange = "";
    }
  }

  return (
    <dialog ref={ref} aria-labelledby={labelledBy} onCancel={(event) => { event.preventDefault(); dismiss(); }}
      className={`gw-sheet shadow-gw fixed inset-x-0 top-auto bottom-0 m-0 max-h-[90dvh] w-full max-w-none overflow-y-auto overscroll-contain rounded-t-[20px] bg-white text-ink backdrop:bg-ink/50 min-[744px]:inset-0 min-[744px]:m-auto min-[744px]:rounded-[14px] ${className}`}>
      {onClose && <div aria-hidden="true" className="gw-handle grid h-11 shrink-0 place-items-center min-[744px]:hidden"
        onPointerDown={startDrag} onPointerMove={moveDrag} onPointerUp={endDrag} onPointerCancel={endDrag} onLostPointerCapture={endDrag}>
        <span className="h-1 w-10 rounded-full bg-hairline" />
      </div>}
      {children(dismiss)}
    </dialog>
  );
}

export default function BottomSheet({ title, onClose, children }: {
  title: string;
  onClose: () => void;
  children: ReactNode | ((dismiss: () => void) => ReactNode);
}) {
  const titleId = useId();
  return (
    <Sheet labelledBy={titleId} onClose={onClose} className="px-4 pb-[max(1rem,env(safe-area-inset-bottom))] min-[744px]:max-w-[560px] min-[744px]:pt-4">
      {(dismiss) => <>
        <header className="mb-3 flex items-center justify-between gap-3">
          <h2 id={titleId} className="text-2xl font-semibold wrap-anywhere">{title}</h2>
          <button type="button" onClick={dismiss} aria-label="Close" className="gw-state grid size-11 shrink-0 place-items-center rounded-full bg-sand"><X size={20} /></button>
        </header>
        {typeof children === "function" ? children(dismiss) : children}
      </>}
    </Sheet>
  );
}
