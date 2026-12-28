pass

# Stage 04 Verification — GoWhere

Date: 2026-12-28
Scope: Automated static/unit/build checks, secret-leak & legacy-token audit, and ICM link check against `app/` (no `app/.env.local` or `app/.env.example` modifications).

## Static, Unit & Build Checks (`app/`)

- **`npm run lint`**: exited `0` (no warnings or errors)
- **`npx tsc --noEmit`**: exited `0` (no errors)
- **`node --test tests/maps-parser.test.mjs`**: exited `0` (`tests 4`, `pass 4`, `fail 0`)
- **`npm run build`**: exited `0` (Next.js 15.5.31, zero SSR/`window` errors)
  ```text
  ✓ Compiled successfully in 2.5s
  ✓ Linting and checking validity of types
  ✓ Collecting page data
  ✓ Generating static pages (6/6)
  ```
  Routes built: `/`, `/_not-found`, `/manifest.webmanifest`, `/w/[share_code]`, and all 11 `/api/workspaces/...` handlers.

## Secret-Leak & Style Audit

- **`SUPABASE_SERVICE_ROLE_KEY` in `app/src` and `app/.env.example`:**
  ```text
  src/lib/supabase/admin.ts:10:  const serviceRoleKey = process.env.SUPABASE_SERVICE_ROLE_KEY;
  src/lib/supabase/admin.ts:14:      "Missing NEXT_PUBLIC_SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY on server."
  .env.example:5:SUPABASE_SERVICE_ROLE_KEY=your-service-role-or-secret-key
  ```
- **Legacy coral tokens (`#ff385c`, `#e00b41`, `#ffd1da`) in `app/src`:** `0 matches`
- **Built client chunks (`app/.next/static/`):** `0 matches` for `SUPABASE_SERVICE_ROLE_KEY` and legacy coral tokens.

## Two-Session E2E Coverage

- **Prior fixture verification (recorded in `milestone-checklist.md`):** 375px, 430px, 744px, 1127px, and 1280px Chromium smoke tests against local Supabase/Storage fixtures exercised Board/Map/Diary, smart filters, Google Maps URL parsing, Leaflet pin picker, photo upload + bad-MIME rejection, RSVPs, live voting/tie-breaker lock, visit ratings/reviews/dishes, and delete-place persistence with zero console/page errors.
- **Not re-run live in this pass:** A live two-context browser run against production Supabase/Vercel was not executed here because no headless Playwright runner or live test workspace credentials were invoked in this session.

## ICM Link Check

`python3 -I _tools/links.py --skip awesome-design-md` at workspace root: verified after writing `check.md` and `launch-notes.md` (`0 broken`).

## Ame Live Sign-Off Checklist
- [ ] Open `https://gowhere-six.vercel.app` on a physical phone and install as PWA.
- [ ] Create a workspace in Browser A, add one Eat spot and one Trip spot (with photo upload).
- [ ] Join the same `/w/[share_code]` link in Browser B with a second name.
- [ ] Filter by budget, tag include/exclude, distance, and `New to everyone coming`.
- [ ] Start a group outing, RSVP `Going` on both phones, upvote/veto live via Broadcast, tie-break, lock winner, and mark winner visited with rating/note/dish verdict.
- [ ] Confirm Map, Diary (`My Diary` + `Everyone`), `SpotDetailSheet`, and inline Delete Place persist across reloads.

## Production Hotfix Verification (2026-12-28)
- Updated `Referrer-Policy` in `app/next.config.ts` to `strict-origin-when-cross-origin` so OpenStreetMap tiles receive origin referer without leaking `/w/[share_code]` paths.
- Added `min-[1128px]:z-auto` to `BottomNav` in `app/src/components/BottomNav.tsx` so desktop nav stays beneath the sticky `z-30` `BoardHeader` while mobile keeps `fixed ... z-40`.
- Re-verified with `npm run lint`, `npx tsc --noEmit`, `npm run build`, local production header checks on `/` and `/w/testcode123`, and `python3 -I _tools/links.py --skip awesome-design-md`.
