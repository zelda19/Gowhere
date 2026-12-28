# UX Wireframes & Component Spec

Mobile-first (`<744px`) screens, Airbnb design-token mappings, interaction flows, and React/Next.js component architecture for the **Shared Eat & Trip Board** (`02_ux-wireframes`). Ready for `03_mvp-build`.

---

## 1. Design Token & Component Mapping

Tokens follow `_shared/DESIGN.md` strictly.

- **Single shadow tier:** `rgba(0,0,0,0.02) 0 0 0 1px, rgba(0,0,0,0.04) 0 2px 6px, rgba(0,0,0,0.1) 0 4px 8px` — used **only** on the search pill, card hover, floating badges, and dropdowns/sheets/modals.
- **Modal scrim:** `#000000` at 50% opacity.
- **Typography:** `'Airbnb Cereal VF', Circular, Inter, -apple-system, system-ui, Roboto, sans-serif` (weights 400–700; display 22–28px).
- **Breakpoints:** Mobile `<744px` · Tablet `744–1128px` · Desktop `1128–1440px` (max width `1280px` / `1440px`).

| Airbnb Primitive | App Component | Colors / Fill / Border | Radius | Shadow / Notes |
| --- | --- | --- | --- | --- |
| **Top Nav + Product Tabs** (`80px` desktop, compact mobile) | `BoardHeader` (`Eat \| Trip` segmented tabs + member chip + Share link) | `#ffffff` canvas, `1px` bottom `#dddddd`, active `#222222` + `2px` underline, inactive `#6a6a6a` | `0px` underline, `9999px` member chip | Flat (no shadow). Tabs switch `board_mode` in place. |
| **Search Bar Pill + 48px Rausch Orb** | `FilterSearchPill` (`Who's coming \| Budget \| Distance` + **Pick for Me** orb) | `#ffffff` fill, `1px` `#dddddd` dividers, `#222222` ink; orb `#ff385c` (`#e00b41` active, `#ffd1da` disabled), `#ffffff` icon | `9999px` pill & orb | **Shadow tier** on pill at rest. Orb is `48×48px` (`Pick for Me`). |
| **Category Strip** | `TagCategoryStrip` (Cuisine/Vibe include/exclude chips + **"New to me" / "New to everyone coming"** toggle) | `#ffffff` canvas, chip `#f7f7f7` soft surface or `#222222` active fill (`#ffffff` text), exclude `#c13515` tint | `9999px` chips | Flat, horizontal scroll with hidden scrollbar. |
| **Property Card + Guest-Favorite Pill** | `PlaceCard` (photo or `#f7f7f7` fallback, unvisited badge, heart upvote/veto button, budget `₱–₱₱₱₱`, Haversine km, tags, **Mark Visited**) | `#ffffff` surface, `#f7f7f7` image fallback, `#222222` title/rating, `#6a6a6a` meta, heart `#ff385c` when upvoted | `14px` card & photo, `9999px` badge & heart | Flat at rest; **shadow tier** on floating unvisited pill & hover. |
| **Reservation Card** | `OutingBar` (sticky bottom bar `<744px`, sticky right rail `≥1128px`) | `#ffffff` surface, `1px` `#dddddd` border, primary CTA `#ff385c` (`#e00b41` active) | `14px` desktop card, `0px` top-bordered bar mobile | **Shadow tier** on desktop rail & mobile sticky bar. |
| **Primary / Secondary Buttons & Inputs** | `Button`, `TextInput` | Primary `#ff385c`/`#ffffff`, secondary `#ffffff` + `1px` `#222222` border; input `#ffffff` + `1px` `#dddddd` (`2px` `#222222` focus) | `8px` | Flat. Primary buttons `48px` min height; inputs `56px` height. |
| **Modal / Drawer / Sheet** | `MemberPickerSheet`, `PlaceFormModal`, `OutingPollDrawer`, `SpinnerModal` | `#ffffff` surface over `#000000/50` scrim | `20px` top sheet / `14px` modal | **Shadow tier**. |

---

## 2. Wireframes (Mobile `<744px` Primary + Desktop Note)

### 2.1 `/` Home — Create Board & Recent Boards

```text
+-----------------------------------+
|  Eat & Trip                       |  <- #ffffff, 1px #dddddd bottom
+-----------------------------------+
|                                   |
|  Where are we going?              |  <- 28px/700 #222222
|  Save spots, filter fast, pick    |  <- 14px #6a6a6a
|  solo or vote live. No login.     |
|                                   |
|  +-----------------------------+  |
|  | Create a board              |  |  <- #ffffff, 1px #dddddd, 14px
|  | Board name                  |  |
|  | [ e.g. Barkada / Solo List ]|  |  <- 8px radius, 56px height
|  | Your name                   |  |
|  | [ e.g. Ame                 ]|  |  <- 8px radius, 56px height
|  | [      Create Board      ]  |  |  <- #ff385c, 8px, 48px height
|  +-----------------------------+  |
|                                   |
|  Recent boards (this device)      |  <- 16px/600 #222222
|  +-----------------------------+  |
|  | Barkada          -> open    |  |  <- from localStorage
|  | /w/friday-crew-7k2m  • Ame  |  |
|  +-----------------------------+  |
|  | Ame's Solo List  -> open    |  |
|  | /w/solo-eats-3x9p    • Ame  |  |
|  +-----------------------------+  |
+-----------------------------------+
```
- **Desktop (`1128–1440px`):** Centered max-width `1280px`; 2-column split with Create Board card on the left and Recent Boards list on the right.
- **Empty state (no recent boards):** Show a subtle `#f7f7f7` hint card: *"Boards you create or open appear here automatically."*

---

### 2.2 `/w/[share_code]` Workspace Board

```text
+-----------------------------------+
|  [Eat] |  Trip     [Ame v] [Share]|  <- Top Nav: Eat/Trip + chip + copy
+-----------------------------------+
|  +-----------------------------+  |
|  | Just Me | ₱₱ | <10km | (*) |  |  <- 9999px Search Pill + 48px
|  +-----------------------------+  |     #ff385c "Pick for Me" orb (*)
|                                   |
|  [New to me] [ramen] [cafe] [+ ]  |  <- Category Strip (horizontal)
|  (tap: include, long/2nd: excl)   |     chip toggle #222222 / #c13515
|                                   |
|  +-----------------------------+  |
|  | +-------------------------+ |  |  <- 14px Place Card
|  | | [New to you]      ( ♡ ) | |  |  <- floating pill + heart vote
|  | |   #f7f7f7 fallback or   | |  |     (if image_url is null, show
|  | |      place image        | |  |      clean icon + place initial)
|  | +-------------------------+ |  |
|  | Ramen Nagi              ₱₱  |  |  <- 16px/600 #222222 + budget
|  | 2.4 km away • ramen, broth  |  |  <- 14px #6a6a6a
|  | [Mark visited]    2 upvotes |  |  <- 1-tap visit + live count
|  +-----------------------------+  |
|                                   |
|  +-----------------------------+  |
|  | (+ Add)   Outing: Fri  [Open]|  |  <- Sticky bottom Outing Bar
|  +-----------------------------+  |     (or "No outing • + New")
+-----------------------------------+
```
- **Tablet (`744–1128px`):** Place Card grid becomes **2-up**; `OutingBar` remains sticky bottom or compact right rail.
- **Desktop (`1128–1440px`):** Full `80px` top nav with centered `Eat | Trip` tabs, full-width Search Pill (`Who's coming | Budget | Distance | Pick for Me orb`), **4-up** Place Card grid (or **3-up** when Outing right rail is visible).
- **Empty board state:** `#f7f7f7` rounded card: *"No spots yet in Eat mode."* + primary `#ff385c` **+ Add Place** button.
- **0 filtered matches state:** *"No spots match these filters."* + secondary **Clear filters** button (and `#ff385c` orb disabled to `#ffd1da`).
- **Nullable `image_url`:** Renders a clean `#f7f7f7` plate (`14px` radius, `aspect-[4/3]`) with a subtle muted category icon (utensils for `eat`, compass for `trip`) so cards stay aligned with zero broken-image icons.

---

### 2.3 Member Picker Sheet ("Who are you?")

Shown automatically on first visit to `/w/[share_code]` when `localStorage` has no `{ workspaceId, memberId }` for this workspace, or when tapping the member chip in `BoardHeader`.

```text
+-----------------------------------+
|  ( dimmed board behind #000/50 )  |
|                                   |
|  +-----------------------------+  |
|  |           -----             |  |  <- drag handle
|  | Who are you?            [x] |  |  <- 20px/600 #222222
|  | Tap your name or join.      |  |  <- 14px #6a6a6a
|  |                             |  |
|  | [ (A) Ame ]  [ (J) Jay ]    |  |  <- existing member chips
|  | [ (M) Mia ]                 |  |     (9999px, #f7f7f7 fill)
|  |                             |  |
|  | --- or new here? ---        |  |
|  | [ Enter your name         ] |  |  <- 8px, 56px height
|  | [         Join Board      ] |  |  <- #ff385c, 8px, 48px
|  +-----------------------------+  |
+-----------------------------------+
```
- **Returning member:** Skips this sheet completely; auto-selects from `localStorage`.
- **New member:** Enters name -> `POST /api/workspaces/[share_code]/members` -> saves to `localStorage` -> sheet closes immediately.
- **Duplicate name error:** Inline `#c13515` message under input (*"That name is already taken—tap your chip above."*).

---

### 2.4 Add / Edit Place Modal

```text
+-----------------------------------+
|  [x]       Add a place            |  <- modal header, 1px #dddddd
+-----------------------------------+
|  Mode:  [ Eat ]   [ Trip ]        |  <- segmented toggle
|                                   |
|  Place name *                     |
|  [ e.g. Mendokoro Ramenba       ] |  <- 8px, 56px
|                                   |
|  Budget tier *        Est. PHP    |
|  [₱] [₱₱] [₱₱₱] [₱₱₱₱] [  450 ]  |  <- pills + optional integer
|                                   |
|  Tags (cuisine / vibe)            |
|  [ramen] [solo] [late-night] [+]  |  <- chip selector + custom
|                                   |
|  Location (pick one)              |
|  [Paste Maps URL] [Search] [Pin]  |  <- 3 zero-billing tabs:
|  [ https://maps.google.com/@... ] |     Google Maps @lat,lng /
|  [  Leaflet OSM preview map    ]  |     Nominatim / Leaflet pin
|  Pin: 14.5547, 121.0244           |
|                                   |
|  Photo URL (optional)             |
|  [ https://...                  ] |  <- maps to places.image_url
|  Source URL (optional)            |
|  [ TikTok / IG / blog link      ] |
|  Notes (optional)                 |
|  [ Order the shoyu, parking...  ] |
|                                   |
|  [          Save Place         ]  |  <- #ff385c, 8px, 48px
+-----------------------------------+
```
- **Desktop (`1128–1440px`):** Centered modal (`max-w-[560px]`, `14px` radius, shadow tier) over `#000000/50` scrim.

---

### 2.5 Outing Poll Drawer (RSVP + Live Vote + Mark Visited)

Opens from the sticky **Outing Bar** (or renders as the sticky right rail on desktop when an outing is active).

```text
+-----------------------------------+
|  Friday Dinner          [open] [x]|  <- title + status pill
|  Anchor: SM North • Oct 25        |  <- 14px #6a6a6a
+-----------------------------------+
|  Your RSVP                        |
|  [ Going ]  [ Maybe ]  [ Out ]    |  <- active #222222 / #f7f7f7
|  Max budget: [₱] [₱₱] [₱₱₱] [₱₱₱₱]|  <- optional max_budget_tier
|  Dietary note: [ no shellfish   ] |  <- optional dietary_note
|                                   |
|  Coming (2): Ame, Jay             |  <- drives "New to everyone"
|  Votes left: 2 / 3                |  <- max_votes_per_member
|                                   |
|  Live Tally                       |
|  1. Ramen Nagi        2 up  [Lock]|  <- realtime via Broadcast
|  2. Yabu              2 up  [Lock]|
|  3. Samgyup House     0 up  1 veto|
|                                   |
|  [     Tie-Breaker Spin (2)    ]  |  <- #ff385c, opens SpinnerModal
|  [   Mark Winner Visited (★)   ]  |  <- optional 1–5 rating picker
+-----------------------------------+
```
- **Locked / Done state:** Shows the winning place card banner at the top with a `1–5` star rating selector (ink `#222222` stars) and **Mark Visited** button.
- **No outing state:** Inline empty state with **+ New Outing** (title, mode, anchor pin, planned date, `max_votes_per_member` default `3`).

---

### 2.6 Pick for Me / Tie-Breaker Spinner Modal

```text
+-----------------------------------+
|                               [x] |
|        Your pick is...            |  <- 14px #6a6a6a
|                                   |
|  +-----------------------------+  |
|  |   [ #f7f7f7 or image_url ]  |  |  <- 14px winner spotlight
|  |   Ramen Nagi            ₱₱  |  |  <- 22px/500 #222222
|  |   2.4 km • ramen, broth     |  |  <- 14px #6a6a6a
|  +-----------------------------+  |
|                                   |
|  [          Let's Go!          ]  |  <- #ff385c, 8px, 48px
|  [   Open Maps   ] [ Spin Again ] |  <- secondary #ffffff buttons
+-----------------------------------+
```
- **Tie-breaker mode:** Header changes to *"Tie-breaker winner (from 2 tied spots)"*; **Let's Go!** locks `winner_place_id` on the active outing (`status = 'locked'`).
- **Solo mode:** **Let's Go!** saves the pick locally (and offers a 1-tap **Mark Visited** shortcut after).

---

## 3. Tap-Count Audit (Indecisive UX Proof)

### Solo Indecisive Pick — **≤ 3 taps**
1. **Tap 1:** Open bookmarked `/w/[share_code]` (returning device auto-selects member from `localStorage`).
2. **Tap 2:** Tap a quick filter chip (e.g., **New to me** or **₱₱** — defaults to **Just Me** when no outing is open).
3. **Tap 3:** Tap the `48px` **Pick for Me** Rausch orb -> SpinnerModal lands on a winner immediately.
*(Result: **3 taps** total from opening the link to a decided spot; **1 tap** if using the default unfiltered pool.)*

### Friend Joining via Shared Link — **≤ 2 taps**
1. **Tap 1:** Open `/w/[share_code]` from group chat -> Member Picker Sheet appears over the board.
2. **Tap 2:** Tap an existing member chip (e.g., **Jay**) -> saved to `localStorage`, sheet closes, ready to vote. *(New members: type name + tap **Join Board** = 1 input + 1 tap.)*

---

## 4. Component Tree & Next.js Route Map

```text
app/
├── layout.tsx                        # Server: root HTML, font stack, PWA metadata
├── page.tsx                          # Server wrapper -> HomeClient
│   └── HomeClient ('use client')     # Create Board form + localStorage recent boards
└── w/
    └── [share_code]/
        └── page.tsx                  # Server: loads initial workspace payload (or 404)
            └── WorkspaceShell ('use client')   # Holds filters, active mode, localStorage member,
                │                               # and Supabase Realtime Broadcast listener
                ├── BoardHeader                 # Eat|Trip tabs, member chip, Share link
                ├── FilterSearchPill            # Who's coming | Budget | Distance + Pick for Me orb
                ├── TagCategoryStrip            # Include/exclude tags + New to me/everyone toggle
                ├── PlaceCardGrid               # Responsive 1/2/3/4-up grid + empty/0-match states
                │   └── PlaceCard               # 14px card, #f7f7f7 fallback, badge, heart, visit
                ├── OutingBar                   # Sticky bottom bar (<744px) / right rail (desktop)
                ├── MemberPickerSheet           # Existing chips + new member input
                ├── PlaceFormModal              # Add/Edit place + 3 location inputs (Maps/Nominatim/Leaflet)
                ├── OutingPollDrawer            # RSVP, live tally, Tie-Breaker Spin, Lock, Mark Visited
                └── SpinnerModal                # Solo Pick for Me & Group Tie-Breaker spotlight
```

### API Route Handlers (Server-Mediated Writes)
- `POST /api/workspaces` — create workspace + first member
- `POST /api/workspaces/[share_code]/members` — join workspace (enforces case-insensitive unique name)
- `POST /api/workspaces/[share_code]/places` — add place (emits Broadcast on `workspace:<share_code>`)
- `PATCH /api/workspaces/[share_code]/places/[id]` — edit place
- `POST /api/workspaces/[share_code]/places/[id]/visit` — upsert `place_visits` (with optional `1–5` rating)
- `POST /api/workspaces/[share_code]/outings` — create outing
- `PUT /api/workspaces/[share_code]/outings/[id]/rsvp` — upsert RSVP (`going`/`maybe`/`out`)
- `POST /api/workspaces/[share_code]/outings/[id]/votes` — upvote/veto (enforces `max_votes_per_member`)
- `PATCH /api/workspaces/[share_code]/outings/[id]` — lock winner / mark done

### State Boundaries
- **Server state (Postgres via Route Handlers + Broadcast sync):** `workspace`, `members`, `places`, `place_visits`, `outings`, `rsvps`, `votes`.
- **Client persistent (`localStorage`):** `{ workspaceId, memberId }`, plus list of recent `{ shareCode, name, memberName }` for `/`.
- **Client ephemeral (React state):** `boardMode` (`'eat' | 'trip'`), active filters (`who`, `maxBudget`, `includeTags`, `excludeTags`, `radiusKm`, `unvisitedOnly`), open modal/drawer, spinner winner.
