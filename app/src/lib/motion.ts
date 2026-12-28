const reducedQuery = "(prefers-reduced-motion: reduce)";

export function reducedMotion() {
  return window.matchMedia(reducedQuery).matches;
}

export function hapticTick() {
  if (!reducedMotion() && typeof navigator.vibrate === "function") navigator.vibrate(10);
}

// The entrance curve stops at its first crossing of 1 so the sheet never lifts off the bottom edge.
export const SHEET_OPEN_EASING = "linear(0, 0.0193 2.45%, 0.0792 5.3%, 0.2183 9.75%, 0.5534 19.4%, 0.7131 25.05%, 0.8252 30.3%, 0.9142 36.35%, 0.9735 43.2%, 1 50.305%, 1)";
export const SHEET_CLOSE_EASING = "linear(0, 0.0158 2.05%, 0.0761 4.9%, 0.2412 10.15%, 0.489 17.8%, 0.6369 23.45%, 0.7556 29.5%, 0.8481 36.35%, 0.9179 44.8%, 0.9651 56.05%, 0.9924 75.3%, 1)";

export function animateSheet(node: HTMLElement, frames: Keyframe[], opening: boolean) {
  const options = { duration: opening ? 435 : 150, fill: opening ? "none" : "forwards" } as const;
  try {
    return node.animate(frames, { ...options, easing: opening ? SHEET_OPEN_EASING : SHEET_CLOSE_EASING });
  } catch {
    const easing = opening ? "cubic-bezier(0.24, 0.15, 0.20, 1)" : "cubic-bezier(0.23, 0.18, 0.15, 1)";
    return node.animate(frames, { ...options, easing });
  }
}

// Unit mass, time in seconds; sample the continuous solution without an integration loop.
export function stepSpring(x: number, v: number, target: number, z: number, k: number, t: number) {
  const displacement = x - target;
  const decay = z * Math.sqrt(k);
  if (z === 1) {
    const slope = v + decay * displacement;
    const envelope = Math.exp(-decay * t);
    const offset = displacement + slope * t;
    return { x: target + envelope * offset, v: envelope * (slope - decay * offset) };
  }
  if (z > 1) {
    const spread = Math.sqrt(decay ** 2 - k);
    const slow = -decay + spread;
    const fast = -decay - spread;
    const weight = (v - fast * displacement) / (slow - fast);
    const a = weight * Math.exp(slow * t);
    const b = (displacement - weight) * Math.exp(fast * t);
    return { x: target + a + b, v: slow * a + fast * b };
  }
  const frequency = Math.sqrt(k - decay ** 2);
  const slope = (v + decay * displacement) / frequency;
  const cosine = Math.cos(frequency * t);
  const sine = Math.sin(frequency * t);
  const envelope = Math.exp(-decay * t);
  const offset = displacement * cosine + slope * sine;
  return { x: target + envelope * offset, v: envelope * (frequency * (slope * cosine - displacement * sine) - decay * offset) };
}

export class SpringTo {
  private animation?: Animation;
  private sample: (seconds: number) => { x: number; v: number };

  constructor(private node: HTMLElement, private transform: (x: number) => string, initial = 0) {
    this.sample = () => ({ x: initial, v: 0 });
  }

  snap(x: number) {
    this.stop();
    this.sample = () => ({ x, v: 0 });
    this.node.style.transform = this.transform(x);
  }

  to(target: number, start?: { x: number; v: number }) {
    const elapsed = Number(this.animation?.currentTime ?? 0) / 1000;
    const { x, v } = start ?? this.sample(elapsed);
    this.snap(target);
    if (reducedMotion() || !this.node.animate || (x === target && !v)) return;

    const duration = 435;
    this.sample = (seconds) => seconds >= duration / 1000
      ? { x: target, v: 0 }
      : stepSpring(x, v, target, 0.8, 380, seconds);
    const intervals = 44;
    this.animation = this.node.animate(Array.from({ length: intervals + 1 }, (_, index) => ({
      transform: this.transform(this.sample((index / intervals) * duration / 1000).x),
    })), { duration });
    return this.animation;
  }

  stop() {
    this.animation?.cancel();
    this.animation = undefined;
  }
}

const stateSelector = ".gw-state, .gw-primary, .gw-secondary";

export function attachRipple(node: HTMLElement) {
  const releases = new Map<HTMLElement, number>();
  const pointers = new Map<number, HTMLElement>();
  let keyboard: HTMLElement | undefined;

  function start(target: EventTarget | null) {
    const control = target instanceof Element ? target.closest<HTMLElement>(stateSelector) : null;
    if (!control || !node.contains(control) || control.matches(':disabled, [aria-disabled="true"]')) return;
    window.clearTimeout(releases.get(control));
    control.dataset.ripple = "";
    control.dataset.pressed = "";
    return control;
  }

  function release(control: HTMLElement) {
    delete control.dataset.pressed;
    releases.set(control, window.setTimeout(() => {
      delete control.dataset.ripple;
      releases.delete(control);
    }, 180));
  }

  function pointerDown(event: PointerEvent) {
    if (event.button !== 0) return;
    const control = start(event.target);
    if (control) pointers.set(event.pointerId, control);
  }

  function pointerEnd(event: PointerEvent) {
    const control = pointers.get(event.pointerId);
    if (control) release(control);
    pointers.delete(event.pointerId);
  }

  function keyDown(event: KeyboardEvent) {
    if (!event.repeat && (event.key === " " || event.key === "Enter")) keyboard = start(event.target);
  }

  function releaseKey() {
    if (keyboard) release(keyboard);
    keyboard = undefined;
  }

  node.addEventListener("pointerdown", pointerDown, true);
  node.addEventListener("keydown", keyDown, true);
  node.addEventListener("focusout", releaseKey);
  window.addEventListener("pointerup", pointerEnd, true);
  window.addEventListener("pointercancel", pointerEnd, true);
  window.addEventListener("keyup", releaseKey);
  return () => {
    node.removeEventListener("pointerdown", pointerDown, true);
    node.removeEventListener("keydown", keyDown, true);
    node.removeEventListener("focusout", releaseKey);
    window.removeEventListener("pointerup", pointerEnd, true);
    window.removeEventListener("pointercancel", pointerEnd, true);
    window.removeEventListener("keyup", releaseKey);
    for (const control of [...releases.keys(), ...pointers.values(), ...(keyboard ? [keyboard] : [])]) {
      window.clearTimeout(releases.get(control));
      delete control.dataset.ripple;
      delete control.dataset.pressed;
    }
  };
}

export function observeScrollReveal(container: HTMLElement): () => void {
  const items = Array.from(container.children).filter(
    (el): el is HTMLElement => el instanceof HTMLElement
  );
  if (items.length === 0) return () => {};

  if (reducedMotion() || typeof IntersectionObserver === "undefined") {
    for (const item of items) item.dataset.revealed = "true";
    return () => {};
  }

  const reveal = (el: HTMLElement, staggerIndex: number) => {
    const delay = Math.min(staggerIndex * 32, 160);
    el.style.setProperty("--gw-reveal-delay", `${delay}ms`);
    el.dataset.revealed = "true";
  };

  const vh = window.innerHeight || 0;
  let initialIndex = 0;
  const observer = new IntersectionObserver(
    (entries) => {
      let batchIndex = 0;
      for (const entry of entries) {
        if (!entry.isIntersecting) continue;
        const target = entry.target as HTMLElement;
        reveal(target, batchIndex++);
        observer.unobserve(target);
      }
    },
    { rootMargin: "0px 0px -24px 0px", threshold: 0.05 }
  );

  for (const item of items) {
    if (item.dataset.revealed === "true") continue;
    item.classList.add("gw-reveal");
    if (item.getBoundingClientRect().top < vh) {
      reveal(item, initialIndex++);
    } else {
      observer.observe(item);
    }
  }

  return () => observer.disconnect();
}
