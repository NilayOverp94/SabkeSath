// Supabase Edge Function: Dispatch FCM push notifications to saved device tokens.
// Security: Strictly requires an authenticated ADMIN JWT. Rejects anon/students.
// Deploy with:
//   supabase functions deploy send-push
//   supabase secrets set FCM_PROJECT_ID=your-project FCM_ACCESS_TOKEN=your-oauth-token
//
// Body: { user_ids?: string[], notify_admins?: boolean, title: string, body: string }

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function jsonResponse(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method Not Allowed" }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

    // 1. Authenticate caller strictly as an active ADMIN user
    const authHeader = req.headers.get("Authorization") ?? "";
    if (!authHeader.startsWith("Bearer ")) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: userData, error: authErr } = await userClient.auth.getUser();
    if (authErr || !userData?.user?.id) {
      return jsonResponse({ error: "Unauthorized" }, 401);
    }

    const admin = createClient(supabaseUrl, serviceKey);
    const { data: callerProfile } = await admin
      .from("profiles")
      .select("role, is_active")
      .eq("id", userData.user.id)
      .maybeSingle();

    if (!callerProfile || callerProfile.role !== "admin" || !callerProfile.is_active) {
      return jsonResponse({ error: "Forbidden" }, 403);
    }

    // 2. Validate payload strictly
    const payload = await req.json().catch(() => null);
    if (!payload || typeof payload !== "object") {
      return jsonResponse({ error: "Invalid JSON body" }, 400);
    }

    const title = String(payload.title ?? "").trim().slice(0, 120);
    const body = String(payload.body ?? "").trim().slice(0, 300);
    const notifyAdmins = payload.notify_admins === true;
    const rawUserIds = Array.isArray(payload.user_ids) ? payload.user_ids : [];

    if (!title || !body) {
      return jsonResponse({ error: "title and body are required" }, 400);
    }

    let targetIds: string[] = rawUserIds
      .filter((id: unknown): id is string => typeof id === "string" && id.length <= 64)
      .slice(0, 200);

    if (notifyAdmins) {
      const { data: admins } = await admin
        .from("profiles")
        .select("id")
        .eq("role", "admin")
        .eq("is_active", true);
      targetIds = [...new Set([...targetIds, ...(admins ?? []).map((a) => a.id)])];
    }

    if (targetIds.length === 0) {
      return jsonResponse({ sent: 0, reason: "no target users" });
    }

    const { data: tokens } = await admin
      .from("device_tokens")
      .select("token")
      .in("user_id", targetIds);

    const projectId = Deno.env.get("FCM_PROJECT_ID");
    const accessToken = Deno.env.get("FCM_ACCESS_TOKEN");
    if (!projectId || !accessToken) {
      return jsonResponse(
        {
          queued: tokens?.length ?? 0,
          warning: "Push delivery secrets are not configured.",
        },
        200,
      );
    }

    let sent = 0;
    const staleTokens: string[] = [];

    for (const row of tokens ?? []) {
      const controller = new AbortController();
      const timeout = setTimeout(() => controller.abort(), 8000);
      try {
        const res = await fetch(
          `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
          {
            method: "POST",
            signal: controller.signal,
            headers: {
              Authorization: `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                token: row.token,
                notification: { title, body },
              },
            }),
          },
        );
        if (res.ok) {
          sent++;
        } else if (res.status === 404 || res.status === 410) {
          staleTokens.push(row.token);
        }
      } catch (err) {
        console.error("FCM send failed:", String(err));
      } finally {
        clearTimeout(timeout);
      }
    }

    if (staleTokens.length > 0) {
      await admin.from("device_tokens").delete().in("token", staleTokens);
    }

    return jsonResponse({ sent, total: tokens?.length ?? 0 });
  } catch (e) {
    console.error("send-push unexpected error:", String(e));
    return jsonResponse({ error: "Could not dispatch notifications." }, 500);
  }
});
