const objectTypes: Record<string, string> = {
  planet: 'Planet',
  shuttle: 'Shuttle',
  station: 'Station',
  star: 'Star',
  sun: 'Star',
  // [HORIZON-EDIT] orbital-signals
  transponder: 'Transponder',
  // [/HORIZON-EDIT]
};

export const objectType = (mode: string) => objectTypes[mode] || 'Object';

// The small silhouettes and the larger instrument view share the same outline.
export function OrbitalObjectGlyph({ mode, detailed = false }: {
  mode: string;
  detailed?: boolean;
}) {
  const type = objectType(mode);
  return (
    <svg
      aria-hidden="true"
      className="orbital-object-glyph"
      viewBox={type === 'Shuttle' ? '0 0 100 52' : '0 0 52 52'}
      fill="currentColor"
      fillOpacity={detailed ? 0.2 : 0.38}
      stroke="currentColor"
      strokeWidth={detailed ? 1 : 3}
      strokeLinejoin="round"
    >
      {type === 'Shuttle' && (
        <>
          <path d="M2 18h7V6l14-4 18 2v2l21 1 25 7 11 5v14l-11 5-25 7-21 1v2l-18 2-14-4V34H2Z" />
          {detailed && (
            <g fill="none" strokeWidth=".8">
              <path d="M9 18v16m3-27 11-2 18 2-1 6-28-1Zm0 38 11 2 18-2-1-6-28 1Z" />
              <path d="M16 13v26m25-29 22 1 23 7 9 4v8l-9 4-23 7-22 1M62 7v5m0 28v5" />
              <path d="M23 20h15l4 3v6l-4 3H23Zm27-1h13l12 3v8l-12 3H50Zm27 4h7l3 3-3 3h-7Z" />
              <path strokeWidth="3" opacity=".65" d="M25 15h12m-12 22h12M5 21v10m60-10v10" />
              <path d="M45 13v5m0 16v5" strokeWidth="4" stroke="var(--hud-accent)" />
            </g>
          )}
        </>
      )}
      {type === 'Station' && (
        <>
          <path d="M19 3h14v6l10 10h6v14h-6L33 43v6H19v-6L9 33H3V19h6L19 9Z" />
          <circle cx="26" cy="26" r="9" fill="none" />
          {detailed && <path d="M19 9h14l10 10v14L33 43H19L9 33V19ZM26 4v13m0 18v13M4 26h13m18 0h13" fill="none" />}
        </>
      )}
      {type === 'Planet' && (
        <>
          <circle cx="26" cy="26" r="20" />
          <path d="M13 41A20 20 0 0 1 39 11Q18 9 13 41Z" stroke="none" fillOpacity=".75" />
          <ellipse cx="26" cy="26" rx="25" ry="7" transform="rotate(-28 26 26)" fill="none" />
        </>
      )}
      {type === 'Star' && (
        <>
          <circle cx="26" cy="26" r="14" />
          <path d="M26 2v7m0 34v7M2 26h7m34 0h7M9 9l5 5m24 24 5 5m0-34-5 5M14 38l-5 5" />
        </>
      )}
      {type === 'Object' && <path d="M26 5 47 26 26 47 5 26Z" />}
      {/* [HORIZON-EDIT] orbital-signals */}
      {type === 'Transponder' && <path d="M26 5 47 26 26 47 5 26Z" fill="none" stroke="#71e5ff" />}
      {/* [/HORIZON-EDIT] */}
    </svg>
  );
}
