import { serviceClient } from "../_shared/auth.ts";
import { ClientError, readJson } from "../_shared/http.ts";
import { normalizedDestination, sha256 } from "../_shared/links.ts";

type RpcClient = {
  rpc: (
    name: string,
    parameters: Record<string, unknown>,
  ) => PromiseLike<{ data: unknown; error: { message?: string } | null }>;
};

export type ResolveDependencies = {
  serviceClient: () => RpcClient;
};

const defaultDependencies: ResolveDependencies = {
  serviceClient: () => serviceClient() as unknown as RpcClient,
};

const baseHeaders = {
  "cache-control": "no-store",
  "x-content-type-options": "nosniff",
  "referrer-policy": "no-referrer",
};

function configuredFrontendUrl(): URL | null {
  const value = Deno.env.get("FRONTEND_URL")?.trim();
  if (!value) return null;
  try {
    const url = new URL(value);
    if (!["http:", "https:"].includes(url.protocol)) return null;
    if (url.username || url.password) return null;
    url.search = "";
    url.hash = "";
    return url;
  } catch {
    return null;
  }
}

function responseHeaders(contentType?: string): Headers {
  const headers = new Headers(baseHeaders);
  const frontend = configuredFrontendUrl();
  if (frontend) {
    headers.set("Access-Control-Allow-Origin", frontend.origin);
    headers.set(
      "Access-Control-Allow-Headers",
      "authorization, x-client-info, apikey, content-type",
    );
    headers.set("Access-Control-Allow-Methods", "POST, OPTIONS");
    headers.set("Access-Control-Max-Age", "86400");
    headers.set("Vary", "Origin");
  }
  if (contentType) headers.set("Content-Type", contentType);
  return headers;
}

function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: responseHeaders("application/json; charset=utf-8"),
  });
}

function redirectResponse(location: string): Response {
  const headers = responseHeaders();
  headers.set("Location", location);
  return new Response(null, { status: 302, headers });
}

export function validCode(value: unknown): value is string {
  return typeof value === "string" && /^[A-Za-z0-9]{12}$/.test(value);
}

function pathCode(request: Request): string | null {
  const pathname = new URL(request.url).pathname;
  const encodedCode = pathname.split("/").filter(Boolean).at(-1) ?? "";
  try {
    const code = decodeURIComponent(encodedCode);
    return validCode(code) ? code : null;
  } catch {
    return null;
  }
}

function unlockLocation(code: string): string | null {
  const frontend = configuredFrontendUrl();
  if (!frontend) return null;
  const base = frontend.toString().replace(/[\/#?]+$/, "");
  return `${base}/#/unlock?code=${encodeURIComponent(code)}`;
}

type UnavailableReason =
  | "expired"
  | "limit-reached"
  | "disabled"
  | "not-found";

function linkStatusLocation(reason: UnavailableReason): string | null {
  const frontend = configuredFrontendUrl();
  if (!frontend) return null;
  const base = frontend.toString().replace(/[\/#?]+$/, "");
  return `${base}/#/link-status?reason=${reason}`;
}

export function unavailableResponse(
  request: Request,
  reason: UnavailableReason,
  message: string,
  status: number,
): Response {
  if (request.method !== "GET") {
    return jsonResponse({ success: false, message }, status);
  }
  const location = linkStatusLocation(reason);
  if (!location) {
    console.error("resolve failed", "frontend_url_missing_or_invalid");
    return jsonResponse(
      { success: false, message: "The link status page is not configured." },
      503,
    );
  }
  return redirectResponse(location);
}

function safeResolutionFailure(): Response {
  return jsonResponse(
    {
      success: false,
      message: "This link cannot be opened right now. Please retry.",
    },
    503,
  );
}

function statusResponse(
  request: Request,
  code: string,
  resultStatus: string,
): Response {
  switch (resultStatus) {
    case "password_required": {
      if (request.method === "POST") {
        return jsonResponse(
          { success: false, message: "Password required." },
          401,
        );
      }
      const location = unlockLocation(code);
      if (!location) {
        console.error("resolve failed", "frontend_url_missing_or_invalid");
        return jsonResponse(
          { success: false, message: "The unlock page is not configured." },
          503,
        );
      }
      return redirectResponse(location);
    }
    case "incorrect_password":
      return jsonResponse(
        { success: false, message: "Incorrect password." },
        401,
      );
    case "expired":
      return unavailableResponse(
        request,
        "expired",
        "This link has expired.",
        410,
      );
    case "limit_reached":
      return unavailableResponse(
        request,
        "limit-reached",
        "This link has reached its click limit.",
        410,
      );
    case "disabled":
      return unavailableResponse(
        request,
        "disabled",
        "This link is disabled.",
        403,
      );
    case "destination_changed":
      return safeResolutionFailure();
    default:
      return unavailableResponse(
        request,
        "not-found",
        "This short link does not exist.",
        404,
      );
  }
}

export async function handler(
  request: Request,
  dependencies: ResolveDependencies = defaultDependencies,
): Promise<Response> {
  if (request.method === "OPTIONS") {
    if (!configuredFrontendUrl()) {
      return jsonResponse(
        { success: false, message: "The unlock page is not configured." },
        503,
      );
    }
    return new Response(null, { status: 204, headers: responseHeaders() });
  }

  if (request.method !== "GET" && request.method !== "POST") {
    return jsonResponse(
      { success: false, message: "Method not allowed." },
      405,
    );
  }

  let code = pathCode(request);
  let verifier: string | null = null;

  if (request.method === "POST") {
    try {
      const body = await readJson(request);
      if ("code" in body) {
        code = validCode(body.code) ? body.code : null;
      }
      if (
        typeof body.password_verifier !== "string" ||
        !/^[a-f0-9]{64}$/.test(body.password_verifier)
      ) {
        return jsonResponse(
          { success: false, message: "The password verifier is invalid." },
          400,
        );
      }
      verifier = body.password_verifier;
    } catch (error) {
      if (error instanceof ClientError) {
        return jsonResponse(
          { success: false, message: error.message },
          error.status,
        );
      }
      return jsonResponse(
        { success: false, message: "The password request was invalid." },
        400,
      );
    }
  }

  if (!code) {
    return unavailableResponse(
      request,
      "not-found",
      "A valid short-link code is required.",
      400,
    );
  }

  const admin = dependencies.serviceClient();
  if (request.method === "POST") {
    const salt = Deno.env.get("RATE_LIMIT_SALT");
    if (!salt || salt.length < 32) {
      console.error("resolve failed", "rate_limit_salt_missing");
      return jsonResponse(
        {
          success: false,
          message: "This link cannot be opened right now. Please retry.",
        },
        503,
      );
    }
    // This global per-link key deliberately excludes caller-controlled IP
    // headers, so rotating X-Forwarded-For cannot create fresh buckets.
    const rateKey = await sha256(`${salt}|unlock|link|${code}`);
    const { data: allowed, error: rateError } = await admin.rpc(
      "check_password_attempt_rate_limit",
      { p_key: rateKey, p_minute_limit: 10 },
    );
    if (rateError) {
      console.error("resolve failed", "rate_limit_failed");
      return jsonResponse(
        {
          success: false,
          message: "This link cannot be opened right now. Please retry.",
        },
        503,
      );
    }
    if (!allowed) {
      return jsonResponse(
        {
          success: false,
          message:
            "Too many password attempts. Please wait a minute and retry.",
        },
        429,
      );
    }
  }

  const { data: inspectedData, error: inspectError } = await admin.rpc(
    "inspect_short_link",
    {
      p_short_code: code,
      p_password_verifier: verifier,
    },
  );
  if (
    inspectError || !Array.isArray(inspectedData) || !inspectedData[0]
  ) {
    console.error(
      "resolve failed",
      inspectError?.message ?? "empty inspection result",
    );
    return safeResolutionFailure();
  }

  const inspected = inspectedData[0] as {
    result_status: string;
    destination_url: unknown;
  };
  if (inspected.result_status !== "ok") {
    return statusResponse(request, code, inspected.result_status);
  }

  const storedDestination = inspected.destination_url;
  let destination: string;
  try {
    destination = normalizedDestination(storedDestination);
  } catch {
    console.error("resolve failed", "invalid stored destination");
    return safeResolutionFailure();
  }

  // The transactional RPC repeats all authoritative checks under its row lock
  // and increments only if the stored destination still exactly matches this
  // already-validated value.
  const { data, error } = await admin.rpc("consume_short_link_validated", {
    p_short_code: code,
    p_expected_destination: storedDestination,
    p_password_verifier: verifier,
  });
  if (error || !Array.isArray(data) || !data[0]) {
    console.error("resolve failed", error?.message ?? "empty result");
    return safeResolutionFailure();
  }

  const result = data[0] as {
    result_status: string;
    destination_url: string | null;
  };
  if (result.result_status !== "ok") {
    return statusResponse(request, code, result.result_status);
  }
  return request.method === "POST"
    ? jsonResponse({ success: true, destination })
    : redirectResponse(destination);
}

if (import.meta.main) Deno.serve((request) => handler(request));
