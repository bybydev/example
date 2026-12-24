import {chapterFilm,cyan,gold,green,grid,label,muted} from "../studio";

export const HookChapter = chapterFilm(
  ["experiment", p => {
    const times = p("finished"), extra = p("extra"), lab = p("experiment");
    return <>
      {label("Which finishes first?",210,96)}
      {["Standard","FlashAttention"].map((s,i) => {
        const y = 412+i*188;
        const width = i ? 620+100*extra-594*times : 620+100*times;
        const color = i ? green : cyan;
        return <g key={s}>
          {label(lab ? s : i ? "B" : "A",y,46,color,295)}
          <rect x={520} y={y-46} width={width} height={92} rx={16} fill={color}/>
          <g opacity={i ? times : p("milliseconds")}>{label(i?"7.3 ms":"41.7 ms",y,56,color,1390)}</g>
        </g>;
      })}
      <g opacity={extra*(1-times)}>{label("More arithmetic",765,p("arithmetic") ? 57 : 52,gold)}</g>
      <g opacity={lab}>{label("A100   /   FlashAttention paper   •   Fig. 2",855,34,muted)}</g>
    </>;
  }],
  ["memory", p => {
    const m=p("memory"), s=p("square"), a=p("weighted");
    return <>
      {label("Same GPU",470-320*m,88)}
      <g opacity={Math.max(0,2*m-1)*(1-s)}>{label("How much data moves?",500,90,gold)}</g>
      <g opacity={s}>{grid(880-420*a,522,10,53,Math.max(1,10-Math.round(9*a)))}</g>
      <g opacity={Math.max(0,2*a-1)}>{label("→   Weighted average?",522,58,p("average")?green:cyan,1230)}</g>
    </>;
  }],
);
