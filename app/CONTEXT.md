# app - Next.js Application Codebase

One job: hold the runnable **GoWhere** Next.js (App Router) + TypeScript + Tailwind + Supabase application, cleanly separated from the ICM planning/pipeline docs at the workspace root.

## Current Status
**M1–M3.6 implemented.** M4 pending; tracked in [milestone-checklist.md](../stages/03_mvp-build/output/milestone-checklist.md).

## Routes
- `src/app/api/workspaces/[share_code]/upload/route.ts` — `POST` validates the workspace member and photo, then uploads to the public `place-photos` bucket.
- `src/app/page.tsx` — `/` Home (`HomeClient`: Create Board form + `localStorage` recent boards)
- `src/app/w/[share_code]/page.tsx` — `/w/[share_code]` Workspace Board (server loads initial payload, renders `WorkspaceShell`)
- `src/app/api/workspaces/route.ts` — `POST` create workspace + initial member
- `src/app/api/workspaces/[share_code]/route.ts` — `GET` return `{ workspace, members, places, place_visits, outings, rsvps, votes }`
- `src/app/api/workspaces/[share_code]/members/route.ts` — `POST` join workspace (case-insensitive unique, `409` on duplicate)
- `src/app/api/workspaces/[share_code]/places/route.ts` — `POST` add place (validates `added_by` membership)
- `src/app/api/workspaces/[share_code]/places/[id]/route.ts` — `PATCH` edit place (validates place + member belong to workspace)

- `src/app/api/workspaces/[share_code]/places/[id]/visit/route.ts` — `POST` set or clear a member’s visit; validates workspace, place ownership, member and optional rating.
- `src/app/api/workspaces/[share_code]/outings/route.ts` — `POST` create outing (validates `member_id`, `max_votes_per_member` `1..20`, broadcasts update)
- `src/app/api/workspaces/[share_code]/outings/[id]/route.ts` — `PATCH` update outing `status` / `winner_place_id` (broadcasts update)
- `src/app/api/workspaces/[share_code]/outings/[id]/rsvp/route.ts` — `PUT` upsert member RSVP (`going | maybe | out`, `max_budget_tier`, `dietary_note`, broadcasts update)
- `src/app/api/workspaces/[share_code]/outings/[id]/votes/route.ts` — `POST` toggle/set `up | veto | null` vote (enforces `max_votes_per_member`, broadcasts update)

## Components (`src/components/`)
- `SpotDetailSheet.tsx` — shared spot details, live voting, personal visit editing and friends’ logs.
- `PhotoUploadField.tsx` — camera/gallery upload, preview, removal and an HTTP(S) URL fallback.
- `HomeClient.tsx` — landing header, Create Board form, recent boards list
- `WorkspaceShell.tsx` — shared Eat/Trip mode, active tab and member, places, visits, filters, spinner and live poll state
- `BottomNav.tsx` — Board, Map, Diary and Add Place; bottom navigation below 1128px and a desktop switcher
- `WorkspaceMapView.tsx` — personal map filters, unpinned list, selected spot preview with visit, rating, edit and voting actions
- `SpotsLeafletMap.tsx` — client-only Leaflet layer loaded on the Map tab, with visit markers, meetup anchor and automatic bounds
- `DiaryView.tsx` — My Diary / Everyone statistics, favorite spots, dated visit receipts and quick logging
- `BoardHeader.tsx` — `Eat | Trip` tabs, member chip, native mobile share with clipboard fallback
- `MemberPickerSheet.tsx` — bottom sheet / modal with existing member chips + join form
- `PlaceCardGrid.tsx` — responsive 1/2/3-up grid + empty state
- `PlaceCard.tsx` — board card and shared photo, Maps link, visit controls and upvote button
- `PlaceFormModal.tsx` — add/edit modal (`eat | trip`, name, budget tier, `est_cost_php`, tags, `image_url`, `maps_url`, `source_url`, address and notes)
- `MapPicker.tsx` / `LeafletMap.tsx` — explicit Nominatim search, geolocation and tap/drag pin on client-only Leaflet/OSM
- `FilterSearchPill.tsx` / `TagCategoryStrip.tsx` — responsive filter controls, visit and tri-state tag chips
- `BottomSheet.tsx` — native dialog styled as a mobile sheet or centered desktop modal
- `SpinnerModal.tsx` — filtered solo random pick & group tie-breaker lock, local acceptance, Maps and visit shortcut
- `OutingBar.tsx` — floating poll pill above the mobile nav (hidden during map previews) and sticky desktop rail
- `OutingPollDrawer.tsx` — `BottomSheet` for creating outings (lazy `MapPicker`), RSVPs, live vote tally, Lock Winner, Tie-Breaker Spin, and Mark Winner Visited (`1–5 ★`)

## Lib (`src/lib/`) & Migrations (`supabase/`)
- `src/lib/image-compress.ts` — browser WebP/JPEG encoding for phone uploads.
- `supabase/migrations/20261228120000_tabled_diary_fields.sql` — adds review notes, dish verdicts and photos to existing visits.
- `src/app/layout.tsx` — offline-safe Fraunces and Plus Jakarta Sans stylesheet imports from Fontsource.
- `src/lib/supabase/admin.ts` — server-only Supabase admin client (`import 'server-only'`, `SUPABASE_SERVICE_ROLE_KEY`)
- `src/lib/supabase/browser.ts` — browser Supabase client (`NEXT_PUBLIC_SUPABASE_URL` + `NEXT_PUBLIC_SUPABASE_ANON_KEY`) solely for Realtime Broadcast subscriptions
- `src/lib/supabase/broadcast.ts` — server-only `broadcastWorkspaceUpdated` helper (`httpSend` on `workspace:<share_code>`)
- `src/lib/workspace-data.ts` — server-only query helpers (`getWorkspaceByShareCode`, `getWorkspacePayload`, `assertMemberInWorkspace`)
- `src/lib/types.ts` — shared TypeScript interfaces matching `schema.sql`
- `src/lib/constants.ts` — budget labels, avatar colors, preset tags, `localStorage` helpers
- `src/lib/motion.ts` — interruptible Web Animations springs, delegated pointer/keyboard ripples, and reduced-motion-aware haptics
- `src/lib/haversine.ts` — great-circle distance in kilometers
- `src/lib/place-fields.ts` — HTTP(S) URL and optional location-field validation
- `src/lib/share-code.ts` — URL-safe `share_code` generator + validation helpers
- `supabase/migrations/20261228000000_initial_schema.sql` — copied from `stages/01_spec/output/schema.sql`
