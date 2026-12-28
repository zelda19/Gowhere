<div align="center">

# GoWhere

**Stop asking "where should we eat?" Share a link, pick a name, filter what matters, and go.**

A mobile-first, **zero-login** Shared Eat & Trip Board PWA for indecisive solo outings and live group hangouts.

[**Live Demo: gowhere-six.vercel.app**](https://gowhere-six.vercel.app)

![Next.js 15](https://img.shields.io/badge/Next.js-15.5-000000?style=flat-square&logo=nextdotjs&logoColor=white)
![TypeScript](https://img.shields.io/badge/TypeScript-5-3178C6?style=flat-square&logo=typescript&logoColor=white)
![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-4-06B6D4?style=flat-square&logo=tailwindcss&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Postgres_%7C_Realtime_%7C_Storage-3ECF8E?style=flat-square&logo=supabase&logoColor=white)
![PWA Ready](https://img.shields.io/badge/PWA-Ready-5A0FC8?style=flat-square)

</div>

---

## Why GoWhere?

Deciding on food or a weekend hangout usually dies in a group chat. GoWhere replaces endless scrolling and login walls with a single unguessable board link (`/w/[share_code]`):

- **Works solo:** Open your board, filter by budget/distance/new-to-me, and hit **Pick for Me**.
- **Works with friends:** Everyone taps the link, picks their name, RSVPs, votes live, and locks a winner in seconds.
- **Zero accounts:** No passwords, no OAuth, no app-store friction. Just a shareable URL and `localStorage` identity.

---

## Key Features

| Feature | What It Does |
| --- | --- |
| **Eat & Trip Boards** | Switch between restaurants/cafes (`Eat`) and hangouts/trips (`Trip`) inside one shared workspace. |
| **5 Smart Filters** | Filter by who's coming (RSVP), budget tier (`Budget`, `Mid`, `Pricey`, `Splurge`), cuisine/vibe tags (include & exclude), distance radius (Haversine km from an anchor pin), and unvisited status (`New to me` / `New to everyone coming`). |
| **Solo Picker & Tie-Breaker** | Randomize from the currently filtered pool, or break ties among the top-voted spots during a group poll. |
| **Live Group Outings** | RSVP (`Going` / `Maybe` / `Out`) with budget caps and dietary notes, upvote/veto spots live via **Supabase Realtime Broadcast**, lock the winner, and log the visit. |
| **Interactive Map & Diary** | Lazy-loaded Leaflet/OpenStreetMap view with Nominatim search and a Google Maps `@lat,lng` / `!3d...!4d...` URL parser. Track `My Diary` and `Everyone` visit receipts with 1-5 star ratings, notes, dish verdicts, and photos. |
| **Mobile-First PWA** | Standalone manifest, icons, safe-area sheet drawers, GPU-only scroll-reveal motion with `prefers-reduced-motion` support, and frosted header elevation on scroll. |

---

## How It Works

1. **Create a board** on `/` and get an unguessable `/w/[share_code]` link.
2. **Add spots** with budget tier, optional per-person cost (`PHP`), tags, photos (up to 2 MB), and coordinates via map pin, search, or a pasted Google Maps link.
3. **Filter or start a poll:** Keep it solo with **Pick for Me**, or open a Group Outing so friends can RSVP, upvote, and veto in real time.
4. **Lock & log it:** Mark the winner **Visited** with a rating, review note, dish tags, and photo so it shows up in your shared diary.

---

## Architecture & Security

GoWhere keeps PostgreSQL **Row Level Security (RLS) 100% locked down** with zero anonymous read or write policies.

```mermaid
flowchart LR
    Browser["Browser / Mobile PWA\n(Next.js Client)"] -->|"REST API calls"| API["Next.js Route Handlers\n(validate share_code + member_id)"]
    API -->|"SUPABASE_SERVICE_ROLE_KEY\n(server-only)"| DB[("Supabase Postgres\n& Storage")]
    API -->|"httpSend 'workspace-updated'"| RT["Supabase Realtime Broadcast\n(workspace:&lt;share_code&gt;)"]
    RT -->|"Live ping (anon key)"| Browser
```

- **Server-mediated writes:** Every mutation goes through Next.js Route Handlers using `SUPABASE_SERVICE_ROLE_KEY` (isolated behind `import "server-only"` in `app/src/lib/supabase/admin.ts`).
- **Privacy-friendly headers:** Configured with `Referrer-Policy: strict-origin-when-cross-origin` (protects `/w/[share_code]` paths while keeping OpenStreetMap tile requests valid), `X-Content-Type-Options: nosniff`, and `X-Frame-Options: DENY`.
- **Safe uploads:** JPEG/PNG/WebP uploads (up to 2 MB) are stored in Supabase Storage with validated content types.

---

## Tech Stack

- **Framework:** Next.js 15.5 (App Router) + React 19 + TypeScript
- **Styling & Typography:** Tailwind CSS v4, Fraunces Variable & Plus Jakarta Sans Variable
- **Backend:** Supabase (PostgreSQL, Storage, Realtime Broadcast)
- **Maps & Location:** Leaflet, OpenStreetMap tiles, Nominatim search, Haversine distance
- **Icons:** Lucide React
- **Hosting:** Vercel (`app/` root directory)

---

## Local Setup

### Prerequisites
- Node.js 20+
- A [Supabase](https://supabase.com) project

### 1. Install dependencies
```bash
cd app
npm install
```

### 2. Run database migrations
Execute the SQL files in your Supabase SQL Editor, in timestamp order:
1. `app/supabase/migrations/20261228000000_initial_schema.sql`
2. `app/supabase/migrations/20261228120000_tabled_diary_fields.sql`

### 3. Configure environment variables
Copy `app/.env.example` to `app/.env.local` and fill in your Supabase keys:

```env
NEXT_PUBLIC_SUPABASE_URL=your_supabase_url
NEXT_PUBLIC_SUPABASE_ANON_KEY=your_supabase_anon_key
SUPABASE_SERVICE_ROLE_KEY=your_service_role_key
```

> **Security note:** Never expose `SUPABASE_SERVICE_ROLE_KEY` in client code or any `NEXT_PUBLIC_*` variable.

### 4. Start the dev server
```bash
npm run dev
```

Open [http://localhost:3000](http://localhost:3000).

---

## Verification

Run inside `app/`:

```bash
npm run lint
npx tsc --noEmit
node --test tests/maps-parser.test.mjs
npm run build
```

From the repo root, verify internal workspace links:

```bash
python3 -I _tools/links.py --skip awesome-design-md
```

---

## Project Structure

| Path | Purpose |
| --- | --- |
| `app/` | Next.js App Router source, components, API Route Handlers, tests, and Supabase migrations |
| `stages/` | 4-stage build pipeline (`01_spec`, `02_ux-wireframes`, `03_mvp-build`, `04_verify`) |
| `_shared/` | Product vision, architecture, data model, and UI conventions |
| `_tools/` | Link and index utilities |

---

## MVP Non-Goals

To keep GoWhere fast and simple, the following are intentionally out of scope:
- Email/password or OAuth personal accounts
- Paid Google Maps billing APIs or turn-by-turn navigation
- Expense splitting, payments, or table bookings
- Public social feeds or cross-workspace discovery
