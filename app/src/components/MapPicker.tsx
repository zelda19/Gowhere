"use client";

import dynamic from "next/dynamic";
import { useEffect, useId, useRef, useState } from "react";
import type { Pin } from "@/lib/types";

const LeafletMap = dynamic(() => import("./LeafletMap"), {
  ssr: false,
  loading: () => <div className="h-52 rounded-[14px] bg-sand p-3">Loading map…</div>,
});

let nextSearchAt = 0;

type SearchResult = { lat: string; lon: string; display_name: string; place_id: number };

export default function MapPicker({ pin, onChange }: { pin: Pin | null; onChange: (pin: Pin | null) => void }) {
  const mapId = useId();
  const searchRequest = useRef<AbortController | null>(null);
  const [mapOpen, setMapOpen] = useState(false);
  const [query, setQuery] = useState("");
  const [results, setResults] = useState<SearchResult[]>([]);
  const [busy, setBusy] = useState(false);
  const [status, setStatus] = useState("");
  useEffect(() => () => searchRequest.current?.abort(), []);

  async function search() {
    if (busy || !query.trim()) return;
    if (Date.now() < nextSearchAt) {
      setStatus("Wait a moment before searching again.");
      return;
    }
    nextSearchAt = Date.now() + 1000;
    searchRequest.current?.abort();
    const controller = new AbortController();
    searchRequest.current = controller;
    setBusy(true);
    setStatus("Searching…");
    setResults([]);
    try {
      const params = new URLSearchParams({ q: query.trim(), format: "jsonv2", limit: "5" });
      const response = await fetch(`https://nominatim.openstreetmap.org/search?${params}`, { signal: controller.signal });
      if (!response.ok) throw new Error("Search failed");
      const matches: SearchResult[] = await response.json();
      if (controller.signal.aborted) return;
      setResults(matches);
      setStatus(matches.length ? "Choose a search result." : "No locations found.");
    } catch {
      if (!controller.signal.aborted) setStatus("Search unavailable. You can still drop a pin on the map.");
    } finally {
      if (!controller.signal.aborted) setBusy(false);
    }
  }

  function locate() {
    if (!navigator.geolocation) {
      setStatus("Location is unavailable in this browser.");
      return;
    }
    setBusy(true);
    setResults([]);
    setStatus("Finding your location…");
    navigator.geolocation.getCurrentPosition(({ coords }) => {
      onChange({ lat: coords.latitude, lng: coords.longitude, address: "My location" });
      setStatus("");
      setBusy(false);
    }, () => {
      setStatus("Could not get your location. Search or tap the map instead.");
      setBusy(false);
    }, { timeout: 10000 });
  }

  return (
    <div className="space-y-2">
      <div className="flex gap-2">
        <input aria-label="Search for a location" placeholder="Search for a location" value={query}
          onChange={(event) => setQuery(event.target.value)}
          onKeyDown={(event) => { if (event.key === "Enter") { event.preventDefault(); void search(); } }}
          className="min-h-11 min-w-0 flex-1 rounded-[8px] border border-hairline px-3 text-[16px]" />
        <button type="button" disabled={busy || !query.trim()} onClick={search} className="gw-secondary">Search</button>
      </div>
      <div className="flex flex-wrap gap-2">
        <button type="button" disabled={busy} onClick={locate} className="gw-secondary">Use my location</button>
        <button type="button" aria-expanded={mapOpen} aria-controls={mapId} onClick={() => setMapOpen(!mapOpen)} className="gw-secondary">{mapOpen ? "Hide map" : "Pick on map"}</button>
        {pin && <button type="button" disabled={busy} onClick={() => onChange(null)} className="gw-secondary">Clear pin</button>}
      </div>
      {status && <p role="status" className="text-sm text-muted">{status}</p>}
      {results.length > 0 && <ul className="max-h-40 overflow-auto rounded-[8px] border border-hairline">
        {results.map((result) => <li key={result.place_id}>
          <button type="button" className="min-h-11 w-full border-b border-hairline p-2 text-left text-sm"
            onClick={() => {
              onChange({ lat: Number(result.lat), lng: Number(result.lon), address: result.display_name });
              setResults([]);
              setStatus("");
            }}>{result.display_name}</button>
        </li>)}
      </ul>}
      <div id={mapId} hidden={!mapOpen}>
        {mapOpen && <LeafletMap pin={pin} onChange={onChange} />}
      </div>
      {(pin || mapOpen) && <p className="text-sm text-muted">
        {pin ? `${pin.address ? `${pin.address} · ` : "Pin: "}${pin.lat.toFixed(4)}, ${pin.lng.toFixed(4)}` : "Tap the map to drop a pin, then drag it to adjust."}
      </p>}
    </div>
  );
}
