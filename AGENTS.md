# Shared Eat & Trip Board

An ICM workspace for designing, building, and verifying a no-login shared "What Should We Eat?" and Group Trip Board app (works for solo indecisive outings and group hangouts).

## Where things live

| Folder | What it holds |
|---|---|
| `stages/` | the 4-stage build pipeline, in execution order |
| `_shared/` | factory: product vision, stack, data model, and UI rules |
| `_templates/` | blank starters for new stages and feature specs |
| `_tools/` | stdlib Python scripts; `links.py` checks every link and input path |
| `app/` | the Next.js + Tailwind + Supabase application source code |

## Route by what just happened

| If | Go to | Then stop at |
|---|---|---|
| starting the project or reviewing scope | [01_spec](stages/01_spec/CONTEXT.md) | Ame approves the spec & SQL draft |
| `01_spec` passed its check | [02_ux-wireframes](stages/02_ux-wireframes/CONTEXT.md) | Ame approves screen flows & components |
| `02_ux-wireframes` passed its check | [03_mvp-build](stages/03_mvp-build/CONTEXT.md) | each milestone check in `app/` |
| `03_mvp-build` passed its check | [04_verify](stages/04_verify/CONTEXT.md) | `check.md` reports `pass` |
| looking up the codebase layout | [app](app/CONTEXT.md) | the file you need |
| asked for status | scan `stages/*/output/` and any `check.md` | report what exists |

## The one rule

Nothing moves to the next stage until the current stage's check passes.
