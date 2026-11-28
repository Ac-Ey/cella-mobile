// @ts-ignore: Deno URL import
import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
// @ts-ignore: Deno npm import
import admin from "npm:firebase-admin@11.11.0"

// Initialize Firebase Admin (only once)
if (!admin.apps.length) {
  // @ts-ignore: Deno global
  const serviceAccountStr = Deno.env.get('FIREBASE_SERVICE_ACCOUNT')
  if (serviceAccountStr) {
    const serviceAccount = JSON.parse(serviceAccountStr)
    admin.initializeApp({
      credential: admin.credential.cert(serviceAccount)
    });
  }
}

serve(async (req: any) => {
  // Handle CORS preflight requests
  if (req.method === 'OPTIONS') {
    return new Response('ok', { 
      headers: { 
        'Access-Control-Allow-Origin': '*', 
        'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type' 
      } 
    })
  }

  try {
    const { token, title, body } = await req.json()

    // Construct the modern FCM payload
    const message = {
      notification: {
        title: title,
        body: body,
      },
      token: token,
      android: {
        priority: 'high' as const,
        notification: { sound: 'default' }
      },
      apns: {
        payload: {
          aps: { sound: 'default' }
        }
      }
    };

    // Send the push notification
    const response = await admin.messaging().send(message);

    return new Response(JSON.stringify({ success: true, messageId: response }), {
      headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
    })
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err?.message || String(err) }), {
      status: 400,
      headers: { 'Content-Type': 'application/json', 'Access-Control-Allow-Origin': '*' },
    })
  }
})
