"use client";

import { useEffect, useRef } from "react";
import L from "leaflet";
import type { Pin } from "@/lib/types";

export default function LeafletMap({ pin, onChange }: { pin: Pin | null; onChange: (pin: Pin) => void }) {
  const container = useRef<HTMLDivElement>(null);
  const map = useRef<L.Map | null>(null);
  const marker = useRef<L.Marker | null>(null);
  const change = useRef(onChange);
  useEffect(() => { change.current = onChange; }, [onChange]);

  useEffect(() => {
    const node = container.current;
    if (!node) return;
    const instance = L.map(node, { scrollWheelZoom: false }).setView([14.6, 121], 11);
    L.tileLayer("https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}{r}.png", {
      subdomains: "abcd",
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors &copy; <a href="https://carto.com/attributions">CARTO</a>',
    }).addTo(instance);
    instance.on("click", ({ latlng }) => {
      const { lat, lng } = latlng.wrap();
      change.current({ lat, lng });
    });
    const observer = new ResizeObserver(() => instance.invalidateSize());
    observer.observe(node);
    map.current = instance;
    return () => { observer.disconnect(); instance.remove(); map.current = null; marker.current = null; };
  }, []);

  useEffect(() => {
    const instance = map.current;
    if (!instance) return;
    if (!pin) {
      marker.current?.remove();
      marker.current = null;
      return;
    }
    if (!marker.current) {
      marker.current = L.marker(pin, {
        draggable: true,
        alt: "Selected location",
        icon: L.divIcon({ className: "gw-map-pin", iconSize: [32, 32] }),
      }).addTo(instance);
      marker.current.on("dragend", () => {
        const point = marker.current?.getLatLng().wrap();
        if (point) change.current({ lat: point.lat, lng: point.lng });
      });
    }
    marker.current.setLatLng(pin);
    instance.setView(pin, pin.address ? Math.max(15, instance.getZoom()) : instance.getZoom());
  }, [pin]);

  return <div ref={container} aria-label="OpenStreetMap location picker" className="relative isolate h-52 rounded-[14px] bg-sand" />;
}
