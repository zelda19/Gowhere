"use client";

import { useEffect, useId, useRef, useState } from "react";
import { Camera } from "lucide-react";
import { compressPhoto } from "@/lib/image-compress";
import { isHttpUrl } from "@/lib/place-fields";

export default function PhotoUploadField({ value, onChange, shareCode, memberId, onBusy, disabled }: {
  value: string; onChange: (value: string) => void; shareCode: string; memberId: string | null;
  onBusy: (busy: boolean) => void; disabled?: boolean;
}) {
  const id = useId();
  const input = useRef<HTMLInputElement>(null);
  const uploadRequest = useRef<AbortController | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");
  useEffect(() => () => uploadRequest.current?.abort(), []);

  async function upload(file: File) {
    if (!memberId || busy) return;
    const controller = new AbortController();
    uploadRequest.current = controller;
    setBusy(true);
    onBusy(true);
    setError("");
    try {
      const photo = await compressPhoto(file);
      if (controller.signal.aborted) return;
      const fields = new FormData();
      fields.set("member_id", memberId);
      fields.set("file", photo, `photo.${photo.type.split("/")[1]}`);
      const res = await fetch(`/api/workspaces/${shareCode}/upload`, { method: "POST", body: fields, signal: controller.signal });
      const payload = await res.json();
      if (!res.ok || !isHttpUrl(payload.url)) throw new Error(payload.error || "Could not upload photo.");
      if (!controller.signal.aborted) onChange(payload.url);
    } catch (error) {
      if (!controller.signal.aborted) setError(error instanceof Error && error.message ? error.message : "Could not upload photo.");
    } finally {
      if (!controller.signal.aborted) {
        setBusy(false);
        onBusy(false);
      }
    }
  }

  return <div className="space-y-2">
    {isHttpUrl(value) && <div className="flex items-center gap-3">
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={value} alt="Photo preview" className="size-20 rounded-btn object-cover" />
      <button type="button" className="gw-secondary" disabled={busy || disabled} onClick={() => onChange("")}>Remove photo</button>
    </div>}
    <input ref={input} type="file" accept="image/*" hidden onChange={(event) => {
      const file = event.currentTarget.files?.[0];
      event.currentTarget.value = "";
      if (file) void upload(file);
    }} />
    <button type="button" className="gw-secondary gap-2" disabled={!memberId || busy || disabled} onClick={() => input.current?.click()}>
      <Camera size={16} />{busy ? "Uploading…" : "Upload photo"}
    </button>
    <details>
      <summary className="flex min-h-11 cursor-pointer items-center text-sm text-muted">Or paste photo URL</summary>
      <label htmlFor={id} className="sr-only">Photo URL</label>
      <input id={id} type="url" value={value} onChange={(event) => onChange(event.target.value)} disabled={busy || disabled}
        placeholder="https://…" className="min-h-11 w-full rounded-btn border border-hairline px-3 text-[16px]" />
    </details>
    {error && <p role="alert" className="text-sm text-error">{error}</p>}
  </div>;
}
