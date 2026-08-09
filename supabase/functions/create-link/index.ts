import {
  ClientError,
  corsHeaders,
  jsonResponse,
  readJson,
} from "../_shared/http.ts";
import { authenticatedUser, serviceClient } from "../_shared/auth.ts";
import { normalizedDestination, publicLink, sha256 } from "../_shared/links.ts";

const createHourlyLimit = 10;
const createDailyLimit = 25;
const allowedMethods = ["POST"] as const;
const turnstileVerifyUrl =
  "https://challenges.cloudflare.com/turnstile/v0/siteverify";

export type RpcClient = {
  rpc: (
    name: string,
    parameters: Record<string, unknown>,
  ) => PromiseLike<{ data: unknown; error: { message?: string } | null }>;
};

export type CreateLinkDependencies = {
  authenticatedUser: (request: Request) => Promise<{ id: string }>;
  serviceClient: () => RpcClient;
  verifyTurnstile: (token: string) => Promise<boolean>;
};

const defaultDependencies: CreateLinkDependencies = {
  authenticatedUser,
  serviceClient: () => serviceClient() as unknown as RpcClient,
  verifyTurnstile,
};

export async function verifyTurnstile(
  token: string,
  fetcher: typeof fetch = fetch,
): Promise<boolean> {
  const secret = Deno.env.get("TURNSTILE_SECRET_KEY")?.trim();
  if (!secret) throw new Error("turnstile_secret_missing");

  const form = new FormData();
  form.set("secret", secret);
  form.set("response", token);

  const response = await fetcher(turnstileVerifyUrl, {
    method: "POST",
    body: form,
  });
  if (!response.ok) throw new Error("turnstile_service_failed");
  const outcome = await response.json() as {
    success?: boolean;
    action?: string;
  };
  return outcome.success === true && outcome.action === "create_link";
}

export async function handler(
  request: Request,
  dependencies: CreateLinkDependencies = defaultDependencies,
): Promise<Response> {
  if (request.method === "OPTIONS") {
    return new Response("ok", {
      headers: corsHeaders(request, allowedMethods),
    });
  }
  if (request.method !== "POST") {
    return jsonResponse(
      request,
      allowedMethods,
      { message: "Method not allowed." },
      405,
    );
  }

  try {
    const user = await dependencies.authenticatedUser(request);
    const body = await readJson(request);
    const originalUrl = normalizedDestination(body.original_url);

    const turnstileToken = body.turnstile_token;
    if (
      typeof turnstileToken !== "string" || turnstileToken.length === 0 ||
      turnstileToken.length > 2048
    ) {
      throw new ClientError(
        "Complete the security verification before creating a link.",
      );
    }
    let turnstileValid: boolean;
    try {
      turnstileValid = await dependencies.verifyTurnstile(turnstileToken);
    } catch {
      throw new ClientError(
        "Security verification is unavailable. Please retry.",
        503,
      );
    }
    if (!turnstileValid) {
      throw new ClientError(
        "Security verification failed. Please retry.",
        403,
      );
    }

    const verifier = body.password_verifier;
    if (
      verifier !== null && verifier !== undefined &&
      (typeof verifier !== "string" || !/^[a-f0-9]{64}$/.test(verifier))
    ) {
      throw new ClientError("The password verifier is invalid.");
    }

    const newPassword = body.new_password;
    if (verifier !== null && verifier !== undefined) {
      if (
        typeof newPassword !== "string" ||
        newPassword.length < 10
      ) {
        throw new ClientError("Password must be at least 10 characters.");
      }
      if (await sha256(newPassword) !== verifier) {
        throw new ClientError("The password verifier is invalid.");
      }
    } else if (newPassword !== null && newPassword !== undefined) {
      throw new ClientError("The password verifier is invalid.");
    }

    let expiresAt: string | null = null;
    if (body.expires_at !== null && body.expires_at !== undefined) {
      if (typeof body.expires_at !== "string") {
        throw new ClientError("Invalid expiration date.");
      }
      const timestamp = new Date(body.expires_at);
      const max = Date.now() + 10 * 365 * 24 * 60 * 60 * 1000;
      if (
        !Number.isFinite(timestamp.getTime()) ||
        timestamp.getTime() <= Date.now() || timestamp.getTime() > max
      ) {
        throw new ClientError(
          "Expiration must be a future date within 10 years.",
        );
      }
      expiresAt = timestamp.toISOString();
    }

    let maxClicks: number | null = null;
    const rawMaxClicks = body.max_clicks;
    if (rawMaxClicks !== null && rawMaxClicks !== undefined) {
      if (
        typeof rawMaxClicks !== "number" || !Number.isInteger(rawMaxClicks) ||
        rawMaxClicks < 1 || rawMaxClicks > 1_000_000
      ) {
        throw new ClientError(
          "Click limit must be a whole number from 1 to 1,000,000.",
        );
      }
      maxClicks = rawMaxClicks;
    }

    const salt = Deno.env.get("RATE_LIMIT_SALT");
    if (!salt || salt.length < 32) throw new Error("rate_limit_salt_missing");
    const rateKey = await sha256(`${salt}|create|user|${user.id}`);
    const admin = dependencies.serviceClient();
    const { data: allowed, error: rateError } = await admin.rpc(
      "check_creation_quotas",
      {
        p_key: rateKey,
        p_hourly_limit: createHourlyLimit,
        p_daily_limit: createDailyLimit,
      },
    );
    if (rateError) throw new Error("rate_limit_failed");
    if (!allowed) {
      throw new ClientError(
        "Too many links were created. Please retry after your quota resets.",
        429,
      );
    }

    const { data, error } = await admin.rpc("create_short_link_secure", {
      p_owner_id: user.id,
      p_original_url: originalUrl,
      p_password_verifier: verifier ?? null,
      p_expires_at: expiresAt,
      p_max_clicks: maxClicks,
    });
    if (error || !Array.isArray(data) || !data[0]) {
      throw new Error("create_failed");
    }
    return jsonResponse(
      request,
      allowedMethods,
      { link: publicLink(data[0]) },
      201,
    );
  } catch (error) {
    if (error instanceof ClientError) {
      return jsonResponse(
        request,
        allowedMethods,
        { message: error.message },
        error.status,
      );
    }
    console.error(
      "create-link failed",
      error instanceof Error ? error.message : "unknown",
    );
    return jsonResponse(
      request,
      allowedMethods,
      {
        message: "The link could not be created. Please try again.",
      },
      500,
    );
  }
}

if (import.meta.main) Deno.serve((request) => handler(request));
