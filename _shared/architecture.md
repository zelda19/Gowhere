---
title: Architecture
description: Option A stack (Next.js App Router, Tailwind, Supabase Realtime, free OSM maps) with no-login security
---

# Architecture

## Chosen Stack (Option A)
- **Framework:** Next.js (App Router) + TypeScript
- **Styling:** Tailwind CSS (mobile-first PWA layout)
- **Database & Realtime:** Supabase (PostgreSQL + Supabase Realtime channel per workspace)
- **Maps & Distance:** Leaflet + OpenStreetMap tiles + Nominatim geocoding (free, no billing card) + Haversine distance calculation in TypeScript/SQL
- **Hosting:** Vercel (free tier) or Docker later

## No-Login Identity Model
Users do **not** create personal accounts:
1. Creating a workspace generates a shareable URL slug (e.g. `/w/friday-crew-7k2m`) and a workspace access secret/token stored in the URL or cookie.
2. On first visit to a workspace, the user either types a short nickname (creating a `members` row) or taps an existing member chip (*"I'm Ame"*) if switching devices.
3. The browser saves `{ workspaceId, memberId }` in `localStorage` so returning to the link remembers who they are automatically.
4. For solo indecisive use, a user creates a personal workspace and bookmarks its URL (or toggles **"Solo / Just Me"** on any outing).

## Security Without Personal Accounts
Because there is no Supabase Auth user session, **never** leave Supabase tables wide open to anonymous client writes:
- **Reads & Realtime:** Scoped to a workspace ID; browser subscribes to Supabase Realtime for live vote/RSVP/place updates.
- **Writes:** Go through **Next.js Route Handlers / Server Actions** using the server-side Supabase service role key (`SUPABASE_SERVICE_ROLE_KEY`, never exposed to the client). Every write validates the workspace's unguessable `share_code` (and `member_id` belongs to that workspace) before mutating Postgres.

## Distance Strategy
- **MVP:** Store `lat` and `lng` on each `place` and on each `outing` anchor point. Support picking a pin on Leaflet, searching via Nominatim, or pasting a Google Maps URL (parse `@lat,lng` when present). Compute Haversine distance in km client-side and server-side with zero API cost.
- **V2 (optional):** Add OpenRouteService for real driving/commute duration.
