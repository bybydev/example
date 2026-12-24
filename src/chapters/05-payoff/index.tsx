import {chapterFilm,cyan,gold,green,grid,label,muted} from "../studio";

export const PayoffChapter = chapterFilm(
  ["backward",(p,f) => {
    const save=p("saves"), back=p("backward"), rebuild=p("rebuild");
    return <>
      {label("Training",148,82)}
      <g opacity={1-save}>{grid(880,490,8,65)}
        <g opacity={p("gradients")}>{label("Probabilities for gradients",824,56,gold)}</g>
      </g>
      <g opacity={save}>
        {grid(880-444*back,464,1,63,8)}
        {label("Saved per row",785,52,cyan,880-444*back)}
      </g>
      <g opacity={Math.max(0,2*back-1)}>{label("+   Q, K",462,62,muted,729)}
        {label("→",462,83,gold,956)}
        {label("Backward pass",785,52,green,1270)}
      </g>
      <g opacity={rebuild}>{grid(1280,462,6,68,4,Math.floor(f/40)%2)}</g>
      <g opacity={p("extra")}>{label("Recompute locally",882,47,p("cheaper")?green:gold)}</g>
    </>;
  }],
  ["gigabytes",p => {
    const bars=p("gigabytes"), runtime=p("fell"), second=p("moved");
    return <>
      {label("Standard   vs   FlashAttention",448-307*bars,75)}
      <g opacity={p("benchmark")}>{label("A100    /    batch 64    /    16 heads    /    width 64    /    1,024 tokens",578-330*bars,39,muted)}</g>
      {[[40.3,4.4],[41.7,7.3]].map(([a,b],i)=>{
        const y=388+i*242, unit=i?" ms":" GB";
        return <g key={i} opacity={i?runtime:Math.max(0,2*bars-1)}>
          {label(i?"Runtime":"HBM traffic",y+42,51,muted,272)}
          {[a,b].map((value,j)=>{
            const w=21*value*(i?runtime:j?second:bars);
            return <g key={j} opacity={j?second:1}>
              <rect x={494} y={y+j*91-32} width={w} height={64} rx={12} fill={j?green:cyan}/>
              {label(value+unit,y+j*91,48,j?green:cyan,628+w)}
            </g>;
          })}
        </g>;
      })}
      <g opacity={p("workload")}>{label("One workload   •   Dao et al., Fig. 2",860,42,muted)}</g>
    </>;
  }],
);
