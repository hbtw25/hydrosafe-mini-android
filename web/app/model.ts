export type Reading = {
  time: number;
  levelPercent: number | null;
  flowHz: number;
  pumpOn: boolean;
  automatic: boolean;
  distanceCm: number | null;
  direct?: boolean;
  timedManual?: boolean;
  pulses: number;
  fault: string;
};
export const clock = (d: number, seconds = false) =>
  new Date(d)
    .toLocaleTimeString("id-ID", {
      hour: "2-digit",
      minute: "2-digit",
      second: seconds ? "2-digit" : undefined,
      timeZone: "Asia/Jakarta",
    })
    .replaceAll(".", ":");
export const date = (d: number) =>
  new Date(d).toLocaleDateString("id-ID", {
    weekday: "long",
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "Asia/Jakarta",
  });
export function fake(
  time: number,
  level: number,
  pumpOn: boolean,
  automatic = true,
): Reading {
  return {
    time,
    levelPercent: level,
    flowHz: pumpOn
      ? Math.round(174 + 8 * Math.sin(time / 3700) + 4 * Math.sin(time / 806))
      : 0,
    automatic,
    pumpOn,
    fault: "TIDAK ADA",
    pulses: 0,
    distanceCm: 21.4 - level * 0.164,
  };
}
export function seed(now: number) {
  return Array.from({ length: 2881 }, (_, i) => {
    const t = i - 2880;
    const p = (((t + 43) % 124) + 124) % 124;
    const on = p < 60;
    const level = on ? 9 + (88 * p) / 60 : 97 - (88 * (p - 60)) / 64;
    return fake(
      now + t * 30000,
      Math.round(
        Math.max(
          9,
          Math.min(
            97,
            level + Math.sin(p * 0.41) * 1.6 + Math.sin(p * 0.2) * 3.5,
          ),
        ),
      ),
      on,
    );
  });
}
export function events(rows: Reading[]) {
  return rows
    .flatMap((r, i) => {
      const prev = rows[i - 1];
      const list: { time: number; title: string; type: string }[] = [];
      const add = (title: string, type: string) =>
        list.push({ time: r.time, title, type });
      if (!prev || r.time - prev.time > 60000) add("Sistem terhubung", "wifi");
      if (prev && prev.automatic !== r.automatic)
        add(r.automatic ? "Mode otomatis aktif" : "Mode manual aktif", "mode");
      if (prev?.fault !== r.fault && (prev || r.fault !== "TIDAK ADA"))
        add(
          r.fault === "TIDAK ADA" ? "Sensor kembali normal" : r.fault,
          "fault",
        );
      if (prev && prev.pumpOn !== r.pumpOn)
        add(
          r.pumpOn ? "Pompa menyala" : "Pompa berhenti",
          r.pumpOn ? "on" : "off",
        );
      if (prev?.levelPercent != null && r.levelPercent !== null) {
        for (const n of [10, 50, 97])
          if (
            (prev.levelPercent < n && r.levelPercent >= n && n !== 10) ||
            (prev.levelPercent >= n && r.levelPercent < n && n === 10)
          )
            add(
              n === 10
                ? "Level air di bawah 10%"
                : "Level air mencapai " + n + "%",
              "level",
            );
      }
      return list;
    })
    .reverse();
}
