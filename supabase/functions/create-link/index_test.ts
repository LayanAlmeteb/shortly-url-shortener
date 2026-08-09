import { assertEquals, assertNotEquals } from "jsr:@std/assert@1";
import {
  CreateLinkDependencies,
  handler,
  RpcClient,
  verifyTurnstile,
} from "./index.ts";
import { sha256 } from "../_shared/links.ts";

const validBody = {
  original_url: "https://example.com/normal",
  password_verifier: null,
  new_password: null,
  expires_at: null,
  max_clicks: null,
  turnstile_token: "verified-token",
};

const createdRow = {
  id: "00000000-0000-0000-0000-000000000201",
  short_code: "AbCdEf123456",
  original_url: validBody.original_url,
  expires_at: null,
  max_clicks: null,
  click_count: 0,
  is_active: true,
  is_password_protected: false,
  created_at: "2026-08-09T00:00:00.000Z",
  updated_at: "2026-08-09T00:00:00.000Z",
};

function request(
  body: Record<string, unknown>,
  forwardedFor = "198.51.100.1",
  origin?: string,
): Request {
  return new Request("https://project.supabase.co/functions/v1/create-link", {
    method: "POST",
    headers: {
      "content-type": "application/json",
      "x-forwarded-for": forwardedFor,
      ...(origin ? { origin } : {}),
    },
    body: JSON.stringify(body),
  });
}

function preflight(origin: string): Request {
  return new Request("https://project.supabase.co/functions/v1/create-link", {
    method: "OPTIONS",
    headers: {
      origin,
      "access-control-request-method": "POST",
      "access-control-request-headers":
        "authorization, x-client-info, apikey, content-type",
    },
  });
}

function dependencies(options: {
  verified?: boolean;
  verificationError?: boolean;
  quotaAllowed?: boolean;
  calls?: Array<{ name: string; parameters: Record<string, unknown> }>;
} = {}): CreateLinkDependencies {
  const calls = options.calls ?? [];
  const client: RpcClient = {
    rpc(name, parameters) {
      calls.push({ name, parameters });
      if (name === "check_creation_quotas") {
        return Promise.resolve({
          data: options.quotaAllowed ?? true,
          error: null,
        });
      }
      return Promise.resolve({ data: [createdRow], error: null });
    },
  };
  return {
    authenticatedUser: () => Promise.resolve({ id: "user-123" }),
    serviceClient: () => client,
    verifyTurnstile: () =>
      options.verificationError
        ? Promise.reject(new Error("network"))
        : Promise.resolve(options.verified ?? true),
  };
}

function withRateLimitSalt(run: () => void | Promise<void>): Promise<void> {
  const previous = Deno.env.get("RATE_LIMIT_SALT");
  Deno.env.set("RATE_LIMIT_SALT", "s".repeat(32));
  return Promise.resolve(run()).finally(() => {
    if (previous === undefined) Deno.env.delete("RATE_LIMIT_SALT");
    else Deno.env.set("RATE_LIMIT_SALT", previous);
  });
}

Deno.test("create-link grants exact CORS access to the production frontend", async () => {
  const response = await handler(preflight("https://tryshortly.pro"));

  assertEquals(response.status, 200);
  assertEquals(
    response.headers.get("access-control-allow-origin"),
    "https://tryshortly.pro",
  );
  assertNotEquals(response.headers.get("access-control-allow-origin"), "*");
  assertEquals(response.headers.get("vary"), "Origin");
  assertEquals(
    response.headers.get("access-control-allow-methods"),
    "POST, OPTIONS",
  );
  assertEquals(
    response.headers.get("access-control-allow-headers"),
    "authorization, x-client-info, apikey, content-type",
  );
});

Deno.test("create-link does not grant CORS access to an unapproved origin", async () => {
  const response = await handler(preflight("https://example.com"));

  assertEquals(response.status, 200);
  assertEquals(response.headers.get("access-control-allow-origin"), null);
  assertEquals(response.headers.get("access-control-allow-methods"), null);
  assertEquals(response.headers.get("access-control-allow-headers"), null);
  assertEquals(response.headers.get("vary"), "Origin");
});

Deno.test("create-link creation response uses the restricted CORS policy", () =>
  withRateLimitSalt(async () => {
    const response = await handler(
      request(validBody, "198.51.100.1", "https://tryshortly.pro"),
      dependencies(),
    );

    assertEquals(response.status, 201);
    assertEquals(
      response.headers.get("access-control-allow-origin"),
      "https://tryshortly.pro",
    );
    assertNotEquals(response.headers.get("access-control-allow-origin"), "*");
    assertEquals(response.headers.get("vary"), "Origin");
  }));

Deno.test("missing Turnstile token blocks creation before quotas or insert", async () => {
  const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
    [];
  const response = await handler(
    request({ ...validBody, turnstile_token: null }),
    dependencies({ calls }),
  );
  assertEquals(response.status, 400);
  assertEquals(calls.length, 0);
});

Deno.test("invalid Turnstile token blocks creation before quotas or insert", async () => {
  const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
    [];
  const response = await handler(
    request(validBody),
    dependencies({ verified: false, calls }),
  );
  assertEquals(response.status, 403);
  assertEquals(calls.length, 0);
});

Deno.test("Turnstile service failure blocks creation before quotas or insert", async () => {
  const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
    [];
  const response = await handler(
    request(validBody),
    dependencies({ verificationError: true, calls }),
  );
  assertEquals(response.status, 503);
  assertEquals(calls.length, 0);
});

Deno.test("valid Turnstile token allows normal creation", () =>
  withRateLimitSalt(async () => {
    const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
      [];
    const response = await handler(request(validBody), dependencies({ calls }));
    assertEquals(response.status, 201);
    assertEquals(calls.map((call) => call.name), [
      "check_creation_quotas",
      "create_short_link_secure",
    ]);
  }));

Deno.test("forged X-Forwarded-For does not change the user quota key", () =>
  withRateLimitSalt(async () => {
    const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
      [];
    await handler(request(validBody, "198.51.100.1"), dependencies({ calls }));
    await handler(request(validBody, "203.0.113.99"), dependencies({ calls }));
    const quotas = calls.filter((call) =>
      call.name === "check_creation_quotas"
    );
    assertEquals(quotas.length, 2);
    assertEquals(quotas[0].parameters.p_key, quotas[1].parameters.p_key);
    assertNotEquals(quotas[0].parameters.p_key, "198.51.100.1");
  }));

Deno.test("creation quota rejection returns 429 and does not insert", () =>
  withRateLimitSalt(async () => {
    const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
      [];
    const response = await handler(
      request(validBody),
      dependencies({ quotaAllowed: false, calls }),
    );
    assertEquals(response.status, 429);
    assertEquals(calls.map((call) => call.name), ["check_creation_quotas"]);
  }));

Deno.test("server verifier sends the secret only to Siteverify and validates action", async () => {
  const previous = Deno.env.get("TURNSTILE_SECRET_KEY");
  Deno.env.set("TURNSTILE_SECRET_KEY", "server-only-secret");
  try {
    const fetcher =
      (async (input: string | URL | Request, init?: RequestInit) => {
        assertEquals(
          String(input),
          "https://challenges.cloudflare.com/turnstile/v0/siteverify",
        );
        const form = init?.body as FormData;
        assertEquals(form.get("secret"), "server-only-secret");
        assertEquals(form.get("response"), "browser-token");
        return Response.json({ success: true, action: "create_link" });
      }) as typeof fetch;

    assertEquals(await verifyTurnstile("browser-token", fetcher), true);
  } finally {
    if (previous === undefined) Deno.env.delete("TURNSTILE_SECRET_KEY");
    else Deno.env.set("TURNSTILE_SECRET_KEY", previous);
  }
});

for (
  const [password, expectedStatus] of [
    ["123456789", 400],
    ["1234567890", 201],
    ["a much longer password", 201],
  ] as const
) {
  Deno.test(
    `backend returns ${expectedStatus} for a new ${password.length}-character password`,
    () =>
      withRateLimitSalt(async () => {
        const calls: Array<{
          name: string;
          parameters: Record<string, unknown>;
        }> = [];
        const response = await handler(
          request({
            ...validBody,
            password_verifier: await sha256(password),
            new_password: password,
          }),
          dependencies({ calls }),
        );

        assertEquals(response.status, expectedStatus);
        assertEquals(
          calls.map((call) => call.name),
          expectedStatus === 201
            ? ["check_creation_quotas", "create_short_link_secure"]
            : [],
        );
        if (expectedStatus === 201) {
          const createCall = calls[1];
          assertEquals("new_password" in createCall.parameters, false);
          assertEquals(
            createCall.parameters.p_password_verifier,
            await sha256(password),
          );
        }
      }),
  );
}

Deno.test("backend rejects a new password that does not match its verifier", () =>
  withRateLimitSalt(async () => {
    const calls: Array<{ name: string; parameters: Record<string, unknown> }> =
      [];
    const response = await handler(
      request({
        ...validBody,
        password_verifier: await sha256("1234567890"),
        new_password: "different-password",
      }),
      dependencies({ calls }),
    );

    assertEquals(response.status, 400);
    assertEquals(calls.length, 0);
  }));
