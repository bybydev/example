import {chapterFilm,cyan,gold,green,grid,label,muted} from "../studio";

export const OutroChapter = chapterFilm(
  ["quadratic",p => {
    const n=p("length",0,32), save=p("keep");
    const side=6+Math.round(6*n);
    return <>
      {label("Dense attention",152,82)}
      <g opacity={1-save}>
        {grid(880-391*p("pairs"),490,side,46)}
        <g opacity={Math.max(0,2*p("pairs")-1)}>{label("2× length → 4× pairs",409,63,gold,1220)}</g>
        <g opacity={p("quadratic")}>{label("Quadratic work",538,58,cyan,1220)}</g>
        <g opacity={p("store")}>{label("No full grid in HBM",674,53,green,1220)}</g>
      </g>
      <g opacity={save}>
        {label("Maximum",340,66,cyan)}
        <g opacity={p("sums")}>{label("Weight sum    +    weighted sum",482,66,gold)}</g>
        <g opacity={p("adjust")}>{label("Rescale together",622,58,muted)}</g>
        <g opacity={p("same")}>{label("Exact attention",773,74,green)}</g>
        <g opacity={p("answer")}>{label("Floating-point rounding can vary",866,39,p("rounding")?muted:cyan)}</g>
      </g>
    </>;
  }],
);
