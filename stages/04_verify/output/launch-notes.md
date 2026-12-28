# GoWhere — Launch Notes

**Live URL:** `https://gowhere-six.vercel.app`

## What's Included (MVP)
- **Unified Eat & Trip Boards** — switch between restaurants/cafes (`eat`) and trips/hangouts (`trip`) inside a single shared workspace.
- **No-Login Access** — unguessable `/w/[share_code]` links + `localStorage` member selection (zero accounts or OAuth).
- **Smart Filters & Solo Picker** — inclusive budget tiers (`₱`–`₱₱₱₱`), tri-state tag include/exclude chips, Haversine distance from an anchor pin (Leaflet/OSM, Nominatim, or local Google Maps `@lat,lng` / `!3d...!4d...` parser), visit filters (`New to me` / `New to everyone coming`), and **Pick for Me** randomizer.
- **Tabled-Style Map & Food Diary** — lazy-loaded interactive Leaflet map with personal filters, unpinned list, `My Diary` / `Everyone` stats, favorite spots, and dated visit receipts with star ratings, review notes, dish verdicts, and photos.
- **No-Login Group Outings & Live Broadcast** — RSVPs (`Going` / `Maybe` / `Out`) with budget caps and dietary notes, live upvotes/vetoes synced via **Supabase Realtime Broadcast** (`workspace:<share_code>`), tie-breaker spin, winner lock, and inline place deletion.
- **Mobile PWA** — standalone `manifest.webmanifest`, PNG icons (`192`/`512`/`180`), Apple/OpenGraph metadata, and security headers (`Referrer-Policy: strict-origin-when-cross-origin`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`).

## Required Supabase Migrations (timestamp order)
1. `app/supabase/migrations/20261228000000_initial_schema.sql`
2. `app/supabase/migrations/20261228120000_tabled_diary_fields.sql` (ends with `notify pgrst, 'reload schema';`)

## Required Vercel Environment Variables (names only)
Set project root to `app/` (Next.js preset) and configure:
- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY` *(server-only; never expose in client code or `NEXT_PUBLIC_*`)*

## Known MVP Non-Goals
- Email/password or OAuth personal accounts.
- Turn-by-turn navigation or paid Google Maps billing APIs.
- Expense splitting, payment processing, or booking integrations.
- Public social feed or cross-workspace user discovery.
