# app - Next.js Application Codebase

One job: hold the runnable Next.js (App Router) + TypeScript + Tailwind + Supabase application, cleanly separated from the ICM planning/pipeline docs at the workspace root.

## Current Status
Not scaffolded yet. Next.js app initialization happens at the start of [03_mvp-build](../stages/03_mvp-build/CONTEXT.md) once `01_spec` and `02_ux-wireframes` pass their checks.

## Planned Layout
- `src/app/` — App Router pages (`/` landing, `/w/[share_code]` workspace board) and server route handlers (`/api/...`)
- `src/components/` — UI components (BoardToggle, FilterBar, PlaceCard, PickForMeModal, OutingDrawer, MapPicker)
- `src/lib/` — Supabase server/browser helpers, Haversine distance utility, Google Maps URL coordinate parser
- `supabase/` — SQL migrations copied from `stages/01_spec/output/schema.sql`
