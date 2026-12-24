import {chapterFilm,cyan,gold,green,grid,label,muted} from "../studio";

export const RowChapter = chapterFilm(
  ["keys", p => {
    const q=p("query"), keys=p("keys"), dot=p("dot");
    return <>
      {label("The cat curled up because it was tired.",470-274*p("reaches"),72)}
      <g opacity={p("reaches")}>{label("it   →   ?",450-96*q,72,gold)}</g>
      <g opacity={p("earlier")*(1-q)}>{label("cat",622,78,cyan)}</g>
      <g opacity={q}>{label("Query",513,58,cyan,880-405*keys)}</g>
      <g opacity={Math.max(0,2*keys-1)}>{label("×",513,62)}{label("Keys",513,58,gold,1285)}</g>
      <g opacity={dot}>{grid(880,692,8,95,1)}</g>
      <g opacity={p("scaling")}>{label("Scaled dot products",820,46,p("scores")?green:cyan)}</g>
    </>;
  }],
  ["exponential", p => {
    const e=p("exponential"), s=p("share"), v=p("value"), b=p("blend");
    return <>
      {label("Softmax",205,86)}
      {[1,3,2,4].map((w,i)=>{
        const x=400+i*320, h=76+(w*76-76)*e;
        return <g key={i}>
          <rect x={x-95} y={565-h} width={190} height={h} rx={14} fill={s?green:cyan}/>
          {label(s?w*10+"%":e?String(w):"s"+(i+1),527,48,"#10192D",x)}
          <g opacity={v}>{label("×  v"+(i+1),645,50,gold,x)}</g>
        </g>;
      })}
      <g opacity={p("divide")*(1-v)}>{label("Divide by 1 + 3 + 2 + 4 = 10",715,56,muted)}</g>
      <g opacity={b}>{label("Sum the weighted vectors",803,60,green)}</g>
    </>;
  }],
  ["square",p => {
    const s=p("square"), n=p("tokens"), b=p("bytes"), probs=p("probabilities");
    return <>
      {grid(880-435*n,462,12,48,1+Math.round(11*p("stack",0,44)))}
      <g opacity={s}>{label("Scores",820,48,cyan,880-435*n)}</g>
      <g opacity={Math.max(0,2*n-1)*(1-probs)}>{label("8,192 × 8,192",355,76,cyan,1270)}
        <g opacity={p("million")}>{label("67,108,864 entries",488,55,muted,1270)}</g>
        <g opacity={b}>{label("× 2 bytes  =  128 MiB",626,58,gold,1270)}</g>
      </g>
      <g opacity={probs}>{grid(1315,462,12,48)}{label("Probabilities",820,48,gold,1315)}
        {label("128 MiB each",100,52)}</g>
    </>;
  }],
);
