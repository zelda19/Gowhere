<div align="center">

# GoWhere

**"Where do you wanna eat?" "Idk, you pick." — not anymore.**

A mobile app, zero-login Shared Eat & Trip Board PWA. Good for when you're deciding solo, and good for when the whole group chat is being indecisive.

[**Live Demo: gowhere-six.vercel.app**](https://gowhere-six.vercel.app)

![Next.js 15](https://img.shields.io/badge/Next.js-15.5-000000?style=flat-square&logo=nextdotjs&logoColor=white)
![TypeScript](https://img.shields.io/badge/TypeScript-5-3178C6?style=flat-square&logo=typescript&logoColor=white)
![Tailwind CSS](https://img.shields.io/badge/Tailwind_CSS-4-06B6D4?style=flat-square&logo=tailwindcss&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Postgres_%7C_Realtime_%7C_Storage-3ECF8E?style=flat-square&logo=supabase&logoColor=white)
![PWA Ready](https://img.shields.io/badge/PWA-Ready-5A0FC8?style=flat-square)

</div>

---

## Why I made this

Every time my friends and I try to figure out where to eat, it turns into 30 minutes of scrolling through a group chat and nobody actually deciding. So I built GoWhere to kill that. No logins, no OAuth, no "download our app first" — just a board link (`/w/[share_code]`) you send to people.

- **On your own:** open the board, filter by budget/distance/whatever, and hit **Pick for Me**.
- **With friends:** everyone taps the link, picks a name, RSVPs, votes, and you lock in a winner in like a minute.
- **No accounts, ever.** Just the URL and `localStorage` for identity.

---

## What it actually does

| Feature | What it does |
| --- | --- |
| **Eat & Trip Boards** | One board, two modes — restaurants/cafes (`Eat`) or hangouts/trips (`Trip`). |
| **5 filters** | Who's coming (RSVP), budget (`Budget`/`Mid`/`Pricey`/`Splurge`), cuisine or vibe tags (include and exclude), distance radius (Haversine km from a pin), and "new to me" / "new to everyone coming". |
| **Solo picker + tie-breaker** | Randomizes from whatever's left after your filters, or breaks ties when a group poll ends in a draw. |
| **Live group outings** | RSVP (`Going` / `Maybe` / `Out`) with budget caps and dietary notes, upvote/veto spots in real time over Supabase Realtime, lock the winner, log the visit. |
| **Map + diary** | Leaflet/OpenStreetMap view (lazy-loaded), Nominatim search, and it'll even parse a pasted Google Maps link (`@lat,lng` or `!3d...!4d...`). Keeps a visit diary — 1-5 stars, notes, what you ordered, photos. |
| **Actually a PWA** | Installable, safe-area drawers, scroll-reveal that's GPU-only and respects `prefers-reduced-motion`, header that frosts up on scroll. |

---

## How you'd actually use it

1. Make a board on `/`, get a `/w/[share_code]` link nobody could guess.
2. Add spots — budget tier, rough per-person cost in PHP, tags, a couple photos (2 MB max), and coords (pin it, search it, or just paste a Google Maps link).
3. Filter it down and hit **Pick for Me**, or spin up a Group Outing so people can RSVP/upvote/veto live.
4. Lock the winner, mark it **Visited**, rate it, leave a note — it lands in the shared diary.

---

## How it's put together

I kept the Postgres Row Level Security locked all the way down — no anonymous reads, no anonymous writes, period.

```mermaid
flowchart LR
    Browser["Browser / Mobile PWA\n(Next.js Client)"] -->|"REST API calls"| API["Next.js Route Handlers\n(validate share_code + member_id)"]
    API -->|"SUPABASE_SERVICE_ROLE_KEY\n(server-only)"| DB[("Supabase Postgres\n& Storage")]
    API -->|"httpSend 'workspace-updated'"| RT["Supabase Realtime Broadcast\n(workspace:&lt;share_code&gt;)"]
    RT -->|"Live ping (anon key)"| Browser
```

- **Writes go through the server, always.** Every mutation hits a Next.js Route Handler using `SUPABASE_SERVICE_ROLE_KEY`, which is walled off behind `import "server-only"` in `app/src/lib/supabase/admin.ts`.
- **Headers I bothered to set:** `Referrer-Policy: strict-origin-when-cross-origin` (keeps `/w/[share_code]` paths from leaking while still letting OpenStreetMap tiles load fine), `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`.
- **Uploads:** JPEG/PNG/WebP only, 2 MB cap, content-type checked before it hits Supabase Storage.

---

## Stack

- **Framework:** Next.js 15.5 (App Router), React 19, TypeScript
- **Styling/fonts:** Tailwind v4, Fraunces Variable + Plus Jakarta Sans Variable
- **Backend:** Supabase (Postgres, Storage, Realtime Broadcast)
- **Maps:** Leaflet, OpenStreetMap tiles, Nominatim, Haversine for distance
- **Icons:** Lucide React
- **Hosting:** Vercel, `app/` as the root

---

## Running it locally

### You'll need
- Node.js 20+
- A [Supabase](https://supabase.com) project

### 1. Install
```bash
cd app
npm install
```

### 2. Run the migrations
In the Supabase SQL Editor, run these in order:
1. `app/supabase/migrations/20261228000000_initial_schema.sql`
2. `app/supabase/migrations/20261228120000_tabled_diary_fields.sql`

### 3. Set up your env vars
Copy `app/.env.example` to `app/.env.local` and drop in your Supabase keys:

```env
NEXT_PUBLIC_SUPABASE_URL=your_supabase_url
NEXT_PUBLIC_SUPABASE_ANON_KEY=your_supabase_anon_key
SUPABASE_SERVICE_ROLE_KEY=your_service_role_key
```

> **Don't** let `SUPABASE_SERVICE_ROLE_KEY` anywhere near client code or a `NEXT_PUBLIC_*` var. Seriously.

### 4. Start it up
```bash
npm run dev
```

[http://localhost:3000](http://localhost:3000)

---

## Checking my work

From `app/`:

```bash
npm run lint
npx tsc --noEmit
node --test tests/maps-parser.test.mjs
npm run build
```

From the repo root, to check internal links aren't broken:

```bash
python3 -I _tools/links.py --skip awesome-design-md
```

---

## Where stuff lives

| Path | What's there |
| --- | --- |
| `app/` | The actual Next.js app — components, API route handlers, tests, Supabase migrations |
| `stages/` | The 4 stages I built this in (`01_spec`, `02_ux-wireframes`, `03_mvp-build`, `04_verify`) |
| `_shared/` | Product vision, architecture notes, data model, UI conventions |
| `_tools/` | Link/index scripts |

---

## What I'm deliberately NOT building (yet)

Keeping this simple on purpose:
- Email/password or OAuth accounts
- Paid Google Maps APIs or turn-by-turn directions
- Splitting bills, payments, table reservations
- Public feeds or discovering other people's boards