"use client";
import { useState, useEffect, useMemo, useRef } from "react";
import {
  LayoutDashboard,
  History,
  Cpu,
  Settings,
  Bell,
  CalendarDays,
  Clock3,
  ChevronDown,
  Download,
  FlaskConical,
  Radio,
  Waves,
  Fan,
  Power,
  SlidersHorizontal,
  Wifi,
  Droplet,
  TriangleAlert,
  X,
  RefreshCw,
  Activity,
  Hand,
  Check,
  ArrowUpFromLine,
  ArrowDownToLine,
} from "lucide-react";
import { Tank } from "./Tank";
import { Chart } from "./Chart";
import { useTank } from "./useTank";
import { events, clock, date, type Reading } from "./model";
const nav = ["Dashboard", "Riwayat", "Perangkat", "Pengaturan"];
const icons = [LayoutDashboard, History, Cpu, Settings];
const num = (v: number | null | undefined, d = 1) =>
  v == null
    ? "—"
    : v.toLocaleString("id-ID", {
        maximumFractionDigits: d,
        minimumFractionDigits: d,
      });
function csv(rows: Reading[], live: boolean, k: number) {
  const content = [
    "Waktu ISO,Level (%),Jarak (cm),Frekuensi (Hz),Debit (L/min),Pompa,Mode,Gangguan",
    ...rows.map((r) =>
      [
        new Date(r.time).toISOString(),
        r.levelPercent?.toFixed(1),
        r.distanceCm?.toFixed(2),
        r.flowHz,
        k ? (r.flowHz / k).toFixed(2) : "",
        r.pumpOn ? "ON" : "OFF",
        r.automatic ? "Auto" : "Manual",
        r.fault.replace(/[^a-zA-Z ]/g, ""),
      ].join(","),
    ),
  ].join("\r\n");
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob([content], { type: "text/csv" }));
  a.download = "HydroSafe-" + (live ? "ESP32" : "Simulasi") + ".csv";
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}
function Spark({ rows }: { rows: Reading[] }) {
  const values = rows.slice(-36).map((r) => r.flowHz);
  const max = Math.max(...values, 1),
    min = Math.min(...values);
  const path = values
    .map(
      (v, i) =>
        (i ? "L" : "M") +
        i * 5 +
        " " +
        (v ? 34 - (27 * (v - min)) / (max - min || 1) : 45),
    )
    .join(" ");
  return (
    <svg
      viewBox="0 0 175 50"
      className="spark"
      preserveAspectRatio="none"
      aria-hidden="true"
    >
      <defs>
        <linearGradient id="spark" x2="0" y2="1">
          <stop stopColor="#0bcc92" stopOpacity=".27" />
          <stop offset="1" stopColor="#0bcc92" stopOpacity="0" />
        </linearGradient>
      </defs>
      <path d={path + " V50 H0Z"} fill="url(#spark)" />
      <path
        d={path}
        fill="none"
        stroke="#08b987"
        strokeWidth="2.4"
        strokeLinejoin="round"
      />
    </svg>
  );
}
function Feed({ items }: { items: ReturnType<typeof events> }) {
  return (
    <div className="feed">
      {!items.length && <p>Belum ada aktivitas.</p>}
      {items.map(({ type, time, title }, i) => {
        const Icon =
          {
            wifi: Wifi,
            mode: SlidersHorizontal,
            on: Power,
            off: Power,
            level: Droplet,
            fault: TriangleAlert,
          }[type] ?? Activity;
        return (
          <div className={"event " + type} key={time + title + i}>
            <span>
              <Icon size={17} />
            </span>
            <strong>{title}</strong>
            <time>{clock(time, true)}</time>
          </div>
        );
      })}
    </div>
  );
}
export default function Page() {
  const {
    r,
    rows,
    now,
    live,
    stale,
    loading,
    err,
    reconnect,
    act,
    busy,
    notify,
    toast,
    switchMode,
  } = useTank();
  const [tab, go] = useState(0),
    [modal, open] = useState(""),
    [seen, mark] = useState(0),
    [cap, capacity] = useState(20),
    [factor, calibrate] = useState(0),
    [filter, setFilter] = useState("all");
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    capacity(Number(localStorage.cap) || 20);
    calibrate(Number(localStorage.factor) || 0);
  }, []);
  useEffect(() => {
    if (modal) dialog.current?.showModal();
    else dialog.current?.close();
  }, [modal]);
  const list = useMemo(() => events(rows), [rows]);
  const level = r?.levelPercent,
    auto = r?.automatic,
    on = r?.pumpOn,
    k = live ? factor : 72;
  const fault = r && r.fault !== "TIDAK ADA";
  const locked = busy || stale || loading;
  const action = (a: string) => {
    if (live) open(a);
    else act(a);
  };
  const navigate = (i: number) => {
    go(i);
    window.scrollTo(0, 0);
    open("");
  };
  const status = loading
    ? "Memuat…"
    : stale
      ? "Terputus"
      : fault
        ? "Gangguan"
        : on
          ? "Menyala"
          : "Mati";
  const mode = (
    <label className="select source">
      {live ? <Radio /> : <FlaskConical />}
      <select
        aria-label="Sumber data"
        value={live ? "live" : "sim"}
        onChange={(e) => switchMode(e.target.value === "live")}
      >
        <option value="sim">Mode simulasi</option>
        <option value="live">ESP32 asli</option>
      </select>
      <ChevronDown />
    </label>
  );
  return (
    <>
      <header>
        <div className="wrap bar">
          <button className="brand" onClick={() => navigate(0)}>
            <img src="/favicon.svg" alt="" width={36} height={40} />
            Hydro<span>Safe</span>
          </button>
          <nav>
            {nav.map((n, i) => {
              const Icon = icons[i];
              return (
                <button
                  key={n}
                  aria-current={i === tab ? "page" : undefined}
                  onClick={() => navigate(i)}
                >
                  <Icon />
                  {n}
                </button>
              );
            })}
          </nav>
          <div className="account">
            <button
              aria-label="Notifikasi"
              className="bell"
              onClick={() => {
                mark(now);
                open("Notifikasi");
              }}
            >
              <Bell />
              {list[0]?.time > seen && <i />}
            </button>
            <b>HS</b>
          </div>
        </div>
      </header>
      <main className="wrap">
        <div className="heading row">
          <div>
            <h1>
              {
                [
                  "Ringkasan sistem",
                  "Riwayat aktivitas",
                  "Perangkat",
                  "Pengaturan",
                ][tab]
              }
            </h1>
            <div className="date">
              <CalendarDays />
              {now ? date(now) : "Memuat…"}
              <em />
              <Clock3 />
              {now ? clock(now, true) : "—"} WIB
            </div>
          </div>
          <div className="tools">
            {mode}
            {tab < 2 && (
              <button
                className="primary"
                disabled={!r}
                onClick={() => {
                  csv(rows, live, k);
                  notify("CSV sensor diunduh");
                }}
              >
                <Download />
                Ekspor CSV
              </button>
            )}
          </div>
        </div>
        {live && (loading || stale || fault) && (
          <div className="notice" role="status">
            {loading
              ? "Menghubungkan perangkat…"
              : err ||
                (!r
                  ? "Belum ada data. Periksa Wi-Fi ESP32 dan konfigurasi di menu Perangkat."
                  : stale
                    ? "Koneksi terputus. Menampilkan data terakhir pukul " +
                      clock(r.time, true) +
                      " WIB."
                    : r.fault)}
            {!loading && (
              <button onClick={reconnect}>
                <RefreshCw />
                Coba lagi
              </button>
            )}
          </div>
        )}
        {tab === 0 && (
          <div className="dashboard">
            <section className="hero card">
              <Tank level={level ?? null} />
              <h2>
                <Waves />
                Level air
              </h2>
              <div className="reading">
                {num(level, 0)}
                <span>%</span>
              </div>
              <div className="badge">
                <i />
                {stale
                  ? "Tidak terhubung"
                  : fault || level == null
                    ? "Sensor belum siap"
                    : level >= 97
                      ? "Penuh"
                      : level < 10
                        ? "Rendah"
                        : "Normal"}
              </div>
              <div className="metrics">
                <div>
                  Volume air
                  <strong>
                    {num(level == null ? null : (cap * level) / 100)}{" "}
                    <small>L</small>
                  </strong>
                </div>
                <div>
                  Jarak sensor
                  <strong>
                    {num(r?.distanceCm)} <small>cm</small>
                  </strong>
                </div>
              </div>
            </section>
            <section className="card pump">
              <div className="row">
                <h2>
                  <span className="tile">
                    <Fan className={on && !stale ? "spin" : ""} />
                  </span>
                  Kontrol pompa
                </h2>
                <div className={"badge " + (on && !stale ? "" : "off")}>
                  <i />
                  {status}
                </div>
              </div>
              <div className="segments">
                <button
                  disabled={locked || !!fault || level == null}
                  aria-pressed={!!auto}
                  onClick={() => !auto && action("a")}
                >
                  <RefreshCw />
                  Otomatis
                </button>
                <button
                  disabled={locked}
                  aria-pressed={auto === false}
                  onClick={() => auto && action("0")}
                >
                  <Hand />
                  Manual
                </button>
              </div>
              {auto === false ? (
                <button
                  className="primary test"
                  disabled={
                    locked ||
                    (!on &&
                      (!!fault ||
                        level == null ||
                        level >= 97 ||
                        (live && !r?.timedManual)))
                  }
                  onClick={() => action(on ? "0" : "1")}
                >
                  <Power />
                  {on
                    ? "Matikan pompa"
                    : live && !r?.timedManual
                      ? "Tes perlu pembaruan firmware"
                      : "Tes pompa 3 detik"}
                </button>
              ) : (
                <div className="threshold">
                  <span>
                    <ArrowDownToLine />
                    Nyala <b>&lt; 10%</b>
                  </span>
                  <em />
                  <span>
                    <ArrowUpFromLine />
                    Mati <b>≥ 97%</b>
                  </span>
                </div>
              )}
              <div className="flow row">
                <div>
                  <span>
                    <Activity />
                    {k ? "Debit air" : "Frekuensi aliran"}
                  </span>
                  <strong>
                    {num(r ? r.flowHz / (k || 1) : null, k ? 2 : 1)}{" "}
                    <small>{k ? "L/menit" : "Hz"}</small>
                  </strong>
                </div>
                {r && <Spark rows={rows} />}
              </div>
            </section>
            <Chart key={String(live)} rows={rows} k={k} />
            <section className="card recent">
              <div className="row">
                <h2>Aktivitas terbaru</h2>
                <button className="link" onClick={() => navigate(1)}>
                  Lihat semua
                </button>
              </div>
              <Feed items={list.slice(0, 5)} />
            </section>
          </div>
        )}
        {tab === 1 && (
          <section className="card">
            <div className="row">
              <h2>24 jam terakhir</h2>
              <label className="select">
                <select
                  aria-label="Jenis aktivitas"
                  value={filter}
                  onChange={(e) => setFilter(e.target.value)}
                >
                  <option value="all">Semua</option>
                  <option value="pump">Pompa</option>
                  <option value="level">Level air</option>
                  <option value="fault">Gangguan</option>
                </select>
                <ChevronDown />
              </label>
            </div>
            <Feed
              items={list.filter(
                (x) =>
                  filter === "all" ||
                  (filter === "pump"
                    ? ["on", "off", "mode"].includes(x.type)
                    : x.type === filter),
              )}
            />
          </section>
        )}
        {tab === 2 && (
          <div className="dashboard">
            <section className="card">
              <h2>
                <Cpu />
                HydroSafe Mini
              </h2>
              <p>
                {!live
                  ? "Simulasi berjalan di browser ini. Pilih ESP32 asli untuk melihat data perangkat."
                  : stale
                    ? "Menunggu koneksi ESP32."
                    : r?.direct
                      ? "ESP32 terhubung langsung melalui HTTPS."
                      : "Terhubung melalui gateway laptop."}
              </p>
              {[
                ["Pengendali", "ESP32 DOIT DevKit V1"],
                ["Sensor jarak", "HC-SR04 · GPIO 26 / 27"],
                ["Sensor aliran", "ZJ-S401 · GPIO 33"],
                ["Pompa", "DC 3–5 V · GPIO 23"],
                ["LCD 1602", "I²C · GPIO 21 / 22"],
                ["Data terakhir", r ? clock(r.time, true) + " WIB" : "—"],
              ].map(([a, b]) => (
                <div className="pair row" key={a}>
                  {a}
                  <b>{b}</b>
                </div>
              ))}
            </section>
            <section className="card">
              <h2>
                <Wifi />
                Koneksi internet
              </h2>
              <p>
                Gunakan firmware HydroSafeCloud agar ESP32 dapat mengirim data
                langsung lewat Wi-Fi 2,4 GHz.
              </p>
              <p>
                Saat pemasangan pertama, unggah firmware lewat USB lalu buka
                Setup.html dari paket firmware di Chrome atau Edge. Masukkan
                Wi-Fi dan token layanan privat.
              </p>
              <p>
                Pilih ESP32 asli dan pastikan waktu data terus berubah. Setelah
                itu, cukup gunakan catu daya mandiri dan Wi-Fi. Matikan gateway
                lama.
              </p>
              <p>
                Saat internet putus, kontrol lokal tetap berjalan. Kontrol jarak
                jauh menunggu data baru.
              </p>
            </section>
          </div>
        )}
        {tab === 3 && (
          <form
            className="card settings"
            onSubmit={(e) => {
              e.preventDefault();
              const d = new FormData(e.currentTarget);
              const size = Number(d.get("cap")),
                f = Number(d.get("k"));
              localStorage.cap = String(size);
              localStorage.factor = String(f);
              capacity(size);
              calibrate(f);
              notify("Pengaturan tersimpan di browser ini");
            }}
          >
            <h2>
              <SlidersHorizontal />
              Tangki & sensor
            </h2>
            <label>
              Kapasitas tangki (liter)
              <input
                name="cap"
                type="number"
                required
                min=".1"
                max="100000"
                step="any"
                defaultValue={cap}
              />
            </label>
            <p>
              Estimasi volume menganggap luas penampang tangki konstan.
              Kapasitas awal 20 liter hanya contoh.
            </p>
            <label>
              Faktor K sensor ESP32 (Hz per L/menit)
              <input
                name="k"
                type="number"
                min=".001"
                step="any"
                placeholder="Belum dikalibrasi"
                defaultValue={factor || ""}
              />
            </label>
            <p>
              Kosongkan agar frekuensi tetap dalam Hz. Simulasi menggunakan K
              contoh sebesar 72.
            </p>
            <button className="primary">
              <Check />
              Simpan pengaturan
            </button>
          </form>
        )}
      </main>
      <dialog
        ref={dialog}
        aria-label={modal === "Notifikasi" ? modal : "Konfirmasi pompa"}
        onCancel={() => open("")}
      >
        <div className="row">
          <h2>{modal === "Notifikasi" ? modal : "Kontrol ESP32"}</h2>
          <button aria-label="Tutup" onClick={() => open("")}>
            <X />
          </button>
        </div>
        {modal === "Notifikasi" ? (
          <Feed items={list.slice(0, 5)} />
        ) : (
          <>
            <p>
              {modal === "1"
                ? "Tes pompa selama 3 detik? Pastikan firmware tes berbatas waktu sudah terpasang dan ada yang mengawasi alat."
                : modal === "a"
                  ? "Aktifkan mode otomatis di ESP32?"
                  : "Matikan pompa dan gunakan mode manual?"}
            </p>
            <button
              className="primary"
              disabled={locked}
              onClick={() => {
                act(modal);
                open("");
              }}
            >
              Konfirmasi
            </button>
          </>
        )}
      </dialog>
      {toast && (
        <div className="toast" role="status">
          {toast}
        </div>
      )}
    </>
  );
}
