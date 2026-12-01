// Sends waiting rows of public.notifications to the users' phones through
// Firebase Cloud Messaging (HTTP v1).
//
// Deploy with "Verify JWT" off: the database wakes this function after
// queuing notifications, and the call carries nothing secret. Calling it
// only sends what is already waiting.
//
// Secrets (Edge Functions > Secrets):
//   FCM_SERVICE_ACCOUNT  the whole JSON of a Firebase service account key
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase.

import { createClient } from "npm:@supabase/supabase-js@2";

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
};

type Waiting = {
  id: number;
  user_id: string;
  khatma_id: string | null;
  title: string;
  body: string;
  tokens: string[];
};

const db = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
);

let cachedToken: { value: string; expires: number } | null = null;

function base64url(data: ArrayBuffer | string): string {
  const bytes = typeof data === "string"
    ? new TextEncoder().encode(data)
    : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

// OAuth access token for FCM, from a JWT signed with the service account.
async function accessToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.expires > now + 60) return cachedToken.value;

  const pem = sa.private_key
    .replace(/-----[^-]+-----/g, "")
    .replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const header = base64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = base64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(`${header}.${claims}`),
  );
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${header}.${claims}.${base64url(signature)}`,
    }),
  });
  if (!res.ok) throw new Error(`token: ${res.status} ${await res.text()}`);
  const json = await res.json();
  cachedToken = { value: json.access_token, expires: now + json.expires_in };
  return json.access_token;
}

async function send(
  sa: ServiceAccount,
  token: string,
  n: Waiting,
): Promise<"ok" | "gone" | "failed"> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${await accessToken(sa)}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: n.title, body: n.body },
          data: n.khatma_id ? { khatma_id: n.khatma_id } : {},
          android: {
            priority: "high",
            notification: { channel_id: "khatma_updates" },
          },
        },
      }),
    },
  );
  if (res.ok) return "ok";
  const text = await res.text();
  // The app was removed or the token replaced: forget it.
  if (res.status === 404 || text.includes("UNREGISTERED")) return "gone";
  console.error(`send ${n.id}: ${res.status} ${text}`);
  return "failed";
}

Deno.serve(async () => {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return new Response("FCM_SERVICE_ACCOUNT is not set", { status: 500 });
  const sa = JSON.parse(raw) as ServiceAccount;

  let sent = 0;
  // Keep going while the database hands out more (200 at a time).
  for (let batch = 0; batch < 10; batch++) {
    const { data, error } = await db.rpc("take_notifications");
    if (error) return new Response(error.message, { status: 500 });
    const waiting = (data ?? []) as Waiting[];
    if (waiting.length === 0) break;

    const gone: string[] = [];
    await Promise.all(waiting.flatMap((n) =>
      n.tokens.map(async (t) => {
        const r = await send(sa, t, n);
        if (r === "ok") sent++;
        if (r === "gone") gone.push(t);
      })
    ));
    if (gone.length > 0) {
      await db.from("push_tokens").delete().in("token", gone);
    }
  }
  return Response.json({ sent });
});
