---
title: Data Model
description: Single source of truth for PostgreSQL tables supporting Eat & Trip boards without login
---

# Data Model

All entities live in PostgreSQL (Supabase). UUIDs are primary keys; `share_code` is an unguessable URL-safe slug (e.g. 10–12 chars) used to access a workspace without login.

## Tables

### `workspaces`
- `id` (uuid, PK)
- `name` (text, not null) — e.g. "Barkada", "Ame's Solo List"
- `share_code` (text, unique, not null) — unguessable code in `/w/[share_code]`
- `created_at` (timestamptz)

### `members`
- `id` (uuid, PK)
- `workspace_id` (uuid, FK -> `workspaces.id` on delete cascade)
- `display_name` (text, not null)
- `avatar_color` (text) — lightweight visual identity
- `created_at` (timestamptz)
- Unique constraint: `(workspace_id, lower(display_name))`

### `places`
Unified saved card for both **Eat** and **Trip** modes.
- `id` (uuid, PK)
- `workspace_id` (uuid, FK -> `workspaces.id` on delete cascade)
- `board_mode` (text, check in `('eat', 'trip')`)
- `name` (text, not null)
- `address` (text)
- `lat` (double precision)
- `lng` (double precision)
- `maps_url` (text)
- `image_url` (text, nullable) — shared place photo, uploaded or linked via HTTP(S)
- `source_url` (text) — optional TikTok/IG/blog link
- `budget_tier` (smallint, check `1..4`) — `1=₱`, `2=₱₱`, `3=₱₱₱`, `4=₱₱₱₱`
- `est_cost_php` (integer, nullable) — optional per-person estimate
- `tags` (text[], default `'{}'`) — cuisines (`ramen`, `samgyup`, `cafe`) or trip vibes (`beach`, `hike`, `staycation`)
- `notes` (text)
- `added_by` (uuid, FK -> `members.id` on delete set null)
- `created_at` (timestamptz)

### `place_visits`
Tracks who has already been to a place. Powers **"New to me"** and **"New to everyone coming"**.
- `place_id` (uuid, FK -> `places.id` on delete cascade)
- `member_id` (uuid, FK -> `members.id` on delete cascade)
- `visited_at` (date, default current_date)
- `rating` (smallint, nullable, check `1..5`)
- `review_note` (text, nullable) — member’s review, up to 500 characters
- `dishes` (jsonb, not null, default `[]`) — up to 15 `{ name, verdict }` entries; names are 1–60 trimmed characters, verdict is `loved`, `liked`, or `skip`
- `photo_url` (text, nullable) — HTTP(S) photo for this visit
- Primary key: `(place_id, member_id)`

### `outings`
A specific decision session (e.g. "Friday Dinner", "Solo Sunday Coffee", "Tagaytay Trip").
- `id` (uuid, PK)
- `workspace_id` (uuid, FK -> `workspaces.id` on delete cascade)
- `board_mode` (text, check in `('eat', 'trip')`)
- `title` (text, not null)
- `status` (text, check in `('open', 'locked', 'done')`, default `'open'`)
- `anchor_label` (text) — e.g. "SM North", "Home"
- `anchor_lat` (double precision)
- `anchor_lng` (double precision)
- `max_votes_per_member` (smallint, default `3`)
- `winner_place_id` (uuid, nullable, FK -> `places.id` on delete set null)
- `planned_date` (date, nullable)
- `created_at` (timestamptz)

### `rsvps`
Who is coming to an outing.
- `outing_id` (uuid, FK -> `outings.id` on delete cascade)
- `member_id` (uuid, FK -> `members.id` on delete cascade)
- `status` (text, check in `('going', 'maybe', 'out')`)
- `max_budget_tier` (smallint, nullable, check `1..4`)
- `dietary_note` (text)
- Primary key: `(outing_id, member_id)`

### `votes`
Member votes for places in an open outing.
- `outing_id` (uuid, FK -> `outings.id` on delete cascade)
- `place_id` (uuid, FK -> `places.id` on delete cascade)
- `member_id` (uuid, FK -> `members.id` on delete cascade)
- `vote_type` (text, check in `('up', 'veto')`, default `'up'`)
- `created_at` (timestamptz)
- Primary key: `(outing_id, place_id, member_id)`
