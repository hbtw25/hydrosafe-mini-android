import { env } from "cloudflare:workers";
import { z } from "zod";
export const dynamic = "force-dynamic";
const sample = z.object({
  levelPercent: z.number().min(0).max(100).nullable(),
  distanceCm: z.number().nonnegative().nullable(),
  flowHz: z.number().nonnegative(),
  pulses: z.number().nonnegative(),
  pumpOn: z.boolean(),
  automatic: z.boolean(),
  direct: z.boolean().optional(),
  timedManual: z.boolean().optional(),
  fault: z.string().max(60),
});
function reply(value: unknown, status = 200) {
  return Response.json(value, {
    status,
    headers: { "Cache-Control": "no-store" },
  });
}
function operator(req: Request) {
  return (
    !!req.headers.get("oai-authenticated-user-id") ||
    (process.env.NODE_ENV === "development" &&
      new URL(req.url).hostname === "127.0.0.1")
  );
}
// Keep this Site owner-private. Sites verifies and consumes the service
// bearer before dispatch. Client headers only distinguish native from browser traffic.
function nativeClient(req: Request) {
  return (
    req.headers.get("X-HydroSafe-Client") === "android" &&
    req.headers.get("X-HydroSafe") === "mini" &&
    !req.headers.has("oai-authenticated-user-id") &&
    !req.headers.has("origin") &&
    !req.headers.has("sec-fetch-site")
  );
}
export async function GET(req: Request) {
  if (!operator(req) && !nativeClient(req))
    return reply("Masuk dengan akun pemilik.", 403);
  const since = Number(new URL(req.url).searchParams.get("since")) || 0;
  const now = Date.now();
  const { results } = await env.DB.prepare(
    "SELECT time,data FROM readings WHERE time>? ORDER BY time ASC",
  )
    .bind(Math.max(since, now - 86400000))
    .all<{ time: number; data: string }>();
  return reply({
    now,
    items: results.map((r) => ({ ...JSON.parse(r.data), time: r.time })),
  });
}
export async function POST(req: Request) {
  if (req.headers.get("X-HydroSafe") !== "mini")
    return reply("Permintaan tidak valid", 403);
  const body = (await req.json().catch(() => null)) as any;
  const db = env.DB,
    now = Date.now();
  if (body?.action) {
    if (
      !nativeClient(req) &&
      (!operator(req) || req.headers.get("Sec-Fetch-Site") !== "same-origin")
    )
      return reply("Masuk kembali dengan akun pemilik.", 403);
    if (!["a", "0", "1"].includes(body.action))
      return reply("Perintah tidak valid", 400);
    const last = await db
      .prepare("SELECT time,data FROM readings ORDER BY time DESC LIMIT 1")
      .first<{ time: number; data: string }>();
    if (!last || now - last.time > 9000)
      return reply("Perangkat terputus", 409);
    const state = JSON.parse(last.data);
    if (
      body.action !== "0" &&
      (state.fault !== "TIDAK ADA" ||
        state.levelPercent === null ||
        (body.action === "1" &&
          (!state.timedManual ||
            state.pumpOn ||
            state.automatic ||
            state.levelPercent >= 97)))
    )
      return reply("Periksa mode dan sensor terlebih dahulu", 409);
    await db
      .prepare("INSERT OR REPLACE INTO commands VALUES(1,?,?)")
      .bind(body.action, now + 5000)
      .run();
    return reply("Perintah dikirim. Menunggu data ESP32.");
  }
  // Owner-private Sites dispatch authenticates the service token. Reject browser writes here.
  if (req.headers.has("oai-authenticated-user-id") || req.headers.has("origin"))
    return reply("Khusus perangkat", 403);
  const parsed = sample.safeParse(body);
  if (!parsed.success) return reply("Data tidak valid", 400);
  // Validate simulator traffic without writing readings or consuming commands.
  if (req.headers.get("X-HydroSafe-Probe") === "validate") {
    return reply({ action: null, remaining: 0, valid: true });
  }
  const data = JSON.stringify(parsed.data);
  // Preserve transitions and one snapshot per 30 s, plus the most recent reading.
  const [, , , pending] = await db.batch([
    db.prepare("DELETE FROM readings WHERE time<?").bind(now - 86400000),
    db
      .prepare(
        `DELETE FROM readings WHERE time=(SELECT max(time) FROM readings)
    AND time/30000=? AND json_extract(data,'$.pumpOn')=? AND json_extract(data,'$.automatic')=? AND json_extract(data,'$.fault')=?`,
      )
      .bind(
        Math.floor(now / 30000),
        Number(parsed.data.pumpOn),
        Number(parsed.data.automatic),
        parsed.data.fault,
      ),
    db.prepare("INSERT OR REPLACE INTO readings VALUES(?,?)").bind(now, data),
    db.prepare("DELETE FROM commands WHERE id=1 RETURNING action,expires"),
  ]);
  const cmd = pending.results[0] as
    { action: string; expires: number } | undefined;
  return reply({
    action: cmd && cmd.expires > now ? cmd.action : null,
    remaining: cmd ? cmd.expires - now : 0,
  });
}
