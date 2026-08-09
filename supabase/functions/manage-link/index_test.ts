import { assertEquals, assertNotEquals } from "jsr:@std/assert@1";
import { handler, ManageLinkDependencies, RpcClient } from "./index.ts";
import { ClientError } from "../_shared/http.ts";

const linkId = "00000000-0000-0000-0000-000000000201";
const managedRow = {
  id: linkId,
  short_code: "AbCdEf123456",
  original_url: "https://example.com/normal",
  expires_at: null,
  max_clicks: null,
  click_count: 0,
  is_active: true,
  is_password_protected: false,
  created_at: "2026-08-09T00:00:00.000Z",
  updated_at: "2026-08-09T00:00:00.000Z",
};

function preflight(origin: string): Request {
  return new Request("https://project.supabase.co/functions/v1/manage-link", {
    method: "OPTIONS",
    headers: {
      origin,
      "access-control-request-method": "PATCH",
      "access-control-request-headers":
        "authorization, x-client-info, apikey, content-type",
    },
  });
}

function request(method: "GET" | "PATCH" | "DELETE"): Request {
  const url = method === "GET"
    ? `https://project.supabase.co/functions/v1/manage-link?id=${linkId}`
    : "https://project.supabase.co/functions/v1/manage-link";
  const body = method === "GET" ? undefined : JSON.stringify({
    id: linkId,
    ...(method === "PATCH" ? { action: "disable" } : {}),
  });
  return new Request(url, {
    method,
    headers: {
      origin: "https://tryshortly.pro",
      authorization: "Bearer test-token",
      ...(body ? { "content-type": "application/json" } : {}),
    },
    body,
  });
}

function dependencies(
  calls: Array<{ name: string; parameters: Record<string, unknown> }>,
): ManageLinkDependencies {
  const client: RpcClient = {
    rpc(name, parameters) {
      calls.push({ name, parameters });
      return Promise.resolve({ data: [managedRow], error: null });
    },
  };
  return {
    authenticatedUser: () => Promise.resolve({ id: "owner-123" }),
    serviceClient: () => client,
  };
}

Deno.test("manage-link grants exact CORS access to the production frontend", async () => {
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
    "GET, PATCH, DELETE, OPTIONS",
  );
  assertEquals(
    response.headers.get("access-control-allow-headers"),
    "authorization, x-client-info, apikey, content-type",
  );
});

Deno.test("manage-link does not grant CORS access to an unapproved origin", async () => {
  const response = await handler(preflight("https://example.com"));

  assertEquals(response.status, 200);
  assertEquals(response.headers.get("access-control-allow-origin"), null);
  assertEquals(response.headers.get("access-control-allow-methods"), null);
  assertEquals(response.headers.get("access-control-allow-headers"), null);
  assertEquals(response.headers.get("vary"), "Origin");
});

for (
  const [method, action] of [
    ["GET", "read"],
    ["PATCH", "disable"],
    ["DELETE", "delete"],
  ] as const
) {
  Deno.test(`manage-link ${method} preserves owner-scoped authorization`, async () => {
    const calls: Array<{
      name: string;
      parameters: Record<string, unknown>;
    }> = [];
    const response = await handler(request(method), dependencies(calls));

    assertEquals(response.status, 200);
    assertEquals(calls, [{
      name: "manage_short_link_secure",
      parameters: {
        p_owner_id: "owner-123",
        p_link_id: linkId,
        p_action: action,
      },
    }]);
    assertEquals(
      response.headers.get("access-control-allow-origin"),
      "https://tryshortly.pro",
    );
    assertNotEquals(response.headers.get("access-control-allow-origin"), "*");
  });
}

Deno.test("manage-link still requires authentication before owner RPC", async () => {
  let serviceClientCalled = false;
  const response = await handler(request("GET"), {
    authenticatedUser: () =>
      Promise.reject(new ClientError("Authentication is required.", 401)),
    serviceClient: () => {
      serviceClientCalled = true;
      throw new Error("must not be called");
    },
  });

  assertEquals(response.status, 401);
  assertEquals(serviceClientCalled, false);
  assertEquals(await response.json(), {
    message: "Authentication is required.",
  });
});
