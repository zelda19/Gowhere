# User Flows

Zero-login, mobile-first flows for the **Shared Eat & Trip Board**. All mutations go through Next.js Route Handlers validating `share_code` (and `member_id` membership) via `SUPABASE_SERVICE_ROLE_KEY`.

---

## 1. Create or Join a Workspace (No Login)

### 1a. Create Workspace
1. User opens `/` (landing page) and taps **Create Board**.
2. User enters a board name (e.g., *"Barkada"* or *"Ame's Solo List"*) and their short display name (e.g., *"Ame"*).
3. Client calls `POST /api/workspaces`.
4. Server generates an unguessable URL-safe `share_code` (10–12 chars), inserts the `workspaces` row and initial `members` row, and returns `{ workspace, member }`.
5. Client stores `{ workspaceId, memberId }` in `localStorage` and navigates to `/w/[share_code]`.
6. User copies the `/w/[share_code]` link to bookmark (solo) or drop in group chat (group).

### 1b. Join Existing Workspace
1. User opens `/w/[share_code]` from a shared link or bookmark.
2. App checks `localStorage` for `{ workspaceId, memberId }`:
   - **Returning device:** automatically selects their member chip and loads the board.
   - **New device / first visit:** shows a lightweight picker sheet with existing member chips (*"I'm Ame"*) and a **"New here? Enter your name"** input.
3. If tapping an existing chip, client saves `{ workspaceId, memberId }` to `localStorage` immediately.
4. If entering a new name, client calls `POST /api/workspaces/[share_code]/members`; server enforces case-insensitive uniqueness `(workspace_id, lower(display_name))`, inserts the `members` row, and returns the member.
5. Client saves `{ workspaceId, memberId }` to `localStorage` and subscribes to the Supabase Realtime Broadcast channel `workspace:<share_code>`.

---

## 2. Add a Place (Budget, Tags, Location)

1. From `/w/[share_code]`, user taps **+ Add Place**.
2. User toggles board mode (**Eat** or **Trip**).
3. User enters **Name** (required), selects **Budget tier** (`₱` to `₱₱₱₱`), and optionally enters **Est. cost (PHP/person)**.
4. User adds **Tags** (cuisine for Eat, e.g., `ramen`, `cafe`; activity/vibe for Trip, e.g., `beach`, `staycation`).
5. User sets **Location** using one of three zero-billing options:
   - Paste a Google Maps URL (server/client parses `@lat,lng` when present).
   - Search an address via Nominatim geocoding.
   - Drop/adjust a pin on the Leaflet (OpenStreetMap) map.
6. User optionally adds **Source URL** (TikTok/IG/blog) and **Notes**.
7. User taps **Save**. Client calls `POST /api/workspaces/[share_code]/places`.
8. Server validates `share_code` and `added_by` member membership, inserts into `places`, and returns the row.
9. The Route Handler emits a Supabase Realtime Broadcast event on `workspace:<share_code>`, pushing the new place card to everyone viewing `/w/[share_code]`.

---

## 3. Filter & Solo "Pick for Me"

1. User opens `/w/[share_code]` (or switches to **Eat** / **Trip** mode).
2. User taps **"Just Me"** (filters out group RSVP constraints, targets only the active `memberId`).
3. User applies any combination of the **5 core filters**:
   - **Who's coming:** *"Just Me"* (ignores other members' RSVPs and visit history).
   - **Budget:** select max tier (`₱`–`₱₱₱₱`).
   - **Cuisine / Category:** multi-select **include** and **exclude** tags.
   - **Distance:** pick starting pin (current anchor or Leaflet pin) and radius (`< 3 km`, `< 10 km`, `< 30 km`, etc.) computed via Haversine formula.
   - **Haven't visited yet:** toggle **"New to me"** (excludes places where `place_visits` exists for `memberId`).
4. Filtered place cards update instantly in the list.
5. User taps **Pick for Me** (randomizer/spinner).
6. App spins through the filtered pool and lands on one spot, showing name, budget, distance, tags, and a link to open its `maps_url` / `source_url`.
7. User can tap **Spin Again** or **Let's Go** (optionally creates a quick solo outing or opens **Mark Visited** after the trip).

---

## 4. Group Outing: RSVP, Live Vote & Mark Visited

1. A member taps **+ New Outing**, enters a title (e.g., *"Friday Dinner"*), picks mode (**Eat** / **Trip**), sets the meetup **Anchor pin** (`anchor_label`, `anchor_lat`, `anchor_lng`), optional `planned_date`, and `max_votes_per_member` (default `3`).
2. Client calls `POST /api/workspaces/[share_code]/outings`; server inserts the `outings` row (`status = 'open'`) and broadcasts the update on `workspace:<share_code>`.
3. **RSVP:** Each member opens the outing and taps `Going`, `Maybe`, or `Out`, optionally setting their `max_budget_tier` and `dietary_note` (`PUT /api/workspaces/[share_code]/outings/[id]/rsvp`).
4. **Filter for the group:** Members tap the smart filters:
   - **Who's coming:** automatically targets everyone marked `going`.
   - **Budget:** caps at the lowest `max_budget_tier` among `going` members (or manual override).
   - **Cuisine / Category & Distance:** Haversine distance from the outing's anchor pin.
   - **Haven't visited yet:** toggle **"New to everyone coming"** (excludes any place visited by at least one `going` member).
5. **Live Vote:** Members tap **Upvote** (`up`, up to `max_votes_per_member`) or **Veto** (`veto`) on candidate places (`POST /api/workspaces/[share_code]/outings/[id]/votes`). The Route Handler broadcasts vote updates on `workspace:<share_code>` so counts update live for everyone.
6. **Decide Winner:**
   - If there is a clear top place, a member taps **Lock Winner**.
   - If tied (or still indecisive), a member taps **Tie-Breaker Spin** over the tied/shortlisted places.
   - Server updates `outings` with `winner_place_id` and `status = 'locked'`.
7. **Mark Visited:** After the outing, any member taps **Mark Visited** on the winning place (with optional `rating` `1–5`). Server upserts into `place_visits` for the selected attendee(s) (or the tapping member) and can mark the outing `status = 'done'`.
