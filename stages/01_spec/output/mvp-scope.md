# MVP Scope

Scope boundaries for the **Shared Eat & Trip Board** web app (mobile-first PWA, Next.js App Router + TypeScript + Tailwind + Supabase Postgres, zero personal login).

## Modes

| Mode | Must-Have (MVP) | Deferred (Post-MVP) |
| --- | --- | --- |
| **Eat Mode** | • Unified `places` card with `board_mode = 'eat'`<br>• Budget tier (`₱`–`₱₱₱₱`) + optional `est_cost_php`<br>• Cuisine/vibe multi-select tags (include & exclude)<br>• Optional `maps_url` / `source_url` (TikTok/IG/blog) & notes<br>• Coordinates (`lat`/`lng`) via Leaflet pin, Nominatim search, or Google Maps `@lat,lng` paste | • Automatic social link scraping / previews<br>• Menu/price photo uploads<br>• Operating-hours / "Open Now" API sync<br>• Restaurant reservation or delivery links |
| **Trip / Hangout Mode** | • Same unified `places` card with `board_mode = 'trip'`<br>• Activity/vibe tags (`beach`, `hike`, `staycation`, `mall`, etc.)<br>• Distance filter via Haversine (`< 3 km`, `< 10 km`, `< 30 km`, etc.) from outing anchor pin<br>• Budget tier + optional `est_cost_php` | • Multi-stop itinerary builder / day-by-day timeline<br>• Driving/commute duration via OpenRouteService<br>• Turn-by-turn navigation<br>• Booking integrations & weather overlays |
| **Solo Indecisive Mode** | • Zero-login personal workspace (bookmark `/w/[share_code]`) or **"Just Me"** quick filter on any outing<br>• All 5 core filters (who's coming = just me, budget, cuisine/category, distance, **"New to me"**)<br>• **"Pick for Me" spinner / randomizer** over the filtered pool<br>• One-tap **"Mark Visited"** with optional 1–5 rating | • Weighted / smart recommendation algorithm<br>• Daily streak or gamified discovery badges<br>• Mood quiz onboarding before spinning |
| **Group Hangout Mode** | • No-login shareable URL (`/w/[share_code]`) + `localStorage` member chip selection<br>• Outings with per-member RSVP (`going`, `maybe`, `out`), optional `max_budget_tier`, and `dietary_note`<br>• **"New to everyone coming"** filter (excludes places visited by any `going` member)<br>• Live Realtime upvotes (`up`) & optional vetoes (`veto`), capped by `max_votes_per_member`<br>• Tie-breaker **"Spin / Decide for Me"** among top-voted spots<br>• Lock winner (`status = 'locked'`, `winner_place_id`) & one-tap **"Mark Visited"** (`status = 'done'`) | • Push notifications / SMS / Messenger bots<br>• Expense splitting & payment tracking<br>• Calendar sync (Google/Apple Calendar)<br>• Public social feed or cross-workspace discovery<br>• Email/password or OAuth personal accounts |

## Core Cross-Cutting MVP Requirements

- **No-login identity:** Access via unguessable `share_code` (`/w/[share_code]`) + `localStorage` `{ workspaceId, memberId }`.
- **All 5 filters day 1:** Who's coming (RSVP), budget tier (`1..4`), cuisine/trip category tags (include/exclude), distance (Haversine km from anchor), and haven't visited yet (per-member visit log).
- **Server-mediated writes:** All mutations go through Next.js Route Handlers using `SUPABASE_SERVICE_ROLE_KEY`; no wide-open anonymous write RLS policies.
