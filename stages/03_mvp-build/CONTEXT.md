# 03_mvp-build - implement M1 to M4 in app/

One job: build the Next.js + Tailwind + Supabase application inside `app/` one milestone at a time, tracking progress in `output/milestone-checklist.md`.

## Inputs
- Working (this run): `../01_spec/output/schema.sql`
- Working (this run): `../02_ux-wireframes/output/screens.md`
- Reference (every run): `../../_shared/architecture.md`
- Reference (every run): `../../_shared/data-model.md`
- Reference (every run): `../../app/CONTEXT.md`

Do NOT load: `01_spec/output/user-flows.md` unless a screen detail is ambiguous, or `04_verify/`.

## Process
1. If `schema.sql` or `screens.md` is missing or empty, stop and say which.
2. Execute milestones in order inside `app/`:
   - **M1:** Scaffold Next.js + Tailwind + Supabase client, workspace create/join (no login), Eat/Trip board, add/list places.
   - **M2:** Smart filters (budget, cuisine/category, distance from anchor pin via Leaflet/Haversine, "New to me" / "New to everyone coming" visit log) + solo **"Pick for Me"** spinner.
   - **M3:** Outing RSVP (`Going`/`Maybe`/`Out`), live voting via Supabase Realtime, tie-breaker spin, lock winner & mark visited.
   - **M4:** Google Maps link coordinate parser, mobile PWA polish, environment/deployment readiness.
3. Update `app/CONTEXT.md` whenever routes or major modules are added, and record milestone status in `output/milestone-checklist.md`.

## Outputs
- Working application code -> `../../app/`
- `milestone-checklist.md` -> `output/`

## Check
After each milestone (M1–M4), run typecheck/lint inside `app/` and verify the live flow in a browser with Ame before starting the next milestone.
