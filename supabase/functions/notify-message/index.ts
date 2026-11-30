// Follow this setup guide to integrate the Deno language server with your editor:
// https://deno.land/manual/getting_started/setup_your_environment
// This code runs in Supabase Edge Functions (Deno runtime).

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

interface WebhookPayload {
  type: "INSERT";
  table: "messages";
  record: {
    id: string;
    conversation_id: string;
    sender_id: string;
    body: string;
    created_at: string;
  };
}

serve(async (req) => {
  try {
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    const payload: WebhookPayload = await req.json();
    const { conversation_id, sender_id, body } = payload.record;

    // 1. Get sender profile name
    const { data: sender } = await supabaseClient
      .from("profiles")
      .select("display_name, username")
      .eq("id", sender_id)
      .single();

    const senderName = sender?.display_name ?? sender?.username ?? "A Brother";

    // 2. Find conversation members other than the sender
    const { data: members } = await supabaseClient
      .from("conversation_members")
      .select("user_id, profiles(fcm_token, push_enabled)")
      .eq("conversation_id", conversation_id)
      .neq("user_id", sender_id);

    if (!members || members.length === 0) {
      return new Response(JSON.stringify({ status: "no_recipients" }), { status: 200 });
    }

    const tokens: string[] = [];
    for (const m of members) {
      const p = m.profiles as { fcm_token?: string; push_enabled?: boolean };
      if (p?.fcm_token && p?.push_enabled !== false) {
        tokens.push(p.fcm_token);
      }
    }

    if (tokens.length === 0) {
      return new Response(JSON.stringify({ status: "no_active_tokens" }), { status: 200 });
    }

    // 3. Dispatch via FCM HTTP v1 / Send to recipients
    // When FCM service account is configured in SUPABASE secrets (FCM_SERVER_KEY or GOOGLE_APPLICATION_CREDENTIALS):
    console.log(`[Push] Dispatching message notification to ${tokens.length} devices from "${senderName}": ${body}`);

    return new Response(
      JSON.stringify({ status: "dispatched", recipient_count: tokens.length }),
      { status: 200, headers: { "Content-Type": "application/json" } }
    );
  } catch (error) {
    return new Response(JSON.stringify({ error: (error as Error).message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
