# Shared Eat & Trip Board - the pipeline

The flow in one line: spec the unified Eat/Trip board, sketch the mobile-first screens, build the Next.js + Supabase MVP by milestone, and verify live before shipping.

| Stage | Job |
|---|---|
| [01_spec](stages/01_spec/CONTEXT.md) | lock user flows, MVP scope, and SQL schema |
| [02_ux-wireframes](stages/02_ux-wireframes/CONTEXT.md) | map screens, filter/vote UX, and components |
| [03_mvp-build](stages/03_mvp-build/CONTEXT.md) | implement M1–M4 in `app/` step by step |
| [04_verify](stages/04_verify/CONTEXT.md) | run lint, typecheck, flow checks, and deploy check |

Each stage's own `CONTEXT.md` holds its exact inputs, outputs, and check.

- **Factory (stable across stages):** `_shared/` ([product-vision.md](_shared/product-vision.md), [architecture.md](_shared/architecture.md), [data-model.md](_shared/data-model.md), [ui-conventions.md](_shared/ui-conventions.md))
- **Product (new outputs):** each stage's `output/` folder, plus working code in [app/](app/CONTEXT.md)

Status is whatever exists on disk: a stage is complete when its `output/` holds its named artifacts and any `check.md` there starts with `pass`. A `.gitkeep` placeholder does not count.
