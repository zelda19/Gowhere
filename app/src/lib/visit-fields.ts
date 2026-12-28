import { isHttpUrl } from "./place-fields";
import type { VisitDetails, VisitDish } from "./types";

export const VISIT_COLUMNS = "place_id, member_id, visited_at, rating, review_note, dishes, photo_url";

export function parseVisitDetails(body: Record<string, unknown>): Partial<VisitDetails> | string {
  const details: Partial<VisitDetails> = {};
  const { review_note: note, photo_url: photo, dishes } = body;
  if (note !== undefined) {
    if (note !== null && (typeof note !== "string" || note.length > 500)) return "Review note must be at most 500 characters.";
    details.review_note = note?.trim() || null;
  }
  if (photo !== undefined) {
    if (photo !== null && !isHttpUrl(photo)) return "Photo URL must use HTTP or HTTPS.";
    details.photo_url = photo?.trim() ?? null;
  }
  if (dishes !== undefined) {
    if (!Array.isArray(dishes) || dishes.length > 15) return "Add at most 15 dishes.";
    const clean: VisitDish[] = [];
    for (const dish of dishes) {
      const name = typeof dish?.name === "string" ? dish.name.trim() : "";
      const verdict: unknown = dish?.verdict;
      if (!name || name.length > 60 || (verdict !== "loved" && verdict !== "liked" && verdict !== "skip")) {
        return "Each dish needs a name (1–60 characters) and a Loved, Liked, or Skip verdict.";
      }
      clean.push({ name, verdict });
    }
    details.dishes = clean;
  }
  return details;
}
