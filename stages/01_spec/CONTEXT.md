# 01_spec - lock MVP scope and schema

One job: turn the product vision and data model into concrete user flows, MVP boundaries, and a ready-to-run Supabase SQL schema.

## Inputs
- Reference (every run): `../../_shared/product-vision.md`
- Reference (every run): `../../_shared/architecture.md`
- Reference (every run): `../../_shared/data-model.md`

Do NOT load: UI conventions, later stage folders, or `app/` code.

## Process
1. If any reference input is missing or empty, stop and say which.
2. Write `mvp-scope.md`: exact Must-Have vs. Defer list across Eat mode, Trip mode, Solo indecisive mode, and Group hangout mode.
3. Write `user-flows.md`: step-by-step flows for (a) create/join workspace without login, (b) add place with budget/tags/location, (c) filter & solo "Pick for Me", (d) group outing RSVP + live vote + mark visited.
4. Write `schema.sql`: Supabase PostgreSQL DDL with indexes, constraints, and safe RLS defaults (server-mediated writes).

## Outputs
- `mvp-scope.md` -> `output/`
- `user-flows.md` -> `output/`
- `schema.sql` -> `output/`

## Check
Ame reads `mvp-scope.md`, `user-flows.md`, and `schema.sql` and confirms every required feature (who's coming, budget, cuisine/category, distance, haven't visited yet, solo indecisive pick, no login) is covered with no extra bloat before moving to `02_ux-wireframes`.
