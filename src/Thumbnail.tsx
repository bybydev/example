import React from "react";
import { AbsoluteFill } from "remotion";
import { TOKENS } from "./theme/tokens";

export type ThumbnailVariant = {
  /** Unique Remotion <Still id="..." /> (must not be "Thumbnail"). */
  id: string;
  /** Optional output slug (e.g. "b" or "thumbnail-b" -> out/thumbnail-b.png). Defaults to kebab-case of id. */
  slug?: string;
  /** 1280x720 thumbnail component. */
  component: React.FC;
};

const {accent: blue, accentRose: red, accentEmerald: green, textPrimary: white} = TOKENS.colors;

const Canvas: React.FC<React.PropsWithChildren> = ({children}) => (
  <AbsoluteFill style={{background:TOKENS.colors.backgroundGradient}}>
    <svg width="1280" height="720" fontFamily={TOKENS.fonts.display} fontWeight={700} fill={white}>
      <defs>
        <pattern id="mesh" width="48" height="48" patternUnits="userSpaceOnUse">
          <path d="M48 0H0V48" stroke="#293954" fill="none" strokeWidth="2"/>
        </pattern>
      </defs>
      <rect width="1280" height="720" fill="url(#mesh)"/>
      {children}
    </svg>
  </AbsoluteFill>
);

export const Thumbnail: React.FC = () => (
  <Canvas>
    <g fontSize="139" letterSpacing="-7">
      <text x="48" y="280">AGENT</text>
      <text x="48" y="430" textLength="596" lengthAdjust="spacingAndGlyphs" fill={red}>SANDBOX</text>
      <text x="56" y="535" fontSize="84" letterSpacing="1">EXPLAINED</text>
    </g>
    <g transform="translate(940 326)" strokeLinejoin="round" strokeWidth="9">
      <path d="M-246 -92L0 -216 246 -92 0 34Z" fill="#173f66" stroke={blue}/>
      <path d="M-246 -92V140L0 262 246 140V-92" fill="#122946" stroke={blue}/>
      <g stroke={white} fill="#0B172C">
        <path d="M0 -90V-145"/><circle cy="-160" r="17" fill={red}/>
        <rect x="-132" y="-98" width="264" height="172" rx="56"/>
      </g>
      <path d="M-64 -41V5M64 -41V5" stroke={green} strokeLinecap="round" strokeWidth="24"/>
      <path d="M-246 -92L0 34 246 -92V140L0 262 -246 140Z" fill="#1B527B" stroke={blue}/>
      <path d="M0 34V262" stroke={blue}/>
      <circle cx="0" cy="141" r="74" fill={red} stroke="#131B2E"/>
      <path d="M-36 136V113a36 36 0 0 1 72 0v23" stroke={white} fill="none"/>
      <rect x="-45" y="128" width="90" height="65" rx="12"/>
    </g>
  </Canvas>
);

const ThumbnailB: React.FC = () => (
  <Canvas>
    <g transform="rotate(-5 640 340)" textAnchor="middle">
      <text x="640" y="262" fill={green} fontSize="144">TESTS PASSED</text>
      <rect x="68" y="315" width="1144" height="200" rx="22" fill={red}/>
      <text x="640" y="461" textLength="1060" lengthAdjust="spacingAndGlyphs" fill="#111B30" fontSize="130">ACCESS DENIED</text>
    </g>
  </Canvas>
);

const ThumbnailC: React.FC = () => (
  <Canvas>
    <text x="640" y="170" textAnchor="middle" fontSize="102">ONE CLICK. <tspan fill={red}>TWO RULES.</tspan></text>
    <path d="M640 320V397H303V474M640 397H977V474" fill="none" stroke={white} strokeWidth="14"/>
    <g textAnchor="middle" fontSize="78">
      <rect x="445" y="226" width="390" height="132" rx="66" fill={blue}/>
      <text x="640" y="320" fill="#111B30">ALLOW</text>
      <text x="303" y="565" fill={green}>WRITE ✓</text>
      <text x="977" y="565" fill={red}>READ ×</text>
    </g>
  </Canvas>
);

export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
  { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
  { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
];
