import {chapterFilm,cyan,gold,green,red,grid,label} from "../studio";

export const TilesChapter = chapterFilm(
  ["writes",(p,f) => {
    const write=p("writes");
    return <>
      <g opacity={1-write}>{grid(880,480,9,62)}</g>
      <g opacity={write}>
        {label("GPU compute",153,67,cyan)}
        {label("High-bandwidth memory",807,67,gold)}
        {["Scores","Scores","Weights","Weights"].map((name,i)=>{
          const x=880+(i-1.5)*352;
          const u=p(["writes","reads","stores","brings"][i]);
          const travel=(f%54)/54;
          return <g key={i} opacity={u}>
            <path d={`M${x} 264 V682`} stroke="#38516F" strokeWidth={8}/>
            <rect x={x-23} y={242+418*(i%2?1-travel:travel)} width={46} height={46} rx={10}
              fill={i%2?cyan:gold}/>
            <rect x={x-145} y={428} width={290} height={90} rx={16} fill="#19243D"/>
            {label(name+(i%2?" ↑":" ↓"),473,46,i%2?cyan:gold,x)}
          </g>;
        })}
        <g opacity={p("traffic")}>{label("4 intermediate transfers",898,42,red)}</g>
      </g>
    </>;
  }],
  ["block",(p,f) => {
    const b=p("block"), t=p("tile"), d=p("discard");
    const tile=d ? 1+Math.floor(f/33)%3 : 0;
    return <>
      {label("Fast on-chip storage",450-302*b,80)}
      <g opacity={p("approach")*(1-b)}>{label("FlashAttention-2",596,60,green)}</g>
      <g opacity={b}>
        {grid(880-420*p("keys"),475,6,68,3)}
        {label("Query block",675,52,cyan,880-420*p("keys"))}
      </g>
      <g opacity={Math.max(0,2*p("keys")-1)}>
        {grid(1200,487,12,51,3,t?tile:-1)}
        {label(t?"Score tile":"Keys + values",675,52,t?gold:cyan,1200)}
      </g>
      <g opacity={d}>{label("Reuse the same space",826,56,green)}</g>
    </>;
  }],
  ["equally",p => {
    const equal=p("equally"), third=p("third"), twice=p("double"), shrink=p("shrink");
    return <>
      {label("How much belongs to each?",190,76)}
      {[0,1,2].map(i=>{
        const x=880+360*(i-.5)-180*third;
        const h=i===2?150+150*twice:150;
        return <g key={i} opacity={i===2?Math.max(0,2*third-1):1}>
          <rect x={x-130} y={622-h} width={260} height={h} rx={18} fill={i===2?gold:cyan}/>
          {label(i===2?(twice?"2":"?"):equal?"1":"?",555,68,"#10192D",x)}
          <g opacity={i===2?p("deserves"):p("stop")}>
            {label(i<2 && shrink?"?":"½",706,70,i<2 && third?red:green,x)}
          </g>
        </g>;
      })}
      <g opacity={p("entire")}>{label("½ + ½ + ½  >  1",835,55,red)}</g>
    </>;
  }],
);
