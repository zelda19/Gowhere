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
  draftPin: Pin | null;
  onSelect: (id: string | null) => void;
  onPinChange: (pin: Pin) => void;
}

export default function SpotsLeafletMap({
  spots,
  ratings,
  meetup,
  selectedId,
  draftPin,
  onSelect,
  onPinChange,
}: SpotsMapProps) {
  const container = useRef<HTMLDivElement>(null);
  const map = useRef<L.Map | null>(null);
  const markers = useRef(new Map<string, L.Marker>());
  const draftMarker = useRef<L.Marker | null>(null);
  const lastBounds = useRef("");
  const lastPannedId = useRef<string | null>(null);
  const selectedRef = useRef(selectedId);
  const onSelectRef = useRef(onSelect);
  const onPinChangeRef = useRef(onPinChange);

  useEffect(() => {
    selectedRef.current = selectedId;
  }, [selectedId]);
  useEffect(() => {
    onSelectRef.current = onSelect;
  }, [onSelect]);
  useEffect(() => {
    onPinChangeRef.current = onPinChange;
  }, [onPinChange]);

  useEffect(() => {
    const node = container.current;
    if (!node) return;
    const smooth = !reducedMotion();
    const instance = L.map(node, {
      zoomControl: false,
      zoomAnimation: smooth,
      fadeAnimation: smooth,
      markerZoomAnimation: smooth,
      inertia: smooth,
      scrollWheelZoom: true,
    });
    L.control.zoom({ position: "bottomright" }).addTo(instance);
    L.tileLayer("https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png", {
      subdomains: "abcd",
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors &copy; <a href="https://carto.com/attributions">CARTO</a>',
    }).addTo(instance);
    instance.on("click", ({ latlng }) => {
      if (selectedRef.current) {
        onSelectRef.current(null);
        return;
      }
      const { lat, lng } = latlng.wrap();
      onPinChangeRef.current({ lat, lng });
    });
    const observer = new ResizeObserver(() => instance.invalidateSize());
    observer.observe(node);
    map.current = instance;
    return () => {
      observer.disconnect();
      instance.remove();
      map.current = null;
      draftMarker.current = null;
      lastBounds.current = "";
      lastPannedId.current = null;
    };
  }, []);

  useEffect(() => {
    const instance = map.current;
    if (!instance) return;
    const layer = L.layerGroup().addTo(instance);
    const points: L.LatLngTuple[] = spots.map(({ lat, lng }) => [lat, lng]);
    if (meetup) points.push([meetup.lat, meetup.lng]);
    const bounds = L.latLngBounds(points);
    const key = points.length ? bounds.toBBoxString() : "empty";
    if (key !== lastBounds.current) {
      if (points.length) {
        instance.fitBounds(bounds, {
          maxZoom: 15,
          paddingTopLeft: [48, 126],
          paddingBottomRight: [48, 70],
          animate: false,
        });
      } else {
        instance.setView([14.6, 121], 11, { animate: false });
      }
      lastBounds.current = key;
    }

    if (meetup) {
      L.marker(meetup, {
        interactive: false,
        keyboard: false,
        title: "Meetup",
        zIndexOffset: -100,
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
        title: label,
        icon: L.divIcon({ className: "gw-spot-pin", html: mark, iconSize: [48, 44] }),
      })
        .addTo(layer)
        .on("click", () => onSelectRef.current(spot.id));
      const el = marker.getElement();
      el?.setAttribute("aria-label", label);
      el?.addEventListener("keydown", (event) => {
        if (event.key === "Enter" || event.key === " ") {
          event.preventDefault();
          onSelectRef.current(spot.id);
        }
      });
      pins.set(spot.id, marker);
    }
    return () => {
      layer.remove();
      pins.clear();
    };
  }, [spots, ratings, meetup]);

  useEffect(() => {
    const instance = map.current;
    if (!instance) return;
    if (!draftPin) {
      draftMarker.current?.remove();
      draftMarker.current = null;
      return;
    }
    if (!draftMarker.current) {
      draftMarker.current = L.marker(draftPin, {
        draggable: true,
        alt: "New pin location",
        zIndexOffset: 1200,
        icon: L.divIcon({ className: "gw-map-pin", iconSize: [32, 32] }),
      }).addTo(instance);
      draftMarker.current.on("dragend", () => {
        const point = draftMarker.current?.getLatLng().wrap();
        if (point) onPinChangeRef.current({ lat: point.lat, lng: point.lng });
      });
    }
    draftMarker.current.setLatLng(draftPin);
    if (draftPin.address) {
      instance.setView(draftPin, Math.max(15, instance.getZoom()), { animate: false });
    } else {
      instance.panInside(draftPin, {
        paddingTopLeft: [32, 132],
        paddingBottomRight: [32, 220],
        animate: false,
      });
    }
  }, [draftPin]);

  useEffect(() => {
    for (const [id, marker] of markers.current) {
      marker.getElement()?.setAttribute("aria-pressed", String(id === selectedId));
      marker.setZIndexOffset(id === selectedId ? 1000 : 0);
    }
    if (selectedId && selectedId !== lastPannedId.current) {
      const selected = markers.current.get(selectedId);
      if (selected) {
        map.current?.panInside(selected.getLatLng(), {
          paddingTopLeft: [32, 132],
          paddingBottomRight: [32, 262],
          animate: false,
        });
        lastPannedId.current = selectedId;
      }
    } else if (!selectedId) {
      lastPannedId.current = null;
    }
  }, [selectedId, spots, ratings, meetup]);

  return <div ref={container} className="absolute inset-0 isolate rounded-[16px] bg-sand" aria-label="Map of saved spots" />;
}
