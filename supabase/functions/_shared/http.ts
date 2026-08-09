const productionFrontendOrigin = "https://tryshortly.pro";
const allowedRequestHeaders =
  "authorization, x-client-info, apikey, content-type";

export function corsHeaders(
  request: Request,
  allowedMethods: readonly string[],
): Headers {
  const headers = new Headers({ vary: "Origin" });
  if (request.headers.get("origin") === productionFrontendOrigin) {
    headers.set("access-control-allow-origin", productionFrontendOrigin);
    headers.set("access-control-allow-headers", allowedRequestHeaders);
    headers.set(
      "access-control-allow-methods",
      [...allowedMethods, "OPTIONS"].join(", "),
    );
  }
  return headers;
}

export function jsonResponse(
  request: Request,
  allowedMethods: readonly string[],
  body: Record<string, unknown>,
  status = 200,
  extraHeaders: HeadersInit = {},
): Response {
  const headers = corsHeaders(request, allowedMethods);
  headers.set("content-type", "application/json; charset=utf-8");
  headers.set("cache-control", "no-store");
  new Headers(extraHeaders).forEach((value, name) => headers.set(name, value));
  return new Response(JSON.stringify(body), {
    status,
    headers,
  });
}

export async function readJson(
  request: Request,
): Promise<Record<string, unknown>> {
  const type = request.headers.get("content-type") ?? "";
  if (!type.toLowerCase().includes("application/json")) {
    throw new ClientError("Content-Type must be application/json.", 415);
  }
  const text = await request.text();
  if (text.length > 12_000) {
    throw new ClientError("Request body is too large.", 413);
  }
  try {
    const value = JSON.parse(text);
    if (!value || typeof value !== "object" || Array.isArray(value)) {
      throw new Error();
    }
    return value as Record<string, unknown>;
  } catch {
    throw new ClientError("Request body must contain valid JSON.", 400);
  }
}

export class ClientError extends Error {
  constructor(message: string, public status = 400) {
    super(message);
  }
}
