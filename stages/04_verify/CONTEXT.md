# 04_verify - verify build, flows, and launch readiness

One job: run deterministic quality checks and live end-to-end tests against `app/` before calling the MVP done.

## Inputs
- Working (this run): `../03_mvp-build/output/milestone-checklist.md`
- Reference (every run): `../../_shared/product-vision.md`
- Reference (every run): `../../app/CONTEXT.md`

Do NOT load: `01_spec/` or `02_ux-wireframes/` unless a test uncovers a spec mismatch.

## Process
1. If `milestone-checklist.md` is missing or incomplete, stop and say which milestone is unfinished.
2. Run lint, TypeScript typecheck, and production build inside `app/`.
3. Verify live flows in two browser sessions (simulating 2 friends with no login): create workspace, join via link, add Eat & Trip places, filter by budget/cuisine/distance/unvisited, RSVP, vote live, tie-break, mark visited.
4. Confirm secrets stay server-side (`SUPABASE_SERVICE_ROLE_KEY` never bundled to client) and write `check.md` (first line `pass` or `fail: <reason>`).

## Outputs
- `check.md` -> `output/`
- `launch-notes.md` -> `output/`

## Check
Automated lint/typecheck/build succeed AND two-session live verification passes; `output/check.md` starts with `pass` and Ame signs off.
