// FORGE Brotherhood — Supabase Edge Function: send-push-notification
// Triggered by Supabase Database webhook on INSERT into the notifications table.
// Looks up the target user's fcm_token from profiles and sends a Firebase FCM push.
//
// Deploy with:  supabase functions deploy send-push-notification
// Set secret:   supabase secrets set FCM_SERVER_KEY=<your_fcm_legacy_key>

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const FCM_URL = "https://fcm.googleapis.com/fcm/send";

serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  let payload: Record<string, unknown>;
  try {
    payload = await req.json();
  } catch {
    return new Response("Invalid JSON", { status: 400 });
  }

  // Webhook payload from Supabase: { type: "INSERT", record: {...} }
  const record = (payload?.record ?? payload) as Record<string, unknown>;

  const userId = record?.user_id as string | undefined;
  const title = record?.title as string | undefined;
  const body = record?.body as string | undefined;

  if (!userId || !title) {
    return new Response("Missing user_id or title", { status: 400 });
  }

  // Retrieve the FCM token for this user from Supabase
  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const supabaseKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const fcmKey = Deno.env.get("FCM_SERVER_KEY") ?? "";

  if (!fcmKey) {
    console.error("[send-push-notification] FCM_SERVER_KEY secret not set.");
    return new Response("Server misconfiguration", { status: 500 });
  }

  const profileRes = await fetch(
    `${supabaseUrl}/rest/v1/profiles?id=eq.${userId}&select=fcm_token`,
    {
      headers: {
        apikey: supabaseKey,
        Authorization: `Bearer ${supabaseKey}`,
      },
    }
  );

  if (!profileRes.ok) {
    console.error("[send-push-notification] Failed to fetch profile:", await profileRes.text());
    return new Response("Profile lookup failed", { status: 500 });
  }

  const profiles = await profileRes.json() as Array<{ fcm_token?: string }>;
  const fcmToken = profiles?.[0]?.fcm_token;

  if (!fcmToken) {
    // User has no registered push token; silently succeed (expected for desktop users)
    return new Response(JSON.stringify({ sent: false, reason: "no_token" }), {
      headers: { "Content-Type": "application/json" },
    });
  }

  // Send push via Firebase Cloud Messaging (Legacy API)
  const fcmRes = await fetch(FCM_URL, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `key=${fcmKey}`,
    },
    body: JSON.stringify({
      to: fcmToken,
      notification: {
        title: title,
        body: body ?? "",
        sound: "default",
        android_channel_id: "forge_brotherhood",
      },
      data: {
        type: record?.type ?? "generic",
        actor_id: record?.actor_id ?? "",
        resource_id: record?.resource_id ?? "",
        click_action: "FLUTTER_NOTIFICATION_CLICK",
      },
      priority: "high",
    }),
  });

  const fcmJson = await fcmRes.json();

  if (fcmJson.failure > 0) {
    console.warn("[send-push-notification] FCM delivery failed:", JSON.stringify(fcmJson));
  }

  return new Response(JSON.stringify({ sent: true, fcm: fcmJson }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
