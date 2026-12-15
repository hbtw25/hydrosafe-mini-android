// Builds a separate sketch outside the web repository. Never modifies Wi-Fi configuration.
import { readFile, mkdir, writeFile } from "node:fs/promises";
import { resolve } from "node:path";
const src = process.argv[2],
  dir = resolve(process.argv[3] || "../hydrosafe_timed");
if (!src || !dir.endsWith("hydrosafe_timed"))
  throw Error(
    "node prepare-firmware.mjs path/to/hydrosafe.ino ../hydrosafe_timed",
  );
let code = await readFile(src, "utf8");
for (const [from, to] of [
  [
    "control.startManual(now,count,level)",
    "control.manualTest(now,count,std::isfinite(level),level)",
  ],
  ['{\\"distanceCm\\":%s', '{\\"timedManual\\":true,\\"distanceCm\\":%s'],
]) {
  if (code.split(from).length !== 2 || !code.includes("MANUAL_TEST_MS=3000"))
    throw Error("Versi firmware tidak cocok");
  code = code.replace(from, to);
}
await mkdir(dir);
await writeFile(resolve(dir, "hydrosafe_timed.ino"), code);
await writeFile(
  resolve(dir, "dashboard_page.h"),
  '#pragma once\nstatic const char DASHBOARD_HTML[] = "<meta charset=utf-8>HydroSafe Mini - <a href=/api/status>Status sensor</a>";\n',
);
console.log("Salin wifi_config.h milik kelompok ke", dir, "sebelum kompilasi.");
