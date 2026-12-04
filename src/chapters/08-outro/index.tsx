import React from "react";
import { OutroScene } from "../../ui/OutroScene";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const OutroChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  return (
    <Stage chapterIndex="08" chapterTitle="Outro" tone="emerald">
      <OutroScene
        clip={clips[0]}
        chapterStartFrame={chapter.startFrame}
        durationInFrames={chapter.durationInFrames}
        likeWord="like"
        subscribeWord="subscribe"
        commentWord="comments"
        signoffWord="next"
        headline="Cloud APIs or Open Weights?"
        signoff="See you in the next one!"
      />
    </Stage>
  );
};
