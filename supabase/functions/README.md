# FORGE Supabase Edge Functions

This directory contains all FORGE serverless Edge Functions.

## Functions

| Name | Trigger | Purpose |
|---|---|---|
| `send-push-notification` | DB Webhook on `notifications` INSERT | Sends FCM push notification to target user |

## Deployment

```bash
# Install Supabase CLI
npm install -g supabase

# Login
supabase login

# Link to your project
supabase link --project-ref kkqpyrqrpijdtxapbupo

# Set your FCM server key (from Firebase Console > Project Settings > Cloud Messaging)
supabase secrets set FCM_SERVER_KEY=<your_legacy_fcm_server_key>

# Deploy the push notification function
supabase functions deploy send-push-notification
```

## Setting Up the Database Webhook

After deploying, wire the Edge Function to fire on notification inserts:

1. Go to **Supabase Dashboard → Database → Webhooks**
2. Click **Create a new hook**
3. Set:
   - **Name:** `forge_push_on_notification`
   - **Table:** `notifications`
   - **Events:** `INSERT`
   - **Webhook URL:** `https://kkqpyrqrpijdtxapbupo.supabase.co/functions/v1/send-push-notification`
   - **HTTP Method:** `POST`
   - **Headers:** `Authorization: Bearer <your_service_role_key>`

> **Note:** FCM Legacy API keys are from Firebase Console → Project Settings → Cloud Messaging → Cloud Messaging API (Legacy).
