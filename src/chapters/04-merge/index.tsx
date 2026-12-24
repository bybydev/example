import {chapterFilm,cyan,gold,green,label,muted,derivation} from "../studio";

export const MergeChapter = chapterFilm(
  ["largest",p => {
    const m=p("largest"), cancel=p("cancel");
    return <>
      {label("Stable softmax",466-298*m,86)}
      <g opacity={Math.max(0,2*m-1)}>
        {label("m = largest score",309,58,gold)}
        {label("exp(sᵢ − m)",432,69,cyan)}
        <path d="M490 490 H1270" stroke={muted} strokeWidth={5}/>
        {label("Σ exp(sⱼ − m)",549,69,cyan)}
      </g>
      <g opacity={p("factor")*(1-cancel)}>{label("Both scaled by exp(−m)",730,64,gold)}</g>
      <g opacity={cancel}>{label("Same ratio",718,65,green)}</g>
      <g opacity={p("biggest")}>{label("Largest term   exp(0) = 1",831,52,p("overflow")?green:muted)}</g>
    </>;
  }],
  ["positions",p => derivation(
    [1,"First tile",cyan,84],
    [p("positions"),"Scores     0     0        •        max = 0"],
    [p("exponential"),"Weights     1 + 1 = 2",gold],
    [p("values"),"Values     2     6",cyan],
    [p("multiply"),"1 × 2  +  1 × 6"+(p("numerator")?"  =  8":""),green],
    [p("keep"),"Keep     m = 0      /      sum = 2      /      weighted sum = 8",muted,46],
  )],
  ["logarithm",p => {
    const half=p("old"), scale=p("scaling"), drop=p("drops");
    return <>
      {label("A higher score",177,74)}
      <g opacity={p("logarithm")}>{label("ln 2",312,78,cyan,880-288*p("maximum"))}</g>
      <g opacity={Math.max(0,2*p("maximum")-1)}>{label("max     0 → ln 2",312,62,green,1130)}</g>
      <g opacity={half}>{label("Scale factor     exp(0 − ln 2) = ½",451,55,gold)}</g>
      {["Weight sum","Weighted sum"].map((name,i)=>{
        const y=610+i*145, factor=i?p("weighted"):p("falls");
        return <g key={name}>
          {label(name,y,52,muted,352)}
          <rect x={630} y={y-42} width={660*(1-factor/2)} height={84} rx={14} fill={i?green:gold}/>
          {label((i?"8":"2")+(scale?" × ½":"")+(factor?(i?" = 4":" = 1"):""),y,48,i && drop?green:undefined,1490)}
        </g>;
      })}
    </>;
  }],
  ["give",p => derivation(
    [1,"New maximum     ln 2",cyan],
    [p("shifted"),"exp(ln 2 − ln 2) = 1",muted,58],
    [p("give"),"Value     12",cyan],
    [p("add"),"Weight sum     1 + 1 = 2",gold],
    [p("gains"),"Weighted sum     4 + 12 = 16",green],
    [p("divide"),"16 ÷ 2"+(p("sixteen",1)?" = 8":""),green,85],
  )],
  ["quarter",p => {
    const q=p("quarter"), u=p("unit");
    return <>
      {label("Full row",445-275*p("original"),80)}
      {[2,6,12].map((v,i)=>{
        const x=440+i*440;
        return <g key={v} opacity={Math.max(0,2*p("original")-1)}>
          {label(String(v),330,86,cyan,x)}
          {label(q?(i===2?"× ½":"× ¼"):(i===2?"mass  2":"mass  1"),480,64,gold,x)}
          <g opacity={[u,p("another"),p("six")][i]}>{label(["0.5","1.5","6"][i],636,75,green,x)}</g>
        </g>;
      })}
      <g opacity={p("eight")}>{label(p("vector")?"8     •     repeat per component":"0.5 + 1.5 + 6 = 8",809,65,green)}</g>
    </>;
  }],
);
