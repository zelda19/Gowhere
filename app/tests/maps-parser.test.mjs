import assert from "node:assert/strict";
import test from "node:test";
import { isShortMapsUrl, parseGoogleMapsCoords } from "../src/lib/maps-parser.ts";

const base = "https://www.google.com/maps";
const pin = { lat: -14.5, lng: 121 };

test("place pin takes precedence over viewport and query", () => {
  assert.deepEqual(parseGoogleMapsCoords(`${base}/place/Cafe/@1,2,17z/data=!3d-14.5!4d121!16sfoo?q=3,4`), pin);
});

test("viewport and encoded query coordinates", () => {
  assert.deepEqual(parseGoogleMapsCoords(`${base}/@-14.5,121,15z`), pin);
  for (const key of ["q", "query", "ll", "destination"]) {
    assert.deepEqual(parseGoogleMapsCoords(`https://maps.google.com/?${key}=-14.5%2C121`), pin);
  }
  assert.deepEqual(parseGoogleMapsCoords(`${base}?q=90,-180`), { lat: 90, lng: -180 });
});

test("invalid coordinates, schemes and unrelated hosts are ignored", () => {
  for (const url of [`${base}?q=91,0`, `${base}/@0,-181`, `${base}/!3d1!4d2x`, `${base}?q=1,`,
    "https://google.com.example.org/maps?q=1,2", "javascript:alert(1)", "not a URL"]) {
    assert.equal(parseGoogleMapsCoords(url), null);
  }
});

test("short links are identified without resolving them", () => {
  for (const url of ["https://maps.app.goo.gl/abc?q=1,2", "https://goo.gl/maps/abc"]) {
    assert.equal(isShortMapsUrl(url), true);
    assert.equal(parseGoogleMapsCoords(url), null);
  }
  assert.equal(isShortMapsUrl("https://goo.gl/other"), false);
});
