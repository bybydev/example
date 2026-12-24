import React from "react";
import { AbsoluteFill, useCurrentFrame } from "remotion";
import { Sfx } from "../lib/audio";
import { TOKENS } from "../theme/tokens";
import { Stage } from "../ui/Stage";
import { OutroScene } from "../ui/OutroScene";
import { clipRange, cueFrame, sceneWindow } from "../ui/motion";
import type { ChapterComponentProps } from "./index";

type Beat = {
  layout: "fork" | "flow" | "terminal" | "mount" | "stat";
  title: string;
  cues: [string, string];
  labels: [string, string, string];
};

const { colors: c, fonts } = TOKENS;
const tones: Record<string, string> = {
  "+": c.accentEmerald, "!": c.accentRose, "?": c.accentWarm,
};
const clean = (s: string) => s.replace(/^[+!?]/, "");
const rise = (t: number) => {
  const x = Math.min(1, Math.max(0, t / 16));
  return x * x * (3 - 2 * x);
};

// Secondary details stay outside the main diagram and appear on their spoken words.
const detail: Record<number, [string, string]> = {
  3: ["material", "Repository text → agent instructions"],
  5: ["interruptions", "Internal usage · permission prompts only"],
  6: ["applied", "Restrictions follow child processes"],
  7: ["private", "×  Personal notes outside the sandbox"],
  8: ["error", "Error logged · tests continue"],
  11: ["uploads", "Same destination · different operation"],
  12: ["writable", "Writable by default"],
  13: ["secrets", "Read-only files can still expose secrets"],
  15: ["paths", "Check both routes"],
  16: ["engineering", "Claude Code on the web · Anthropic 2025"],
  18: ["assertion", "−  assert(total === expected)"],
};

const Diagram: React.FC<Beat & { time: number; a: number; b: number }> =
({ layout, labels, title, time, a, b }) => {
  const p = [1, a, b];
  const ink = labels.map(s => tones[s[0]] ?? c.accent);
  const cursor = Math.floor(time / 16) % 2 === 0 ? "▍" : "";
  if (layout === "terminal") {
    return <div style={{ width: 1460, background: "#091327", borderRadius: 36,
      overflow: "hidden", border: "2px solid #36506e", fontFamily: fonts.mono }}>
      <div style={{ padding: "30px 56px", fontSize: 36, background: c.surfaceElevated }}>
        <span style={{ color: c.accent, marginRight: 50 }}>● ● ●</span>{title}
      </div>
      <div style={{ padding: 64, height: 242 + 126 * (a + b), boxSizing: "border-box" }}>
        {labels.map((s,i) => <div key={s} style={{ opacity: p[i], color: ink[i],
          fontSize: 52, height: 126, whiteSpace: "pre", transform: `translateX(${30*(1-p[i])}px)` }}>
          {clean(s)}{i === (b ? 2 : a ? 1 : 0) ? cursor : ""}
        </div>)}
      </div>
    </div>;
  }
  if (layout === "stat") {
    return <div style={{ textAlign: "center" }}>
      <div style={{ fontSize: 58 }}>{title}</div>
      <div style={{ color: c.accentWarm, fontSize: 60, height: 100, position: "relative" }}>
        {labels.slice(0,2).map((s,i) => <AbsoluteFill key={s} style={{opacity:i?a:1-a}}>{clean(s)}</AbsoluteFill>)}
      </div>
      <div style={{height: 235*b, opacity:b, fontSize:182, color:c.accentEmerald}}>{clean(labels[2])}</div>
      <div style={{width:1050, background:c.surfaceElevated, borderRadius:22, overflow:"hidden"}}>
        <div style={{width:(100-84*b)+"%", height:40, background:c.accentEmerald}} />
      </div>
    </div>;
  }
  const fork = layout === "fork";
  const mount = layout === "mount";
  const step = fork || mount ? 840 : 600;
  const x = 880 - step * (a + (fork || mount ? 0 : b)) / 2;
  const positions = [[x,400], [x+step,400-(fork?180*b:0)],
    [fork ? x+step : mount ? 880 : x+2*step, fork ? 580 : mount ? 690 : 400]];
  const shift = mount ? -95*b : 0;
  return <div style={{position:"relative",width:1760,height:800,transform:`translateY(${shift}px)`}}>
    {title && <div style={{position:"absolute", width:"100%", top:148-(fork?180*b:0),
      textAlign:"center", fontSize:66,lineHeight:1.1}}>{title}</div>}
    {(title === "OS sandbox" || (title === "" && labels[0] === "Shell") || title === "One click") &&
      <div style={{position:"absolute",inset:fork ? `${255-180*b}px 120px ${255-180*b}px` : "170px 8px",
        border:"4px dashed #38bdf8",borderRadius:58,opacity:title==="One click"?b:1,
        background:"#38bdf807"}}/>}
    <svg width="1760" height="800" style={{position:"absolute"}}>
      {positions.slice(1).map(([right,y],i) => {
        if (mount && i) return null;
        const left = positions[fork ? 0 : i][0]+240;
        const end = right-240;
        const mid = (left+end)/2;
        const path = `M${left} 400 H${mid} V${y} H${end}`;
        return <g key={i} opacity={p[i+1]} fill="none" stroke={ink[i+1]}>
          <path d={path} strokeWidth={4}/>
          <path d={path} strokeWidth={10} strokeDasharray="18 85" strokeDashoffset={-time*2}/>
          <path d={`M${end-22} ${y-15} l22 15 -22 15`} strokeWidth={6}/>
        </g>;
      })}
    </svg>
    {positions.map(([left,top],i) => {
      const s = labels[i];
      const symbol = s.startsWith("!") ? "×" : s.startsWith("+") ? "✓" : s.startsWith("?") ? "?" : ">_";
      return <div key={i} style={{ position:"absolute", left:left-240, top:top-115,
        height:230,width:480,boxSizing:"border-box",borderRadius:30,opacity:p[i],
        background:c.surface,border:`3px solid ${ink[i]}`,display:"flex",flexDirection:"column",
        alignItems:"center",justifyContent:"center",fontSize:50,gap:14,
        transform:`translateY(${(1-p[i])*36}px)`,boxShadow:`0 0 ${32+12*Math.cos(time/22-i)}px ${ink[i]}32` }}>
        <div style={{fontFamily:fonts.mono,fontSize:48,color:ink[i]}}>
          {mount && i<2 ? (title==="Bind mount" && b>0.5 ? "count = 2" : "count = 1") : symbol}
        </div>
        {clean(s)}
      </div>;
    })}
  </div>;
};

export const makeChapter = (beats: Beat[]): React.FC<ChapterComponentProps> => {
  const Chapter: React.FC<ChapterComponentProps> = ({chapter,clips}) => {
    const frame = useCurrentFrame();
    const { startFrame, durationInFrames } = chapter;
    return <Stage chapterIndex={chapter.id.slice(0,2)} chapterTitle={chapter.title}>
      <div style={{position:"relative",width:"100%",height:"100%",overflow:"hidden",
        fontFamily:fonts.display,fontWeight:700,color:c.textPrimary}}>
        {clips.map((clip,i) => {
          if (clip.paragraph === 20) return <OutroScene key={i} clip={clip}
            chapterStartFrame={startFrame} durationInFrames={durationInFrames}/>;
          const beat = beats[i];
          const {start,end} = clipRange(clip,startFrame);
          const window = sceneWindow(frame,start,end+12,{
            fadeInFrames:i===0?0:12,fadeOutFrames:12,keepAtEnd:i===clips.length-1,
          });
          if (!window.visible) return null;
          const [first,second] = beat.cues.map(w => cueFrame(clip,w,30,startFrame));
          const note = detail[clip.paragraph];
          const emphasis = note ? rise(frame-cueFrame(clip,note[0],60,startFrame)) : 0;
          return <AbsoluteFill key={i} style={{alignItems:"center",justifyContent:"center",opacity:window.opacity}}>
            <Diagram {...beat} time={frame-start} a={rise(frame-first)} b={rise(frame-second)}/>
            {note && <div style={{position:"absolute",bottom:52,opacity:emphasis,
              transform:`translateY(${(1-emphasis)*16}px)`,fontSize:40,
              color:clip.paragraph===18?c.accentRose:c.textSecondary}}>{note[1]}</div>}
            <Sfx name="pop-in" from={second} volume={0.19}/>
          </AbsoluteFill>;
        })}
      </div>
    </Stage>;
  };
  return Chapter;
};
