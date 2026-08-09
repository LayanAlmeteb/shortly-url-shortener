import { assertEquals } from "jsr:@std/assert@1";
import { handler, unavailableResponse, validCode } from "./index.ts";
import { sha256 } from "../_shared/links.ts";

const frontendUrl = "https://tryshortly.pro";

function withFrontendUrl(run: () => void | Promise<void>): Promise<void> {
  const previous = Deno.env.get("FRONTEND_URL");
  Deno.env.set("FRONTEND_URL", frontendUrl);
  return Promise.resolve(run()).finally(() => {
    if (previous === undefined) Deno.env.delete("FRONTEND_URL");
    else Deno.env.set("FRONTEND_URL", previous);
  });
}

for (
  const [candidate, expected] of [
    ["AbCdEf123456", true],
    ["AbCdEf12345", false],
    ["AbCdEf1234567", false],
    ["AbCdEf_23456", false],
    ["AbCdEf-23456", false],
    ["AbCdEf!23456", false],
  ] as const
) {
  Deno.test(`canonical short-code validation for ${candidate}`, () => {
    assertEquals(validCode(candidate), expected);
  });
}

Deno.test("malformed percent encoding follows safe not-found behavior", () =>
  withFrontendUrl(async () => {
    let databaseCalled = false;
    const response = await handler(
      new Request(
        "https://example.supabase.co/functions/v1/resolve/%E0%A4%A",
      ),
      {
        serviceClient: () => {
          databaseCalled = true;
          throw new Error("database must not be called");
        },
      },
    );

    assertEquals(response.status, 302);
    assertEquals(
      response.headers.get("location"),
      `${frontendUrl}/#/link-status?reason=not-found`,
    );
    assertEquals(databaseCalled, false);
  }));

Deno.test("resolver rejects oversized JSON with the bounded reader", async () => {
  const response = await handler(
    new Request("https://example.supabase.co/functions/v1/resolve", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ padding: "x".repeat(12_001) }),
    }),
  );

  assertEquals(response.status, 413);
  assertEquals(await response.json(), {
    success: false,
    message: "Request body is too large.",
  });
});

Deno.test("resolver rejects the wrong POST content type", async () => {
  const response = await handler(
    new Request("https://example.supabase.co/functions/v1/resolve", {
      method: "POST",
      headers: { "content-type": "text/plain" },
      body: "not-json",
    }),
  );

  assertEquals(response.status, 415);
  assertEquals(await response.json(), {
    success: false,
    message: "Content-Type must be application/json.",
  });
});

Deno.test("resolver rejects malformed JSON safely", async () => {
  const response = await handler(
    new Request("https://example.supabase.co/functions/v1/resolve", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: "{",
    }),
  );

  assertEquals(response.status, 400);
  assertEquals(await response.json(), {
    success: false,
    message: "Request body must contain valid JSON.",
  });
});

Deno.test("valid canonical GET resolves through one consume call", async () => {
  let consumeCalls = 0;
  const calls: string[] = [];
  const response = await handler(
    new Request(
      "https://example.supabase.co/functions/v1/resolve/AbCdEf123456",
    ),
    {
      serviceClient: () => ({
        rpc(name: string, parameters: Record<string, unknown>) {
          calls.push(name);
          if (name === "inspect_short_link") {
            assertEquals(parameters, {
              p_short_code: "AbCdEf123456",
              p_password_verifier: null,
            });
            return Promise.resolve({
              data: [{
                result_status: "ok",
                destination_url: "https://example.com/normal",
              }],
              error: null,
            });
          }
          assertEquals(name, "consume_short_link_validated");
          assertEquals(parameters, {
            p_short_code: "AbCdEf123456",
            p_expected_destination: "https://example.com/normal",
            p_password_verifier: null,
          });
          consumeCalls++;
          return Promise.resolve({
            data: [{
              result_status: "ok",
              destination_url: "https://example.com/normal",
            }],
            error: null,
          });
        },
      }),
    },
  );

  assertEquals(response.status, 302);
  assertEquals(response.headers.get("location"), "https://example.com/normal");
  assertEquals(consumeCalls, 1);
  assertEquals(calls, [
    "inspect_short_link",
    "consume_short_link_validated",
  ]);
});

Deno.test("invalid stored destination is not leaked or consumed", async () => {
  const invalidDestination = "http://127.0.0.1/private";
  let consumeCalls = 0;
  const response = await handler(
    new Request(
      "https://example.supabase.co/functions/v1/resolve/AbCdEf123456",
    ),
    {
      serviceClient: () => ({
        rpc(name: string) {
          if (name === "inspect_short_link") {
            return Promise.resolve({
              data: [{
                result_status: "ok",
                destination_url: invalidDestination,
              }],
              error: null,
            });
          }
          consumeCalls++;
          throw new Error("consume must not be called");
        },
      }),
    },
  );

  assertEquals(response.status, 503);
  assertEquals(response.headers.get("location"), null);
  assertEquals(consumeCalls, 0);
  assertEquals((await response.text()).includes(invalidDestination), false);
});

Deno.test("destination-change race does not redirect or consume", async () => {
  const destinationA = "https://example.com/before";
  let consumeCalls = 0;
  const response = await handler(
    new Request(
      "https://example.supabase.co/functions/v1/resolve/AbCdEf123456",
    ),
    {
      serviceClient: () => ({
        rpc(name: string, parameters: Record<string, unknown>) {
          if (name === "inspect_short_link") {
            return Promise.resolve({
              data: [{
                result_status: "ok",
                destination_url: destinationA,
              }],
              error: null,
            });
          }
          assertEquals(name, "consume_short_link_validated");
          assertEquals(parameters.p_expected_destination, destinationA);
          consumeCalls++;
          return Promise.resolve({
            data: [{
              result_status: "destination_changed",
              destination_url: null,
            }],
            error: null,
          });
        },
      }),
    },
  );

  assertEquals(response.status, 503);
  assertEquals(response.headers.get("location"), null);
  assertEquals(consumeCalls, 1);
  assertEquals((await response.text()).includes(destinationA), false);
});

Deno.test("valid canonical POST still resolves", async () => {
  const previousSalt = Deno.env.get("RATE_LIMIT_SALT");
  Deno.env.set("RATE_LIMIT_SALT", "s".repeat(32));
  try {
    const calls: string[] = [];
    const response = await handler(
      new Request("https://example.supabase.co/functions/v1/resolve", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
          code: "AbCdEf123456",
          password_verifier: "a".repeat(64),
        }),
      }),
      {
        serviceClient: () => ({
          rpc(name: string) {
            calls.push(name);
            if (name === "check_password_attempt_rate_limit") {
              return Promise.resolve({ data: true, error: null });
            }
            return Promise.resolve({
              data: [{
                result_status: "ok",
                destination_url: "https://example.com/protected",
              }],
              error: null,
            });
          },
        }),
      },
    );

    assertEquals(response.status, 200);
    assertEquals(await response.json(), {
      success: true,
      destination: "https://example.com/protected",
    });
    assertEquals(calls, [
      "check_password_attempt_rate_limit",
      "inspect_short_link",
      "consume_short_link_validated",
    ]);
  } finally {
    if (previousSalt === undefined) Deno.env.delete("RATE_LIMIT_SALT");
    else Deno.env.set("RATE_LIMIT_SALT", previousSalt);
  }
});

for (
  const [reason, expected] of [
    ["expired", `${frontendUrl}/#/link-status?reason=expired`],
    ["limit-reached", `${frontendUrl}/#/link-status?reason=limit-reached`],
    ["disabled", `${frontendUrl}/#/link-status?reason=disabled`],
    ["not-found", `${frontendUrl}/#/link-status?reason=not-found`],
  ] as const
) {
  Deno.test(`${reason} GET redirects to the Flutter status page`, () =>
    withFrontendUrl(() => {
      const response = unavailableResponse(
        new Request("https://example.supabase.co/functions/v1/resolve/code"),
        reason,
        "API error text",
        410,
      );

      assertEquals(response.status, 302);
      assertEquals(response.headers.get("location"), expected);
      assertEquals(response.headers.get("cache-control"), "no-store");
    }));
}

Deno.test("POST errors remain JSON and are never redirected", () =>
  withFrontendUrl(async () => {
    const response = unavailableResponse(
      new Request("https://example.supabase.co/functions/v1/resolve", {
        method: "POST",
      }),
      "expired",
      "This link has expired.",
      410,
    );

    assertEquals(response.status, 410);
    assertEquals(response.headers.get("location"), null);
    assertEquals(
      response.headers.get("content-type"),
      "application/json; charset=utf-8",
    );
    assertEquals(await response.json(), {
      success: false,
      message: "This link has expired.",
    });
  }));

Deno.test("password per-link ceiling survives changing forwarded IP values", async () => {
  const previousSalt = Deno.env.get("RATE_LIMIT_SALT");
  Deno.env.set("RATE_LIMIT_SALT", "s".repeat(32));
  try {
    let attempts = 0;
    const rateKeys: unknown[] = [];
    const dependencies = {
      serviceClient: () => ({
        rpc(name: string, parameters: Record<string, unknown>) {
          if (name === "check_password_attempt_rate_limit") {
            attempts++;
            rateKeys.push(parameters.p_key);
            return Promise.resolve({ data: attempts <= 10, error: null });
          }
          return Promise.resolve({
            data: [{
              result_status: "incorrect_password",
              destination_url: null,
            }],
            error: null,
          });
        },
      }),
    };

    for (let attempt = 1; attempt <= 11; attempt++) {
      const response = await handler(
        new Request("https://example.supabase.co/functions/v1/resolve", {
          method: "POST",
          headers: {
            "content-type": "application/json",
            "x-forwarded-for": `198.51.100.${attempt}`,
          },
          body: JSON.stringify({
            code: "AbCdEf123456",
            password_verifier: "a".repeat(64),
          }),
        }),
        dependencies,
      );
      assertEquals(response.status, attempt <= 10 ? 401 : 429);
    }
    assertEquals(new Set(rateKeys).size, 1);
  } finally {
    if (previousSalt === undefined) Deno.env.delete("RATE_LIMIT_SALT");
    else Deno.env.set("RATE_LIMIT_SALT", previousSalt);
  }
});

Deno.test("legacy six-character password verifier can still resolve", async () => {
  const previousSalt = Deno.env.get("RATE_LIMIT_SALT");
  Deno.env.set("RATE_LIMIT_SALT", "s".repeat(32));
  try {
    const legacyVerifier = await sha256("123456");
    const calls: string[] = [];
    const response = await handler(
      new Request("https://example.supabase.co/functions/v1/resolve", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({
          code: "Legacy123456",
          password_verifier: legacyVerifier,
        }),
      }),
      {
        serviceClient: () => ({
          rpc(name: string, parameters: Record<string, unknown>) {
            calls.push(name);
            if (name === "check_password_attempt_rate_limit") {
              return Promise.resolve({ data: true, error: null });
            }
            assertEquals(parameters.p_password_verifier, legacyVerifier);
            return Promise.resolve({
              data: [{
                result_status: "ok",
                destination_url: "https://example.com/legacy",
              }],
              error: null,
            });
          },
        }),
      },
    );

    assertEquals(response.status, 200);
    assertEquals(calls, [
      "check_password_attempt_rate_limit",
      "inspect_short_link",
      "consume_short_link_validated",
    ]);
  } finally {
    if (previousSalt === undefined) Deno.env.delete("RATE_LIMIT_SALT");
    else Deno.env.set("RATE_LIMIT_SALT", previousSalt);
  }
});
