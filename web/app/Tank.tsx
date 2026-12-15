export function Tank({ level }: { level: number | null }) {
  const y = 261 - (level ?? 0) * 2.15;
  return (
    <svg className="tank" viewBox="0 0 340 319" aria-hidden="true">
      <defs>
        <linearGradient id="glass">
          {[
            "#e7fffeb0",
            "#c5fff525",
            "#ecffff52",
            "#d0fff722",
            "#b9fff308",
            "#7bddcc12",
            "#ccfff941",
            "#b5f9ed17",
            "#f0ffff9c",
          ].map((color, i) => (
            <stop
              key={i}
              offset={[0, 0.025, 0.085, 0.17, 0.38, 0.73, 0.93, 0.976, 1][i]}
              stopColor={color}
            />
          ))}
        </linearGradient>
        <linearGradient id="water" x2="0" y2="1">
          <stop stopColor="#22f7be" />
          <stop offset=".48" stopColor="#00bf99" />
          <stop offset="1" stopColor="#008574" />
        </linearGradient>
        <linearGradient id="shine">
          <stop stopColor="#004e4766" />
          <stop offset=".08" stopColor="#3ffff87d" />
          <stop offset=".29" stopColor="#00ffad33" />
          <stop offset=".6" stopColor="#27ffd205" />
          <stop offset=".9" stopColor="#00343165" />
          <stop offset="1" stopColor="#19ffdf88" />
        </linearGradient>
        <radialGradient id="surface" cx=".5" cy=".2" r=".79">
          <stop stopColor="#cefff5" />
          <stop offset=".57" stopColor="#5fffd4" />
          <stop offset="1" stopColor="#1cdfac" />
        </radialGradient>
        <radialGradient id="glow">
          <stop stopColor="#07f1b6" stopOpacity=".53" />
          <stop offset="1" stopColor="#00e4ad" stopOpacity="0" />
        </radialGradient>
        <clipPath id="inside">
          <path d="M43 43a104 23 0 0 1 208 0V264a104 24 0 0 1-208 0Z" />
        </clipPath>
      </defs>
      <ellipse cx="147" cy="287" rx="147" ry="30" fill="url(#glow)" />
      <ellipse
        cx="147"
        cy="273"
        rx="110"
        ry="26"
        fill="#022e28"
        stroke="#9bf8db"
        strokeOpacity=".38"
      />
      <path
        d="M37 43V270a110 26 0 0 0 220 0V43"
        fill="#aceedf12"
        stroke="#b9fef1"
        strokeOpacity=".75"
        strokeWidth="1.4"
      />
      <g clipPath="url(#inside)">
        {level !== null && level > 0 && (
          <>
            <path d={"M42 " + y + "h210v270H42Z"} fill="url(#water)" />
            <path d={"M42 " + y + "h210v270H42Z"} fill="url(#shine)" />
            {Array.from({ length: 58 }, (_, i) => (
              <circle
                key={i}
                className="bubble"
                style={{ animationDelay: -i * 0.61 + "s" }}
                cx={48 + ((i * 79) % 197)}
                cy={y + 13 + ((i * 41) % 179)}
                r={i % 7 === 0 ? 2.4 : i % 4 === 0 ? 1.5 : 0.8}
                fill="#cdfff5"
                fillOpacity=".42"
                stroke="#a4ffe7"
                strokeOpacity=".5"
                strokeWidth=".5"
              />
            ))}
            <ellipse
              cx="147"
              cy={y}
              rx="104"
              ry="23"
              fill="url(#surface)"
              stroke="#c4fff0"
              strokeWidth="1.6"
            />
            <g transform={"translate(0 " + y + ")"}>
              <path
                d="M44 2Q78 -14 146 1T250 -2Q245 19 150 22Q65 21 44 2"
                fill="#00e7a4"
                opacity=".38"
              />
              <path
                d="M45 3Q89 20 146 1T249 0"
                fill="none"
                stroke="#ecfffa"
                opacity=".78"
                strokeWidth="1.6"
              />
              <path
                d="M61 -10Q114 -26 192 -14"
                fill="none"
                stroke="white"
                strokeWidth="2"
                opacity=".62"
              />
            </g>
          </>
        )}
      </g>
      <path d="M37 43V266a110 26 0 0 0 220 0V43" fill="url(#glass)" />
      <g fill="none" stroke="#dafffb">
        <ellipse
          cx="147"
          cy="43"
          rx="109.5"
          ry="25"
          fill="#ddfff914"
          strokeWidth="2"
          opacity=".87"
        />
        <ellipse cx="147" cy="43" rx="104" ry="21" opacity=".57" />
        <path
          d="M37 48a110 26 0 0 0 220 0M37 263a110 26 0 0 0 220 0"
          opacity=".44"
        />
        <path d="M55 63V269" strokeWidth="6" opacity=".32" />
        <path d="M61 65V269M240 63V270" strokeWidth="2" opacity=".47" />
        <path d="M39 269a108 25 0 0 0 216 0" opacity=".85" strokeWidth="2" />
        {Array.from({ length: 21 }, (_, i) => (
          <path
            key={i}
            d={"M266 " + (46 + i * 10.75) + "h" + (i % 5 ? 6 : 13)}
            opacity={i % 5 ? 0.46 : 0.9}
          />
        ))}
      </g>
      {[100, 75, 50, 25, 0].map((v, i) => (
        <text
          key={i}
          x="286"
          y={51 + i * 53.75}
          fontSize="13"
          fill="#d6f8ed"
          fontWeight="500"
        >
          {v}%
        </text>
      ))}
    </svg>
  );
}
