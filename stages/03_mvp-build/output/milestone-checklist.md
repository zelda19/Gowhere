# GoWhere — Build Milestone Checklist

Tracking Stage `03_mvp-build` inside `app/`.

## M1 — Scaffold, Auth-less Workspaces & Places Board (`done`)
- [x] Next.js (App Router + TypeScript + Tailwind CSS + ESLint) scaffolded inside `app/`
- [x] Existing `app/.env.example` and `app/.env.local` preserved untouched
- [x] Schema migration copied to `app/supabase/migrations/20261228000000_initial_schema.sql`
- [x] Airbnb design tokens configured in `app/src/app/globals.css` (`#ffffff`, `#222222`, `#6a6a6a`, `#dddddd`, `#f7f7f7`, `#ff385c`, `#e00b41`, `#ffd1da`, `#c13515`; `8px`/`14px`/`9999px` radii; `.shadow-gw`)
- [x] Server-only Supabase admin client (`src/lib/supabase/admin.ts` with `import "server-only"`) and TypeScript types (`src/lib/types.ts`)
- [x] Route Handlers validating `share_code` & `member_id` membership:
  - `POST /api/workspaces`
  - `GET /api/workspaces/[share_code]`
  - `POST /api/workspaces/[share_code]/members` (`409` on case-insensitive duplicate)
  - `POST /api/workspaces/[share_code]/places`
  - `PATCH /api/workspaces/[share_code]/places/[id]`
- [x] UI implemented per `screens.md`: `/` (`HomeClient`), `/w/[share_code]` (`WorkspaceShell`, `BoardHeader`, `MemberPickerSheet`, `PlaceCardGrid`, `PlaceCard`, `PlaceFormModal`)
- [x] `app/CONTEXT.md` updated with actual routes, components, and `src/lib/` modules

### M1 Verification Output
- `npm run lint`: exited `0` (no warnings or errors)
- `npx tsc --noEmit`: exited `0` (no errors)
- `npm run build`: exited `0` (`✓ Compiled successfully`, `✓ Linting and checking validity of types`, `✓ Generating static pages (5/5)`)
- `SUPABASE_SERVICE_ROLE_KEY` scope check: only present in `app/src/lib/supabase/admin.ts` and `app/.env.example`

## M2 — Smart Filters & Solo "Pick for Me" (`done`)
- [x] Mobile filter sheet, desktop segmented pill, budget and tri-state category chips
- [x] Leaflet/OSM pin picker, explicit Nominatim search, geolocation, and Haversine distance
- [x] Per-member `place_visits`, "New to me", and visit toggle
- [x] Solo spinner, local pick, Maps link, and visit shortcut
- [x] M1 hardening: service-role grants, HTTP(S) URL validation, failed photo fallback, native Share with clipboard fallback, and mobile touch targets

### M2 Verification Output

`npm run lint` and `npx tsc --noEmit` both exited 0:

```text
npm notice run gowhere@0.1.0 lint
npm notice run eslint
npm notice run gowhere@0.1.0 npx
npm notice run 'tsc' --noEmit
```

`npm run build` exited 0 in an isolated copy of `app/` that excluded `.env.local`. No `window is not defined` errors. Output:

```text
npm notice run gowhere@0.1.0 build
npm notice run next build
   ▲ Next.js 15.2.4

   Creating an optimized production build ...
 ✓ Compiled successfully
   Linting and checking validity of types ...
   Collecting page data ...
   Generating static pages (0/5) ...
   Generating static pages (1/5)
   Generating static pages (2/5)
   Generating static pages (3/5)
 ✓ Generating static pages (5/5)
   Finalizing page optimization ...
   Collecting build traces ...

Route (app)                                            Size  First Load JS
┌ ○ /                                               2.42 kB         107 kB
├ ○ /_not-found                                       977 B         102 kB
├ ƒ /api/workspaces                                   151 B         101 kB
├ ƒ /api/workspaces/[share_code]                      151 B         101 kB
├ ƒ /api/workspaces/[share_code]/members              151 B         101 kB
├ ƒ /api/workspaces/[share_code]/places               151 B         101 kB
├ ƒ /api/workspaces/[share_code]/places/[id]          151 B         101 kB
├ ƒ /api/workspaces/[share_code]/places/[id]/visit    151 B         101 kB
└ ƒ /w/[share_code]                                 11.7 kB         117 kB
+ First Load JS shared by all                        101 kB
  ├ chunks/109-f093dd60cb5edee5.js                    46 kB
  ├ chunks/6f11b02d-5da09ef38651246a.js             53.2 kB
  └ other shared chunks (total)                     1.99 kB

○  (Static)   prerendered as static content
ƒ  (Dynamic)  server-rendered on demand
```

`rg --hidden -n SUPABASE_SERVICE_ROLE_KEY src .env.example`:

```text
.env.example:5:SUPABASE_SERVICE_ROLE_KEY=your-service-role-or-secret-key
src/lib/supabase/admin.ts:10:  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
src/lib/supabase/admin.ts:14:      "Missing NEXT_PUBLIC_SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY on server."
```

`python3 -I _tools/links.py --skip awesome-design-md`:

```text
18 files, 34 links and inputs checked, 0 broken
```

Focused assertions: `Haversine and place field assertions passed.`

Chromium fixture smoke passed at 375, 430 and 744 px. It exercised smart filters, Leaflet with stubbed search results, browser geolocation, broken-photo fallback, solo picking, visit toggles, URL rejection, and both Share paths. Live Supabase, public map services, and a physical phone were not used for this check.

### M2.1 Visited Log Polish

Adding a place can log a visit and optional 1–5 star rating in one save. The Visited chip preselects the form toggle; visited cards show and update ratings. Max budget now includes lower tiers, and Eat presets include `fast-food` and `coffee`.

| Command | Observed output (all exit 0) |
|---|---|
| `npm run lint` | `npm notice run gowhere@0.1.0 lint` → `npm notice run eslint`; no diagnostics |
| `npx tsc --noEmit` | `npm notice run gowhere@0.1.0 npx` → `npm notice run 'tsc' --noEmit`; no diagnostics |
| `npm run build` | `▲ Next.js 15.2.4`, `✓ Compiled successfully`, `✓ Generating static pages (5/5)`; built from an isolated copy of `app/` excluding `.env.local` |
| `python3 -I _tools/links.py --skip awesome-design-md` | `18 files, 34 links and inputs checked, 0 broken` |

Chromium (375 px, fixture database): `375px Chromium fixture smoke passed: inclusive max budget, visited filters, one-save optional rating, rating updates, and API validation.`

### M2.2 Mobile Motion Polish

Added Ryoku spring and effects tokens, press feedback, interruptible tab motion, swipeable mobile sheets, staggered card entry, rating/checkmark pops, and a decelerating solo roll. Kept the Airbnb palette, radii and shadow. Reduced motion snaps spatial movement, shows a static press wash, and skips haptics.

| Command | Observed output (all exit 0) |
|---|---|
| `npm run lint` | `npm notice run gowhere@0.1.0 lint` → `npm notice run eslint`; no diagnostics |
| `npx tsc --noEmit` | `npm notice run gowhere@0.1.0 npx` → `npm notice run 'tsc' --noEmit`; no diagnostics |
| `npm run build` | `▲ Next.js 15.2.4`, `✓ Compiled successfully`, `✓ Generating static pages (5/5)`; built from an isolated copy of `app/` excluding `.env.local` |
| `python3 -I _tools/links.py --skip awesome-design-md` | `18 files, 34 links and inputs checked, 0 broken` |

Spring assertions: `Spring position and velocity continuity assertions passed.`

Browser output: `375px Chromium motion smoke passed: interrupted tabs, quick-tap ripple, swipe return and dismissal, spinner, reduced-motion snap, and zero idle frame requests.`

The M2.1 visit/rating smoke test also passed against fixtures. Physical haptics and WebKit were not tested.

### M2.3 Mobile Frame-Pacing Fix

Filters and Add Place defer Leaflet until **Pick on map**. Sheets open before paint using precomputed transform easing, with a cubic-bezier fallback and temporary layer promotion. Press feedback uses an opacity wash and a small transform, with reduced-motion support.

| Command | Observed output (all exit 0) |
|---|---|
| `npm run lint` | `npm notice run gowhere@0.1.0 lint` → `npm notice run eslint`; no diagnostics |
| `npx tsc --noEmit` | `npm notice run gowhere@0.1.0 npx` → `npm notice run 'tsc' --noEmit`; no diagnostics |
| `npm run build` | `▲ Next.js 15.2.4`, `✓ Compiled successfully`, `✓ Generating static pages (5/5)`; isolated app copy excluding `.env.local` |
| CSS inspection | `No radial-gradient or @property animation in globals.css.` |
| `python3 -I _tools/links.py --skip awesome-design-md` | `18 files, 34 links and inputs checked, 0 broken` |

Browser output: `375px Chromium: Leaflet deferred in both sheets; open/close easing fallback and idle layer cleanup passed.` Swipe dismissal, reduced motion, and zero idle frame requests also passed. Physical-device frame pacing was not measured.

## M3 — Group Outings, RSVP, Live Vote & Broadcast (`done`)
- [x] Outings creation & `OutingBar` / `OutingPollDrawer` (sticky bottom bar mobile, sticky right rail desktop, lazy `MapPicker`)
- [x] RSVP (`going`, `maybe`, `out`), `max_budget_tier`, `dietary_note`
- [x] Live upvotes/vetoes + Supabase Realtime Broadcast (`workspace:<share_code>` via `src/lib/supabase/broadcast.ts` and `src/lib/supabase/browser.ts`)
- [x] Group-aware `FilterSearchPill` (`Just Me` / `Everyone coming`), `TagCategoryStrip` (`New to everyone coming`), `PlaceCard` floating badge (`New to all` / `Visited by X of Y going`), heart upvote + veto toggle
- [x] Tie-breaker spin (`SpinnerModal`), lock winner & mark winner visited (`1–5` rating) + mark outing done

### M3 Verification Output
- `npm run lint`: exited `0` (no warnings or errors)
- `npx tsc --noEmit`: exited `0` (no errors)
- `npm run build`: exited `0` (`✓ Compiled successfully`, `✓ Linting and checking validity of types`, `✓ Collecting page data`, `✓ Generating static pages (5/5)`)
  - Includes `/api/workspaces/[share_code]/outings`, `/outings/[id]`, `/outings/[id]/rsvp`, and `/outings/[id]/votes`
- `SUPABASE_SERVICE_ROLE_KEY` scope check: only present in `app/src/lib/supabase/admin.ts` and `app/.env.example` (never in `browser.ts` or any `'use client'` file)

## M3.5 — Tabled-Style Mobile Shell, Interactive Map & Diary (`done`)

- Warm paper and sand surfaces, receipt dividers and Latin Fraunces / Plus Jakarta Sans. `next/font/google` uses a local Fontsource cache through the Next 15 loader to avoid build-time Google requests.
- Board, Map and Diary share the workspace, Eat/Trip mode, visits and group poll. Map loads Leaflet on demand. The map filters are personal and independent of the Board filters.
- Everyone counts distinct visited spots and averages all rated visits. Each favorite appears once, with the highest rating and newest visit breaking ties. Only the active member's stars are editable.
- RSVP budget autosave, explicit note saving, failed-lock handling, post-lock spin guard, 44px Veto and server broadcast cleanup.

### M3.5 Verification Output

From `app/`, `npm run lint` and `npx tsc --noEmit` (both exit 0):

```text
npm notice run gowhere@0.1.0 lint
npm notice run eslint
npm notice run gowhere@0.1.0 npx
npm notice run 'tsc' --noEmit
```

From `app/`, `npm run build` (exit 0, environment-file read guard enabled; no SSR `window` errors):

```text
npm notice run gowhere@0.1.0 build
npm notice run next build
   ▲ Next.js 15.2.4

   Creating an optimized production build ...
 ✓ Compiled successfully
   Linting and checking validity of types ...
   Collecting page data ...
   Generating static pages (0/5) ...
   Generating static pages (1/5)
   Generating static pages (2/5)
   Generating static pages (3/5)
 ✓ Generating static pages (5/5)
   Finalizing page optimization ...
   Collecting build traces ...

Route (app)                                             Size  First Load JS
┌ ○ /                                                2.43 kB         107 kB
├ ○ /_not-found                                        978 B         102 kB
├ ƒ /api/workspaces                                    159 B         101 kB
├ ƒ /api/workspaces/[share_code]                       159 B         101 kB
├ ƒ /api/workspaces/[share_code]/members               159 B         101 kB
├ ƒ /api/workspaces/[share_code]/outings               159 B         101 kB
├ ƒ /api/workspaces/[share_code]/outings/[id]          159 B         101 kB
├ ƒ /api/workspaces/[share_code]/outings/[id]/rsvp     159 B         101 kB
├ ƒ /api/workspaces/[share_code]/outings/[id]/votes    159 B         101 kB
├ ƒ /api/workspaces/[share_code]/places                159 B         101 kB
├ ƒ /api/workspaces/[share_code]/places/[id]           159 B         101 kB
├ ƒ /api/workspaces/[share_code]/places/[id]/visit     159 B         101 kB
└ ƒ /w/[share_code]                                  91.3 kB         196 kB
+ First Load JS shared by all                         101 kB
  ├ chunks/4bd1b696-46740df66f3bdc44.js              53.2 kB
  ├ chunks/684-d58299d905a1b9ac.js                   45.4 kB
  └ other shared chunks (total)                      2.01 kB


○  (Static)   prerendered as static content
ƒ  (Dynamic)  server-rendered on demand
```

Secret scope: `rg -l SUPABASE_SERVICE_ROLE_KEY src .next/static` in `app/` and `git grep -l SUPABASE_SERVICE_ROLE_KEY HEAD -- app/.env.example` at root:

```text
src/lib/supabase/admin.ts
HEAD:app/.env.example
```

Chromium smoke (isolated production build with local Supabase fixtures and an intentional lock rejection, exit 0):

```text
375px Board: 0 Leaflet containers; navigation, outing and Veto targets passed.
Map: 3 All / 2 Visited / 1 Want to Try; preview, unpinned edit and collapsed pickers passed.
Diary: stats, favorites, newest-first receipts, member scope, Eat/Trip and pre-checked visit passed.
RSVP: budget 2 and dietary note persisted through reload; controls >= 44px.
PATCH /api/workspaces/[share_code]/outings/[id] failed: { message: 'Fixture lock refused' }
Tie-break: failed PATCH stayed unaccepted; retry locked winner and removed Spin Again.
375x667 reduced motion: marker visible above preview, rating synced to Diary, final receipt clears pill.
430/744/1127px: no bar overlap; 1280px: top tabs and sticky rail. 0 page errors.
```

The smoke test used the app’s route handlers. Live Realtime delivery and physical phones were not tested.

`python3 -I _tools/links.py --skip awesome-design-md` at root:

```text
18 files, 34 links and inputs checked, 0 broken
```

### M3.5 Palette — Cafe Paper & Cornflower

Switched Home and Workspace styling to the shared cream, sand, slate, and cornflower tokens. White on the primary blue measures 4.72:1. Layout, press motion, and reduced-motion rules were preserved.

- `rg -n "#ff385c|#e00b41|#ffd1da" src`: no output (0 matches; ripgrep exit 1).
- `npm run lint`: `npm notice run eslint`; exit 0.
- `npx tsc --noEmit`: `npm notice run 'tsc' --noEmit`; exit 0.
- `npm run build`: `✓ Compiled successfully`, `✓ Generating static pages (5/5)`; exit 0 in an app copy excluding `.env.local`.
- Chromium fixture smoke passed across the Board, Map, and Diary, including reduced motion at 375×667 and desktop navigation at 1280px.
- `python3 -I _tools/links.py --skip awesome-design-md`: `18 files, 34 links and inputs checked, 0 broken`.

## M3.6 — Tabled Experience Upgrade (`done`)

- Board cards, map previews, favorites, and diary receipts open the shared spot detail sheet. The sheet contains live voting, visit editing, and friends’ logs.
- Place and visit photos use the same phone upload field. Personal notes, dish verdicts, and visit photos persist independently of star-only updates.
- Switched to Fontsource CSS, restored Leaflet touch motion subject to reduced-motion preferences, and kept Leaflet deferred until Map opens.
- Apply `app/supabase/migrations/20261228120000_tabled_diary_fields.sql` before deploying the upgraded app. Photo uploads use a public Storage bucket.

### Verification output

```text
npm notice run gowhere@0.1.0 lint
npm notice run eslint
npm notice run gowhere@0.1.0 npx
npm notice run 'tsc' --noEmit
npm notice run gowhere@0.1.0 build
npm notice run next build
   ▲ Next.js 15.2.4
 ✓ Compiled successfully
 ✓ Generating static pages (5/5)
```

Lint, typecheck, and production build exited 0. The build ran in an app copy excluding both environment files and reported no Leaflet SSR errors.

```text
No font hack or legacy coral in app source.
app/src/lib/supabase/admin.ts
HEAD:app/.env.example
18 files, 34 links and inputs checked, 0 broken
```

```text
375px Chromium: clean feed, 44px Veto, review, all dish verdicts, compressed upload against fixture Storage, bad MIME rejection, rating-only preservation and receipt passed.
375px Chromium: favorite and map preview open details; Board 0 Leaflet containers, Map loaded, 0 page errors.
```

The smoke test used local Supabase and Storage fixtures. It did not apply the migration or test live Storage.

## M4 — Maps Link Parser, Mobile PWA, Delete Place, Hardening & Deploy Readiness (`done`)

- [x] Parse Google Maps links locally. Prefer exact pins, preserve manual pins until confirmed, and explain short links without following redirects.
- [x] Add standalone manifest, three PNG icons, Apple and OpenGraph metadata, and landing copy.
- [x] Confirm deletion inline, validate membership, scope deletion by workspace, broadcast and clear local references.
- [x] Read uploads once, reject malformed JSON, distinguish cleared filters from default meetup pins, and verify the diary migration ends with one schema reload notification.
- [x] Upgrade Next.js and its ESLint config from 15.2.4 to 15.5.31 after npm flagged the previous version for CVE-2025-66478.

### Verification output

`node --test tests/maps-parser.test.mjs` in `app/` (Node 26 emitted a module-type detection warning):

```text
✔ place pin takes precedence over viewport and query
✔ viewport and encoded query coordinates
✔ invalid coordinates, schemes and unrelated hosts are ignored
✔ short links are identified without resolving them
ℹ tests 4
ℹ pass 4
ℹ fail 0
```

`npm run lint` and `npx tsc --noEmit` in `app/`, then `npm run build` in an isolated copy with the same dependencies and no environment files. All exited 0. Build excerpts:

```text
npm notice run gowhere@0.1.0 lint
npm notice run eslint
npm notice run gowhere@0.1.0 npx
npm notice run 'tsc' --noEmit
npm notice run gowhere@0.1.0 build
npm notice run next build
   ▲ Next.js 15.5.31
 ✓ Compiled successfully in 10.5s
 ✓ Generating static pages (6/6)
┌ ○ /                                                2.42 kB         109 kB
├ ○ /manifest.webmanifest                              152 B         103 kB
└ ƒ /w/[share_code]                                  94.3 kB         201 kB
```

Service key name scan of app files excluding environment files and generated artifacts, plus `git grep -l SUPABASE_SERVICE_ROLE_KEY HEAD -- app/.env.example`:

```text
app/src/lib/supabase/admin.ts
HEAD:app/.env.example
```

`rg -il '#ff385c|#e00b41|#ffd1da' app/src` produced no output (0 matches). The production browser chunks also contained no service key name or legacy coral values.

375px Chromium, production server with local Supabase and map tile fixtures:

```text
Home metadata OK; manifest 200; PNG 192/512/180 all 200.
Workspace/member malformed and non-object JSON: 400; invalid/nonmember DELETE: 400/403.
375px: Board and collapsed picker 0 Leaflet containers; meetup cleared; short hint, auto-pin and manual update passed.
Saved exact pin 14.567,121.05 rendered on Map after reload.
Cancel and confirmed deletion passed; gone after reload, repeat DELETE 404; targets >=44px; 0 console/page errors.
375px Chromium: clean feed, 44px Veto, review, all dish verdicts, compressed upload against fixture Storage, bad MIME rejection, rating-only preservation and receipt passed.
375px Chromium: favorite and map preview open details; Board 0 Leaflet containers, Map loaded, 0 page errors.
```

`python3 -I _tools/links.py --skip awesome-design-md`:

```text
18 files, 34 links and inputs checked, 0 broken
```

Stage 04 handoff: browser review with Ame, physical-device installation, Vercel preview, live database cascades, Storage and Realtime delivery remain unverified.
