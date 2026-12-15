import { useState } from "react";
import { ChevronDown } from "lucide-react";
import { clock, type Reading } from "./model";
export function Chart({ rows, k }: { rows: Reading[]; k: number }) {
  const [hours, setHours] = useState(1);
  const [flow, setFlow] = useState(false);
  const [pos, hover] = useState<number | null>(null);
  const end = rows.at(-1)?.time || 0,
    span = hours * 3600000;
  const unit = flow ? (k ? "L/mnt" : "Hz") : "%";
  const value = (r: Reading) => (flow ? r.flowHz / (k || 1) : r.levelPercent);
  const data = rows.filter((r) => r.time >= end - span);
  const max = flow
    ? Math.max(
        4,
        Math.ceil(Math.max(...data.map((r) => value(r) ?? 0)) / 4) * 4,
      )
    : 100;
  const x = (r: Reading) => 100 * (1 - (end - r.time) / span);
  const y = (r: Reading) => 100 * (1 - (value(r) ?? 0) / max);
  const lines: Reading[][] = [];
  for (const r of data) {
    if (value(r) === null) continue;
    const prev = lines.at(-1)?.at(-1);
    if (!prev || r.time - prev.time > 60000) lines.push([]);
    lines.at(-1)!.push(r);
  }
  const point =
    pos === null
      ? data.at(-1)
      : data.reduce<Reading | undefined>(
          (p, r) => (!p || Math.abs(x(r) - pos) < Math.abs(x(p) - pos) ? r : p),
          undefined,
        );
  return (
    <section className="card chart">
      <div className="row">
        <h2>Tren sensor</h2>
        <label className="select">
          <select
            aria-label="Periode grafik"
            value={hours}
            onChange={(e) => setHours(+e.target.value)}
          >
            {[1, 6, 12, 24].map((h) => (
              <option key={h} value={h}>
                {h} jam terakhir
              </option>
            ))}
          </select>
          <ChevronDown size={15} />
        </label>
      </div>
      <div className="legends">
        {["Level air", "Debit air"].map((label, i) => (
          <button
            key={label}
            aria-pressed={flow === !!i}
            onClick={() => setFlow(!!i)}
          >
            <i />
            {label}
          </button>
        ))}
      </div>
      {!lines.length ? (
        <p>Belum ada data sensor.</p>
      ) : (
        <div
          className={"plot " + (flow ? "blue" : "")}
          tabIndex={0}
          role="group"
          aria-label="Grafik sensor, gunakan tombol kiri dan kanan"
          onKeyDown={(e) => {
            if (e.key === "ArrowLeft" || e.key === "ArrowRight")
              hover(
                Math.max(
                  0,
                  Math.min(
                    100,
                    (pos ?? 100) + (e.key === "ArrowLeft" ? -2 : 2),
                  ),
                ),
              );
          }}
          onBlur={() => hover(null)}
          onPointerMove={(e) => {
            const b = e.currentTarget.getBoundingClientRect();
            hover(((e.clientX - b.x) / b.width) * 100);
          }}
          onPointerLeave={() => hover(null)}
        >
          {[4, 3, 2, 1, 0].map((v, i) => (
            <div className="gridline" key={i} style={{ top: i * 25 + "%" }}>
              <span>
                {(max * v) / 4}
                {flow ? "" : "%"}
              </span>
            </div>
          ))}
          <svg
            width="100%"
            height="100%"
            viewBox="0 0 100 100"
            preserveAspectRatio="none"
          >
            <defs>
              <linearGradient id="fill" x1="0" x2="0" y2="1">
                <stop stopColor="currentColor" stopOpacity=".26" />
                <stop offset="1" stopColor="currentColor" stopOpacity=".01" />
              </linearGradient>
            </defs>
            {lines.map((line, i) => {
              const path = line
                .map((r, i) => (i ? "L" : "M") + x(r) + " " + y(r))
                .join(" ");
              return (
                <g key={i}>
                  <path
                    d={
                      path +
                      " L" +
                      x(line.at(-1)!) +
                      " 100 H" +
                      x(line[0]) +
                      "Z"
                    }
                    fill="url(#fill)"
                  />
                  <path
                    d={path}
                    vectorEffect="non-scaling-stroke"
                    stroke="currentColor"
                    strokeWidth="3"
                    strokeLinejoin="round"
                    fill="none"
                  />
                </g>
              );
            })}
          </svg>
          {point && value(point) !== null && (
            <div
              className="point"
              style={{ left: x(point) + "%", top: y(point) + "%" }}
            >
              {pos !== null && (
                <b style={{ right: pos > 65 ? 0 : "auto" }}>
                  {clock(point.time)} ·{" "}
                  {value(point)?.toLocaleString("id", {
                    maximumFractionDigits: 1,
                  })}{" "}
                  {unit}
                </b>
              )}
            </div>
          )}
          <div className="ticks">
            {Array.from({ length: 7 }, (_, i) => (
              <span key={i}>{clock(end - span + (i * span) / 6)}</span>
            ))}
          </div>
        </div>
      )}
    </section>
  );
}
