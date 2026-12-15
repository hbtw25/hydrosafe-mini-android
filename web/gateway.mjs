// Run on a laptop on the same Wi-Fi as the ESP32. Node 22+
import { isIPv4 } from "node:net";
import { setTimeout as pause } from "node:timers/promises";
const ip = process.env.ESP_IP,
  token = process.env.SITE_TOKEN;
const site =
  process.env.LOCAL_TEST === "1"
    ? "http://127.0.0.1:5173"
    : "https://hydrosafe-mini-iot.stephen-rubi-7906.chatgpt.site";
if (!ip || !isIPv4(ip) || (!token && !site.startsWith("http:")))
  throw Error("Isi ESP_IP dan SITE_TOKEN terlebih dahulu.");
async function request(url, opts = {}) {
  const r = await fetch(url, {
    ...opts,
    signal: AbortSignal.timeout(2500),
    redirect: "error",
  });
  if (!r.ok) throw Error("HTTP " + r.status + " " + new URL(url).hostname);
  return r;
}
const base = "http://" + ip + "/api/";
async function send(action) {
  await request(base + "pump", {
    method: "POST",
    headers: { "X-HydroSafe": "pump" },
    body: action,
  });
  console.log(new Date().toLocaleTimeString(), "Pompa", action);
}
let online = false;
while (true) {
  try {
    const state = await (await request(base + "status")).json();
    const start = Date.now();
    const { action, remaining } = await (
      await request(site + "/api/tank", {
        method: "POST",
        headers: {
          "X-HydroSafe": "mini",
          "Content-Type": "application/json",
          "OAI-Sites-Authorization": "Bearer " + token,
        },
        body: JSON.stringify(state),
      })
    ).json();
    if (!online) {
      console.log("Gateway terhubung");
      online = true;
    }
    if (
      action === "1" &&
      state.timedManual === true &&
      !state.automatic &&
      !state.pumpOn &&
      remaining > Date.now() - start
    ) {
      await send("1");
      await pause(250);
      continue;
    } else if (
      action === "0" ||
      (action === "a" && remaining > Date.now() - start)
    )
      await send(action);
  } catch (e) {
    online = false;
    console.error(e.message);
  }
  await pause(2000);
}
