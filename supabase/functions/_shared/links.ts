import { ClientError } from "./http.ts";

const blockedHost = /^(localhost|.*\.localhost|.*\.local|.*\.internal|::1)$/i;
const shortlyPublicHosts = new Set([
  "tryshortly.pro",
  "url-shortener-26efe.web.app",
  "url-shortener-26efe.firebaseapp.com",
  "buvewplxpkbskdtfesns.supabase.co",
]);

export function normalizedDestination(value: unknown): string {
  if (typeof value !== "string") throw new ClientError("A URL is required.");
  const input = value.trim();
  if (
    input.length < 10 || input.length > 8192 ||
    /[\u0000-\u001f\u007f]/.test(input)
  ) {
    throw new ClientError("Enter a valid public URL.");
  }
  let url: URL;
  try {
    url = new URL(input);
  } catch {
    throw new ClientError(
      "Enter a valid URL beginning with http:// or https://.",
    );
  }
  if (
    !["http:", "https:"].includes(url.protocol) || url.username || url.password
  ) {
    throw new ClientError(
      "Only public HTTP and HTTPS URLs without credentials are allowed.",
    );
  }
  if (url.port && url.port !== "80" && url.port !== "443") {
    throw new ClientError("Non-standard URL ports are not allowed.");
  }
  const host = url.hostname.toLowerCase();
  if (shortlyPublicHosts.has(host)) {
    throw new ClientError("Shortly links cannot be used as destinations.");
  }
  if (
    blockedHost.test(host) || isPrivateIpv4(host) || host.startsWith("[") ||
    host.endsWith(".")
  ) {
    throw new ClientError(
      "Local and private network addresses are not allowed.",
    );
  }
  return url.toString();
}

function isPrivateIpv4(host: string): boolean {
  const parts = host.split(".");
  if (parts.length !== 4 || parts.some((part) => !/^\d{1,3}$/.test(part))) {
    return false;
  }
  const octets = parts.map(Number);
  if (octets.some((part) => part > 255)) return true;
  const [a, b] = octets;
  return a === 0 || a === 10 || a === 127 || a >= 224 ||
    (a === 169 && b === 254) || (a === 172 && b >= 16 && b <= 31) ||
    (a === 192 && b === 168);
}

export function publicLink(
  row: Record<string, unknown>,
): Record<string, unknown> {
  const base = (Deno.env.get("PUBLIC_SHORT_BASE_URL") ??
    `${Deno.env.get("SUPABASE_URL")}/functions/v1/resolve`).replace(/\/$/, "");
  const now = Date.now();
  let status = "active";
  if (!row.is_active) status = "disabled";
  else if (
    row.expires_at && new Date(String(row.expires_at)).getTime() <= now
  ) status = "expired";
  else if (
    row.max_clicks !== null && Number(row.click_count) >= Number(row.max_clicks)
  ) {
    status = "limit_reached";
  }
  return {
    id: row.id,
    short_code: row.short_code,
    original_url: row.original_url,
    short_url: `${base}/${row.short_code}`,
    expires_at: row.expires_at,
    max_clicks: row.max_clicks,
    click_count: row.click_count,
    is_password_protected: row.is_password_protected ??
      Boolean(row.password_hash),
    status,
    created_at: row.created_at,
    updated_at: row.updated_at,
  };
}

export async function sha256(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest)).map((b) =>
    b.toString(16).padStart(2, "0")
  ).join("");
}
