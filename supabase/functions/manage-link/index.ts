import {
  ClientError,
  corsHeaders,
  jsonResponse,
  readJson,
} from "../_shared/http.ts";
import { authenticatedUser, serviceClient } from "../_shared/auth.ts";
import { publicLink } from "../_shared/links.ts";

const allowedMethods = ["GET", "PATCH", "DELETE"] as const;

export type RpcClient = {
  rpc: (
    name: string,
    parameters: Record<string, unknown>,
  ) => PromiseLike<{
    data: unknown;
    error: { code?: string; message?: string } | null;
  }>;
};

export type ManageLinkDependencies = {
  authenticatedUser: (request: Request) => Promise<{ id: string }>;
  serviceClient: () => RpcClient;
};

const defaultDependencies: ManageLinkDependencies = {
  authenticatedUser,
  serviceClient: () => serviceClient() as unknown as RpcClient,
};

export async function handler(
  request: Request,
  dependencies: ManageLinkDependencies = defaultDependencies,
): Promise<Response> {
  if (request.method === "OPTIONS") {
    return new Response("ok", {
      headers: corsHeaders(request, allowedMethods),
    });
  }
  if (!["GET", "PATCH", "DELETE"].includes(request.method)) {
    return jsonResponse(
      request,
      allowedMethods,
      { message: "Method not allowed." },
      405,
    );
  }
  try {
    const user = await dependencies.authenticatedUser(request);
    const admin = dependencies.serviceClient();
    let id: unknown;
    let body: Record<string, unknown> = {};
    if (request.method === "GET") {
      id = new URL(request.url).searchParams.get("id");
    } else {
      body = await readJson(request);
      id = body.id;
    }
    if (typeof id !== "string" || !/^[0-9a-f-]{36}$/i.test(id)) {
      throw new ClientError("A valid link ID is required.");
    }

    let action = "read";
    if (request.method === "PATCH") {
      if (body.action !== "disable" && body.action !== "reactivate") {
        throw new ClientError("Action must be disable or reactivate.");
      }
      action = body.action;
    } else if (request.method === "DELETE") {
      action = "delete";
    }

    const { data, error } = await admin.rpc("manage_short_link_secure", {
      p_owner_id: user.id,
      p_link_id: id,
      p_action: action,
    });
    if (error) {
      console.error("manage-link database failed", error.code ?? "unknown");
      throw new Error("manage_failed");
    }
    if (!Array.isArray(data) || !data[0]) {
      throw new ClientError("Link not found.", 404);
    }
    if (request.method === "DELETE") {
      return jsonResponse(request, allowedMethods, { success: true });
    }
    return jsonResponse(request, allowedMethods, { link: publicLink(data[0]) });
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
      "manage-link failed",
      error instanceof Error ? error.message : "unknown",
    );
    return jsonResponse(
      request,
      allowedMethods,
      { message: "The link could not be updated. Please try again." },
      500,
    );
  }
}

if (import.meta.main) Deno.serve((request) => handler(request));
