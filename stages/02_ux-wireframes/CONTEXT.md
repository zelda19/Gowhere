# 02_ux-wireframes - design mobile-first screens and components

One job: map every user flow from `01_spec` into concrete screens, filter interactions, and React component boundaries.

## Inputs
- Working (this run): `../01_spec/output/mvp-scope.md`
- Working (this run): `../01_spec/output/user-flows.md`
- Reference (every run): `../../_shared/ui-conventions.md`

Do NOT load: `schema.sql`, `architecture.md`, or `app/` source.

## Process
1. If `mvp-scope.md` or `user-flows.md` is missing or empty, stop and say which.
2. Sketch ASCII/structured wireframes for each route: Home (Create/Open), Workspace Board (`Eat` / `Trip` switch + Filter bar + Place cards + "Pick for Me"), Add/Edit Place modal (with map pin / Google Maps link paste), and Outing Poll drawer (RSVP + live vote tally + tie-breaker).
3. List the component tree and Next.js routes (`/` and `/w/[share_code]`) so `03_mvp-build` can build directly from it.

## Outputs
- `screens.md` -> `output/`

## Check
Ame reviews `screens.md` and confirms the mobile layout feels fast for an indecisive person (<= 3 taps to filter and pick) and effortless for friends joining via link.
