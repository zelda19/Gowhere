export function isHttpUrl(value: unknown): value is string {
  if (typeof value !== "string") return false;
  try {
    const { protocol } = new URL(value);
    return protocol === "http:" || protocol === "https:";
  } catch {
    return false;
  }
}

export const placeUrlFields = ["image_url", "maps_url", "source_url"] as const;

export function validatePlaceFields(body: Record<string, unknown>): string | null {
  for (const field of placeUrlFields) {
    const value = body[field];
    if (value == null || (typeof value === "string" && !value.trim())) continue;
    if (!isHttpUrl(value)) return `${field} must be an HTTP or HTTPS URL.`;
  }

  for (const [field, limit] of [["lat", 90], ["lng", 180]] as const) {
    const value = body[field];
    if (value == null) continue;
    if (typeof value !== "number" || !Number.isFinite(value) || Math.abs(value) > limit) {
      return `${field} must be a number between ${-limit} and ${limit}.`;
    }
  }
  if (body.address != null && typeof body.address !== "string") {
    return "address must be text.";
  }
  return null;
}
