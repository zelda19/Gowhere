---
title: UI Conventions
description: Mobile-first, low-friction design rules for indecisive solo users and live group voting
---

# UI Conventions

## Design Principles
1. **Zero-wall entry:** Opening `/w/[share_code]` shows the board immediately. Joining is a single inline bar or bottom sheet ("Pick your name or add yourself")—never a multi-step signup wizard.
2. **Mobile-first:** Most group food/trip decisions happen on phones in a chat thread. Primary actions (filter chips, vote button, "Decide for Me" spinner, "Add Place") must be comfortable for one-thumb use.
3. **One switch between Eat and Trip:** A prominent segmented toggle (`Eat` | `Trip`) switches the board mode and updates tag presets without leaving the workspace.
4. **Indecisive-friendly defaults:**
   - Filters are fast, tappable chips (Budget `₱–₱₱₱₱`, Distance `< 3km / < 10km / < 30km`, **Unvisited only**, Cuisine/Vibe tags).
   - A sticky **"Pick for Me"** (solo / tie-breaker) button randomly selects from whatever matches the *currently active filters*—with an option to re-roll.
5. **Clear visit badges:** Every place card clearly shows whether it's **"New to you"** or **"Visited by X of Y going"**, with a 1-tap toggle to mark visited.
6. **Live voting clarity:** Show vote counts, who voted, and remaining votes (`2/3 left`) directly on cards when an outing is open.
