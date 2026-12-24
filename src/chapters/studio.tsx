import React from "react";
import { useCurrentFrame } from "remotion";
import { Sfx } from "../lib/audio";
import { TOKENS } from "../theme/tokens";
import { Stage } from "../ui/Stage";
import { OutroScene } from "../ui/OutroScene";
import { clipRange, cueFrame, fadeIn, sceneWindow } from "../ui/motion";
import type { ChapterComponentProps } from "./index";

export const cyan = "#38BDF8", gold = "#F59E0B", green = "#34D399", red = "#FB7185";
export const white = "#F8FAFC", muted = "#A8B8CE";
export const label = (s: string, y: number, size = 58, color = white, x = 880) =>
  <text x={x} y={y} textAnchor="middle" dominantBaseline="central" fill={color}
    fontFamily={TOKENS.fonts.display} fontWeight={700} fontSize={size}>{s}</text>;

export const grid = (x: number, y: number, n: number, step: number, rows = n, tile = -1) =>
  <g transform={`translate(${x - step*n/2} ${y - step*rows/2})`}>
    {Array.from({length:n*rows}, (_,i) => {
      const col = i%n, row = Math.floor(i/n);
      const active = tile >= 0 && Math.floor(col/3) === tile && row < 3;
      return <rect key={i} x={col*step+3} y={row*step+3} width={step-6} height={step-6}
        rx={6} fill={active ? gold : cyan} opacity={active ? 1 : 0.25 + ((i*17+row*7)%23)/32}/>;
    })}
  </g>;

type Progress = (word: string, nth?: number, duration?: number) => number;
type Beat = [string, (p: Progress, frame: number) => React.ReactNode];

// Each additional line makes room for itself by moving the preceding work up.
export function derivation(...lines: [number,string,string?,number?][]) {
  const gap = 142;
  let y = 486 - gap * (lines.reduce((sum,[p]) => sum+p,0)-1)/2;
  return lines.map(([p,s,color,size],i) => {
    const line = <g key={i} opacity={p}>{label(s,y+20*(1-p),size ?? 72,color)}</g>;
    y += gap*p;
    return line;
  });
}

export const chapterFilm = (...beats: Beat[]): React.FC<ChapterComponentProps> =>
  function Film({chapter,clips}) {
    const frame = useCurrentFrame();
    const offset = chapter.startFrame;
    return <Stage chapterIndex={chapter.id.slice(0,2)} chapterTitle={chapter.title} tone="cyan">
      <div style={{position:"relative",width:"100%",height:"100%"}}>
        {clips.map((clip,i) => {
          const beat = beats[i];
          const {start,end} = clipRange(clip,offset);
          if (!beat) return <OutroScene key={i} clip={clip} chapterStartFrame={offset}
            durationInFrames={chapter.durationInFrames}/>;
          const [click,draw] = beat;
          const cue = (word:string,nth=0) => cueFrame(clip,word,clip.leadFrames,offset,nth);
          const p:Progress = (word,nth=0,duration=14) => {
            const u = fadeIn(frame,cue(word,nth),duration);
            return u*u*(3-2*u);
          };
          const view = sceneWindow(frame,start,end+10,{
            fadeInFrames:i===0 ? 0 : 10, fadeOutFrames:10, keepAtEnd:i===clips.length-1,
          });
          return <React.Fragment key={i}>
            <Sfx name="click-subtle" from={cue(click)} volume={0.18}/>
            {view.visible && <svg style={{position:"absolute",inset:0,opacity:view.opacity}}
              width="100%" height="100%" viewBox="0 0 1760 972">
              {draw(p,Math.max(0,frame-start))}
            </svg>}
          </React.Fragment>;
        })}
      </div>
    </Stage>;
  };
