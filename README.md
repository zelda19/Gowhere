# GoWhere

**Live:** [gowhere-six.vercel.app](https://gowhere-six.vercel.app)

A mobile-first, **zero-login** Shared Eat & Trip Board for indecisive solo outings and live group hangouts. Share a link (`/w/[share_code]`), pick your name, filter spots by what matters right now, and either spin **Pick for Me** or vote together live.

## Features
- **Eat & Trip modes** — switch between restaurants/cafes and trips/hangouts inside one board.
- **No-login access** — unguessable `share_code` URLs + `localStorage` member selection (no accounts or OAuth).
- **5 core filters** — who's coming (RSVP), budget tier (`₱`–`₱₱₱₱`), cuisine/category tags (include & exclude), distance (Haversine km from an anchor pin via Leaflet/OSM or Google Maps URL), and haven't visited yet (`New to me` / `New to everyone coming`).
- **Solo Pick for Me & Group Tie-Breaker** — randomizer over the currently filtered pool or tied top-voted spots.
- **Group Outings** — RSVPs (`Going` / `Maybe` / `Out`), `max_budget_tier`, dietary notes, live upvotes/vetoes synced via **Supabase Realtime Broadcast**, lock winner, and visit log with optional 1–5 star ratings.
- **Photo uploads & security** — JPEG/PNG/WebP uploads (up to 2 MB) to Supabase Storage; server-mediated writes via `SUPABASE_SERVICE_ROLE_KEY` with RLS locked down (zero anon Postgres policies).

## Tech Stack
- **Framework:** Next.js 15 (App Router) + TypeScript
- **Styling:** Tailwind CSS v4
- **Database, Storage & Realtime:** Supabase (PostgreSQL + Storage + Realtime Broadcast)
- **Maps:** Leaflet + OpenStreetMap + Nominatim + Haversine distance

## Local Setup

1. **Install dependencies:**
   ```bash
   cd app
   npm install
   ```

2. **Set up Supabase:**
   Run the SQL migrations in your Supabase SQL Editor, in order:
   - `app/supabase/migrations/20261228000000_initial_schema.sql`
   - `app/supabase/migrations/20261228120000_tabled_diary_fields.sql`

3. **Configure environment variables:**
   Copy `app/.env.example` to `app/.env.local` and fill in your Supabase keys:
   ```env
   NEXT_PUBLIC_SUPABASE_URL=...
   NEXT_PUBLIC_SUPABASE_ANON_KEY=...
   SUPABASE_SERVICE_ROLE_KEY=...
   ```
   *(Never expose `SUPABASE_SERVICE_ROLE_KEY` to the browser or any `NEXT_PUBLIC_*` variable.)*

4. **Run the dev server:**
   ```bash
   npm run dev
   ```
   Open [http://localhost:3000](http://localhost:3000).

## Verification Commands
Run inside `app/`:
```bash
npm run lint
npx tsc --noEmit
npm run build
```

From the repo root, check workspace links:
```bash
python3 -I _tools/links.py --skip awesome-design-md
```

## Repo Structure
| Path | Description |
| --- | --- |
| `app/` | Next.js + Tailwind + Supabase application source & migrations |
| `stages/` | 4-stage ICM build pipeline (`01_spec`, `02_ux-wireframes`, `03_mvp-build`, `04_verify`) |
| `_shared/` | Product vision, architecture, data model, and UI rules |
| `_tools/` | Link & index utilities |
