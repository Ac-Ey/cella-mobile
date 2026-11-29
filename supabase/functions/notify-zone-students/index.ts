// Database webhook target for INSERT or UPDATE on public.campus_zones.
// Sends an FCM v1 heads-up to students whose last known coordinates
// fall inside the zone. Requires FIREBASE_SERVICE_ACCOUNT and the
// service role key supplied to Edge Functions.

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

type ZoneRecord = {
  id?: unknown
  name?: unknown
  risk_level?: unknown
  center_lat?: unknown
  center_lng?: unknown
  latitude?: unknown
  longitude?: unknown
  radius?: unknown
}

function asNumber(value: unknown): number | null {
  if (typeof value === "number" && Number.isFinite(value)) return value
  if (typeof value === "string" && value.trim()) {
    const parsed = Number(value)
    return Number.isFinite(parsed) ? parsed : null
  }
  return null
}

function haversineMeters(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number,
): number {
  const earth = 6371000
  const toRad = (degrees: number) => (degrees * Math.PI) / 180
  const dLat = toRad(lat2 - lat1)
  const dLng = toRad(lng2 - lng1)
  const a = Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) ** 2
  return 2 * earth * Math.asin(Math.min(1, Math.sqrt(a)))
}

function zoneFromPayload(payload: Record<string, unknown>): ZoneRecord {
  const record = payload.record
  if (record && typeof record === "object") return record as ZoneRecord
  return payload as ZoneRecord
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", {
      headers: {
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Headers":
          "authorization, x-client-info, apikey, content-type",
      },
    })
  }

  try {
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    const authorization = req.headers.get("Authorization") ?? ""
    if (!serviceKey || authorization !== `Bearer ${serviceKey}`) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      })
    }

    if (!Deno.env.get("FIREBASE_SERVICE_ACCOUNT")) {
      return new Response(
        JSON.stringify({ error: "FIREBASE_SERVICE_ACCOUNT is not set" }),
        { status: 500, headers: { "Content-Type": "application/json" } },
      )
    }

    const payload = await req.json()
    const zone = zoneFromPayload(
      payload && typeof payload === "object" ? payload : {},
    )
    const centerLat = asNumber(zone.center_lat) ?? asNumber(zone.latitude)
    const centerLng = asNumber(zone.center_lng) ?? asNumber(zone.longitude)
    const radius = asNumber(zone.radius)
    const name = String(zone.name ?? "").trim() || "Campus zone"
    const risk = String(zone.risk_level ?? "").trim() || "Monitored"
    if (centerLat == null || centerLng == null || radius == null || radius <= 0) {
      return new Response(JSON.stringify({ sent: 0 }), {
        headers: { "Content-Type": "application/json" },
      })
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      serviceKey,
    )
    const { data: profiles, error } = await supabase
      .from("profiles")
      .select("fcm_token, last_lat, last_lng")
      .not("fcm_token", "is", null)
      .not("last_lat", "is", null)
      .not("last_lng", "is", null)
    if (error) throw error

    const tokens = [
      ...new Set(
        (profiles ?? [])
          .filter((row: {
            fcm_token?: string | null
            last_lat?: unknown
            last_lng?: unknown
          }) => {
            const lat = asNumber(row.last_lat)
            const lng = asNumber(row.last_lng)
            if (!row.fcm_token || lat == null || lng == null) return false
            return haversineMeters(centerLat, centerLng, lat, lng) <= radius
          })
          .map((row: { fcm_token?: string | null }) => row.fcm_token)
          .filter((token): token is string => Boolean(token)),
      ),
    ]
    if (tokens.length === 0) {
      return new Response(JSON.stringify({ sent: 0 }), {
        headers: { "Content-Type": "application/json" },
      })
    }

    const title = `Entered ${name}`
    const body = `${risk} zone. Campus security monitoring is active.`
    let sent = 0
    for (let index = 0; index < tokens.length; index += 500) {
      const batch = tokens.slice(index, index + 500)
      const response = await admin.messaging().sendEachForMulticast({
        tokens: batch,
        notification: { title, body },
        android: {
          priority: "high",
          notification: {
            channel_id: "cella_geofence_alerts_v2",
            channelId: "cella_geofence_alerts_v2",
            sound: "default",
          },
        },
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
