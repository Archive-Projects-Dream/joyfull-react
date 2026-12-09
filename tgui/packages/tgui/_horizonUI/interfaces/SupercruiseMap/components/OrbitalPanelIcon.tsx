const panelIcons = {
  vessel: (
    <>
      <path d="M5 3H2v4m17-4h3v4M2 17v4h3m14 0h3v-4" opacity=".6" />
      <path
        d="M12 2l3 5 1 4 3 4v4l-5-1-2 3-2-3-5 1v-4l3-4 1-4Z"
        fill="currentColor"
        fillOpacity=".2"
      />
      <path d="M12 8v6m-4 6.5v1m8-1v1" />
    </>
  ),
  engines: (
    <>
      <path d="M5 3h4l1 3v3H4V6Zm10 0h4l1 3v3h-6V6Z" />
      <path
        d="M4 9l-1.5 4h9L10 9m4 0-1.5 4h9L20 9"
        fill="currentColor"
        fillOpacity=".3"
      />
      <path d="M7 16v6m10-6v6" />
      <path d="M4 16v3m6-3v2m4-2v2m6-2v3" opacity=".65" />
    </>
  ),
  sensors: (
    <>
      <path d="M20.7 7A10 10 0 1 1 14 2.2" />
      <path d="M17.8 10.5A6 6 0 1 1 11 6.1M12 2v2m0 16v2M2 12h2m16 0h2" opacity=".6" />
      <path
        d="M12 12l6-9a10 10 0 0 1 3.8 7Z"
        fill="currentColor"
        fillOpacity=".2"
        stroke="none"
      />
      <path d="M12 12l6-9" />
      <circle cx="12" cy="12" r="1.5" fill="currentColor" stroke="none" />
      <circle cx="7.5" cy="16" r="2" fill="currentColor" stroke="none" />
    </>
  ),
  navigation: (
    <>
      <path d="M5.5 17.5l3-7m2.5-.5 4 4m2.5-.5 1-4" />
      <circle cx="4.5" cy="19.5" r="2" />
      <circle cx="9.5" cy="8.5" r="1.9" />
      <circle cx="16.5" cy="15.5" r="1.9" />
      <path d="M21 2l-7 5 4.5.5 3 3Z" fill="currentColor" />
    </>
  ),
  objects: (
    <>
      <circle cx="12" cy="12" r="6.5" fill="currentColor" fillOpacity=".18" />
      <path d="M18.5 7.1c2-.3 3.3-.1 3.7.7 1 2-2.8 5.5-8.5 8S3 19.1 2 17.1c-.5-1 .6-2.7 2.8-4.5" />
      <circle cx="4.5" cy="5" r="2" fill="currentColor" stroke="none" />
      <circle cx="20" cy="18.5" r="1.25" fill="currentColor" stroke="none" />
    </>
  ),
};

export function OrbitalPanelIcon({ panel }: { panel: keyof typeof panelIcons }) {
  return (
    <svg viewBox="0 0 40 40" fill="none" aria-hidden="true" focusable="false">
      <path className="orbital-tab-frame" d="M6.5 .5h33v33l-6 6H.5v-33Z" />
      <path
        d="M2.5 8V7l4.5-4.5h1m24 35h1l4.5-4.5v-1"
        stroke="currentColor"
        opacity=".65"
      />
      <g
        transform="translate(8 8)"
        stroke="currentColor"
        strokeWidth="1.55"
        strokeLinejoin="round"
        strokeLinecap="round"
      >
        {panelIcons[panel]}
      </g>
      <path
        className="orbital-tab-indicator"
        d="M10 37h20l-2 3H12Z"
        fill="currentColor"
      />
    </svg>
  );
}
