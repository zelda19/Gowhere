"use client";

import { useEffect, useRef } from "react";
import L from "leaflet";
import { reducedMotion } from "@/lib/motion";
import type { Pin, Place } from "@/lib/types";

export type PinnedPlace = Place & Pick<Pin, "lat" | "lng">;

interface SpotsMapProps {
  spots: PinnedPlace[];
  ratings: Map<string, number | null>;
  meetup: Pin | null;
  selectedId: string | null;
  onSelect: (id: string | null) => void;
}

export default function SpotsLeafletMap({ spots, ratings, meetup, selectedId, onSelect }: SpotsMapProps) {
  const container = useRef<HTMLDivElement>(null);
  const map = useRef<L.Map | null>(null);
  const markers = useRef(new Map<string, L.Marker>());
  const lastBounds = useRef("");

  useEffect(() => {
    if (!container.current) return;
    const smooth = !reducedMotion();
    const instance = L.map(container.current, {
      zoomControl: false, zoomAnimation: smooth, fadeAnimation: smooth, markerZoomAnimation: smooth,
      inertia: smooth, scrollWheelZoom: false,
    });
    L.control.zoom({ position: "bottomright" }).addTo(instance);
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 19, attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
    }).addTo(instance);
    instance.on("click", () => onSelect(null));
    map.current = instance;
    return () => {
      instance.remove();
      map.current = null;
      lastBounds.current = "";
    };
  }, [onSelect]);

  useEffect(() => {
    const instance = map.current;
    if (!instance) return;
    const layer = L.layerGroup().addTo(instance);
    const points: L.LatLngTuple[] = spots.map(({ lat, lng }) => [lat, lng]);
    if (meetup) points.push([meetup.lat, meetup.lng]);
    const bounds = L.latLngBounds(points);
    const key = points.length ? bounds.toBBoxString() : "empty";
    if (key !== lastBounds.current) {
      if (points.length) instance.fitBounds(bounds, {
        maxZoom: 15, paddingTopLeft: [48, 126], paddingBottomRight: [48, 70], animate: false,
      });
      else instance.setView([14.6, 121], 11, { animate: false });
      lastBounds.current = key;
    }

    if (meetup) {
      L.marker(meetup, {
        interactive: false, keyboard: false, title: "Meetup", zIndexOffset: -100,
        icon: L.divIcon({ className: "gw-meetup", html: "Meetup", iconSize: [76, 32], iconAnchor: [38, 52] }),
      }).addTo(layer);
    }
    const pins = markers.current;
    for (const spot of spots) {
      const rating = ratings.get(spot.id);
      const mark = document.createElement("span");
      mark.className = rating === undefined ? "gw-want-pin" : "gw-visited-pin";
      mark.textContent = rating === undefined ? "" : rating === null ? "✓" : `★${rating}`;
      const label = `${spot.name}, ${rating === undefined ? "Want to Try" : "Visited"}`;
      const marker = L.marker(spot, {
        title: label, icon: L.divIcon({ className: "gw-spot-pin", html: mark, iconSize: [48, 44] }),
      }).addTo(layer).on("click", () => onSelect(spot.id));
      const el = marker.getElement();
      el?.setAttribute("aria-label", label);
      el?.addEventListener("keydown", (event) => {
        if (event.key === "Enter" || event.key === " ") {
          event.preventDefault();
          onSelect(spot.id);
        }
      });
      pins.set(spot.id, marker);
    }
    return () => { layer.remove(); pins.clear(); };
  }, [spots, ratings, meetup, onSelect]);

  useEffect(() => {
    for (const [id, marker] of markers.current) {
      marker.getElement()?.setAttribute("aria-pressed", String(id === selectedId));
      marker.setZIndexOffset(id === selectedId ? 1000 : 0);
    }
    const selected = selectedId && markers.current.get(selectedId);
    if (selected) {
      map.current?.panInside(selected.getLatLng(), {
        paddingTopLeft: [32, 132], paddingBottomRight: [32, 262], animate: false,
      });
    }
  }, [selectedId, spots, ratings, meetup]);

  return <div ref={container} className="absolute inset-0 isolate rounded-[16px] bg-sand" aria-label="Map of saved spots" />;
}
