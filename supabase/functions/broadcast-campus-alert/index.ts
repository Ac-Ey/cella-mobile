// Database Webhook target for INSERT on public.recent_alerts.
// Deploy, then in Supabase add a webhook:
//   table recent_alerts, event INSERT, type HTTP,
//   URL <project>/functions/v1/broadcast-campus-alert
// Requires FIREBASE_SERVICE_ACCOUNT (same secret as send-notification).
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided to Edge Functions.

// @ts-ignore: Deno URL import
import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
// @ts-ignore: Deno URL import
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"
// @ts-ignore: Deno npm import
import admin from "npm:firebase-admin@11.11.0"

if (!admin.apps.length) {
  // @ts-ignore: Deno global
  const serviceAccountStr = Deno.env.get("FIREBASE_SERVICE_ACCOUNT")
  if (serviceAccountStr) {
    admin.initializeApp({
      credential: admin.credential.cert(JSON.parse(serviceAccountStr)),
    })
  }
}

serve(async (req: Request) => {
  try {
    const payload = await req.json()
    const record = payload.record ?? {}
    const title = String(record.title || record.alert_type || "Campus Alert")
    const body = String(record.description || record.subtitle || "")

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
    )
    const { data: profiles, error } = await supabase
      .from("profiles")
      .select("fcm_token")
      .not("fcm_token", "is", null)
    if (error) throw error

    const tokens = [
      ...new Set(
        (profiles ?? [])
          .map((row: { fcm_token?: string | null }) => row.fcm_token)
          .filter((token): token is string => Boolean(token)),
      ),
    ]
    if (tokens.length == 0) {
      return new Response(JSON.stringify({ sent: 0 }), {
        headers: { "Content-Type": "application/json" },
      })
    }

    let sent = 0
    for (let index = 0; index < tokens.length; index += 500) {
      const batch = tokens.slice(index, index + 500)
      const response = await admin.messaging().sendEachForMulticast({
        tokens: batch,
        notification: { title, body },
        data: {
          alert_type: String(record.alert_type ?? title),
          title,
          description: body,
        },
        android: {
          priority: "high",
          notification: {
            channel_id: "cella_critical_alerts",
            channelId: "cella_critical_alerts",
            sound: "default",
          },
        },
        apns: { payload: { aps: { sound: "default" } } },
      })
      sent += response.successCount
    }

    return new Response(JSON.stringify({ sent }), {
      headers: { "Content-Type": "application/json" },
    })
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err)
    return new Response(JSON.stringify({ error: message }), {
      status: 400,
      headers: { "Content-Type": "application/json" },
    })
  }
})
