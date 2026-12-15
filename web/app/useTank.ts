import { useState, useEffect, useRef } from "react";
import { type Reading, seed, fake } from "./model";
export function useTank() {
  const [now, setNow] = useState(0),
    [live, setLive] = useState(false),
    [retry, setRetry] = useState(0);
  const [sim, setSim] = useState<Reading[]>([]),
    [readings, setReadings] = useState<Reading[]>([]);
  const [err, error] = useState(""),
    [loading, load] = useState(false);
  const [toast, notify] = useState(""),
    [busy, setBusy] = useState(false);
  const until = useRef(0);
  useEffect(() => {
    const start = Date.now();
    setNow(start);
    setSim(seed(start));
    setLive(localStorage.source === "device");
    const id = setInterval(() => {
      const t = Date.now();
      setNow(t);
      const limit = until.current;
      setSim((rows) => {
        const r = rows.at(-1)!;
        if (t - r.time < 4900 && !(r.pumpOn && !r.automatic)) return rows;
        const level = Math.min(
          97,
          Math.max(
            0,
            r.levelPercent! +
              (r.pumpOn ? 0.05 : -0.046) * Math.min(10, (t - r.time) / 1000),
          ),
        );
        const on =
          level < 97 && (r.automatic ? level < 10 || r.pumpOn : t < limit);
        return [
          ...rows.filter((x) => x.time > t - 86400000),
          fake(t, level, on, r.automatic),
        ];
      });
    }, 1000);
    return () => clearInterval(id);
  }, []);
  useEffect(() => {
    if (toast) {
      const id = setTimeout(() => notify(""), 4100);
      return () => clearTimeout(id);
    }
  }, [toast]);
  useEffect(() => {
    if (!live) return;
    let active = true,
      timer: number,
      since = 0;
    load(true);
    error("");
    setReadings([]);
    async function poll() {
      try {
        const res = await fetch("/api/tank?since=" + since, {
          signal: AbortSignal.timeout(7000),
          cache: "no-store",
        });
        if (res.status === 403) throw Error("Masuk dengan akun pemilik situs.");
        if (!res.ok) throw Error();
        const { items, now }: { items: Reading[]; now: number } =
          await res.json();
        if (!active) return;
        error("");
        if (items.length) since = items.at(-1)!.time;
        setReadings((old) => [
          ...old.filter((r) => r.time > now - 86400000),
          ...items,
        ]);
      } catch (e) {
        if (active)
          error(
            e instanceof Error && e.message.startsWith("Masuk")
              ? e.message
              : "Gagal memuat data perangkat. Periksa koneksi internet.",
          );
      } finally {
        if (active) {
          load(false);
          timer = window.setTimeout(poll, 2500);
        }
      }
    }
    poll();
    return () => {
      active = false;
      clearTimeout(timer);
    };
  }, [live, retry]);
  const rows = live ? readings : sim,
    r = rows.at(-1);
  const stale = live && (!r || now - r.time > 10000 || !!err);
  async function act(action: string) {
    if (stale || busy || !r) return;
    if (!live) {
      const t = Date.now();
      if (action === "1") until.current = t + 3000;
      setSim((old) => [
        ...old,
        fake(
          t,
          r.levelPercent!,
          action === "1" ||
            (action === "a" && (r.pumpOn || r.levelPercent! < 10)),
          action === "a",
        ),
      ]);
      notify(
        action === "a"
          ? "Mode otomatis aktif"
          : action === "1"
            ? "Simulasi pompa selama 3 detik"
            : "Pompa berhenti • Mode manual",
      );
      return;
    }
    setBusy(true);
    try {
      const res = await fetch("/api/tank", {
        method: "POST",
        headers: { "Content-Type": "application/json", "X-HydroSafe": "mini" },
        body: JSON.stringify({ action }),
        signal: AbortSignal.timeout(6000),
      });
      notify(await res.json());
    } catch {
      notify("Perintah belum terkonfirmasi. Periksa pompa.");
    } finally {
      setBusy(false);
    }
  }
  return {
    live,
    now,
    rows,
    r,
    stale,
    err,
    loading,
    act,
    busy,
    toast,
    notify,
    reconnect: () => setRetry((v) => v + 1),
    switchMode: (v: boolean) => {
      localStorage.source = v ? "device" : "demo";
      setLive(v);
      error("");
      load(v);
    },
  };
}
