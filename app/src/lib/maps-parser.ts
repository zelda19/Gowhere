function httpUrl(raw: string) {
  try {
    const url = new URL(raw);
    return /^https?:$/.test(url.protocol) ? url : null;
  } catch {
    return null;
  }
}

export function isShortMapsUrl(rawUrl: string): boolean {
  const url = httpUrl(rawUrl);
  return url?.hostname === "maps.app.goo.gl" ||
    (url?.hostname === "goo.gl" && /^\/maps(?:\/|$)/.test(url.pathname));
}

function coords(match: RegExpMatchArray) {
  const lat = Number(match[1]);
  const lng = Number(match[2]);
  return Number.isFinite(lat) && Math.abs(lat) <= 90 && Number.isFinite(lng) && Math.abs(lng) <= 180
    ? { lat, lng } : null;
}

export function parseGoogleMapsCoords(rawUrl: string): { lat: number; lng: number } | null {
  const url = httpUrl(rawUrl);
  if (!url || !/^(?:(?:www|maps)\.)?google\.(?:com|[a-z]{2}|(?:com|co)\.[a-z]{2})$/.test(url.hostname)) return null;
  if (!url.hostname.startsWith("maps.") && !/^\/maps(?:\/|$)/.test(url.pathname)) return null;

  let path: string;
  try {
    path = decodeURIComponent(url.pathname);
  } catch {
    return null;
  }
  const data = url.searchParams.get("data") ?? "";
  const exactMatches = [...`${path}/${data}`.matchAll(/!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)(?=[!/]|$)/g)];
  if (exactMatches.length > 0) return coords(exactMatches[exactMatches.length - 1]);
  for (const key of ["destination", "query", "q", "ll"]) {
    const pair = url.searchParams.get(key)?.trim().match(/^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/);
    if (pair) return coords(pair);
  }
  const viewport = path.match(/\/@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)(?=[,/]|$)/);
  return viewport ? coords(viewport) : null;
}
