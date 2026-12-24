import type React from "react";
import { TOKENS } from "./theme/tokens";

export type ThumbnailVariant = {id: string; slug?: string; component: React.FC};
const {accent,accentRose,accentWarm,accentEmerald,textPrimary} = TOKENS.colors;

const Blueprint: React.FC<React.PropsWithChildren> = ({children}) =>
  <svg width={1280} height={720} style={{background:TOKENS.colors.backgroundGradient}}
    fontFamily={TOKENS.fonts.display} fontWeight={700} fill={textPrimary}>
    <defs>
      <pattern id="ticks" width="48" height="48" patternUnits="userSpaceOnUse">
        <path d="M48 0H0V48" fill="none" stroke="#30415e" strokeWidth="2"/>
      </pattern>
    </defs>
    <rect width="1280" height="720" fill="url(#ticks)" opacity=".46"/>
    {children}
  </svg>;

export const Thumbnail: React.FC = () =>
  <Blueprint>
    <g letterSpacing="-5">
      <text x="60" y="265" fontSize="152" fill={accentRose}>Flash</text>
      <text x="60" y="394" fontSize="125">Attention</text>
      <text x="64" y="505" fontSize="97" fill={accent}>Explained</text>
    </g>
    <g transform="translate(733 118) rotate(-6 223 223)">
      {Array.from({length:81},(_,i)=>{
        const x=i%9, y=Math.floor(i/9);
        const hot=x>=3 && x<6 && y>=3 && y<6;
        return <rect key={i} x={x*49} y={y*49} width="42" height="42" rx="7"
          fill={hot?accentWarm:accent} opacity={hot?1:0.28+((13*i)%17)/24}/>;
      })}
      <path d="M270 84L125 244H206L164 361L322 194H240Z"
        fill="white" stroke="#111B30" strokeWidth="12" strokeLinejoin="round"/>
    </g>
  </Blueprint>;

const ThumbnailB: React.FC = () =>
  <Blueprint>
    <g textAnchor="middle">
      <text x="640" y="180" fontSize="112">More math. <tspan fill={accentEmerald}>Faster?</tspan></text>
      <text x="310" y="421" fontSize="144" fill={accentRose}>41.7</text>
      <text x="965" y="421" fontSize="144" fill={accentEmerald}>7.3</text>
      <path d="M528 370H740M680 310L740 370L680 430" stroke="white" strokeWidth="26" fill="none"/>
      <text x="640" y="563" fontSize="54">A100   /   milliseconds</text>
    </g>
  </Blueprint>;

const ThumbnailC: React.FC = () =>
  <Blueprint>
    <g textAnchor="middle">
      <text x="640" y="159" fontSize="103">Where’s the <tspan fill={accentWarm}>matrix?</tspan></text>
      {Array.from({length:12},(_,i)=>
        <g key={i} transform={`translate(${158+i*82} 0)`}>
          {[0,1,2,3].map(j=><rect key={j} y={225+j*67} width="60" height="55" rx="8"
            fill="none" stroke={accent} strokeWidth="4" strokeDasharray="7 6" opacity={0.22+j*.16}/>)}
          <rect y="502" width="60" height="68" rx="9" fill={i%4===1?accentWarm:accent}/>
        </g>)}
    </g>
  </Blueprint>;

export const EXTRA_THUMBNAILS: ThumbnailVariant[] = [
  { id: "ThumbnailB", slug: "thumbnail-b", component: ThumbnailB },
  { id: "ThumbnailC", slug: "thumbnail-c", component: ThumbnailC },
];
