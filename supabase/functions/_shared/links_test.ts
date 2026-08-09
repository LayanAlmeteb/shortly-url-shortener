import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import { normalizedDestination } from "./links.ts";

for (
  const destination of [
    "https://tryshortly.pro/AbCdEf123456",
    "https://url-shortener-26efe.web.app/AbCdEf123456",
    "https://url-shortener-26efe.firebaseapp.com/AbCdEf123456",
    "https://buvewplxpkbskdtfesns.supabase.co/functions/v1/resolve/AbCdEf123456",
  ]
) {
  Deno.test(`rejects Shortly self-shortening destination ${destination}`, () => {
    assertThrows(() => normalizedDestination(destination));
  });
}

Deno.test("allows a normal external HTTPS destination", () => {
  assertEquals(
    normalizedDestination("https://example.com/a/normal/path"),
    "https://example.com/a/normal/path",
  );
});

for (
  const destination of [
    "https://user:password@example.com/private",
    "http://localhost/internal",
    "http://10.0.0.1/internal",
    "http://[2001:db8::1]/internal",
    "https://example.com:8443/non-standard-port",
    "ftp://example.com/file",
    "https://example.com./trailing-dot",
  ]
) {
  Deno.test(`creation policy rejects destination ${destination}`, () => {
    assertThrows(() => normalizedDestination(destination));
  });
}

for (
  const [destination, normalized] of [
    ["http://example.com", "http://example.com/"],
    [
      "https://example.com/path?query=value#fragment",
      "https://example.com/path?query=value#fragment",
    ],
    [
      "https://example.com:443/standard-port",
      "https://example.com/standard-port",
    ],
  ]
) {
  Deno.test(`creation policy accepts destination ${destination}`, () => {
    assertEquals(normalizedDestination(destination), normalized);
  });
}
