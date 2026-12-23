// Supabase Edge Function: Dispatch FCM push notifications to saved device tokens.
// Deploy with:
//   supabase functions deploy send-push
//   supabase secrets set FCM_PROJECT_ID=your-project FCM_ACCESS_TOKEN=your-oauth-token
//
// Body: { user_ids?: string[], notify_admins?: boolean, title: string, body: string }

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response("Method Not Allowed", { status: 405 });
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { user_ids, notify_admins, title, body } = await req.json();
  if (!title || !body) {
    return Response.json({ error: "title and body are required" }, { status: 400 });
  }

  let targetIds: string[] = Array.isArray(user_ids) ? user_ids : [];
  if (notify_admins) {
    const { data: admins } = await supabase
      .from("profiles")
      .select("id")
      .eq("role", "admin");
    targetIds = [...new Set([...targetIds, ...(admins ?? []).map((a) => a.id)])];
  }

  if (targetIds.length === 0) {
    return Response.json({ sent: 0, reason: "no target users" });
  }

  const { data: tokens } = await supabase
    .from("device_tokens")
    .select("token")
    .in("user_id", targetIds);

  const projectId = Deno.env.get("FCM_PROJECT_ID");
  const accessToken = Deno.env.get("FCM_ACCESS_TOKEN");
  if (!projectId || !accessToken) {
    return Response.json(
      { queued: tokens?.length ?? 0, warning: "Set FCM_PROJECT_ID & FCM_ACCESS_TOKEN secrets to enable live delivery." },
      { status: 200 },
    );
  }

  let sent = 0;
  for (const row of tokens ?? []) {
    const res = await fetch(
      `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
      {
        method: "POST",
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
    if (res.ok) sent++;
  }

  return Response.json({ sent, total: tokens?.length ?? 0 });
});
