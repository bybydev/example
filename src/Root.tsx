import React from "react";
import { Composition, Still } from "remotion";
import { Thumbnail } from "./Thumbnail";
import { ChapterPreview, Video } from "./Video";
import { timeline } from "./lib/timeline";
import { loadFonts } from "./theme/fonts";
import { BRAND_STING_DEFAULT_FRAMES, BrandSting } from "./ui/BrandSting";

loadFonts();

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="Main"
        component={Video}
        durationInFrames={Math.max(1, timeline.totalFrames)}
        fps={timeline.fps}
        width={timeline.width}
        height={timeline.height}
        defaultProps={{
          showCaptions: false,
          musicVolume: 0.08,
        }}
      />
      <Still id="Thumbnail" component={Thumbnail} width={1280} height={720} />
      <Composition
        id="BrandSting"
        component={BrandSting}
        durationInFrames={BRAND_STING_DEFAULT_FRAMES}
        fps={timeline.fps}
        width={timeline.width}
        height={timeline.height}
        defaultProps={{ sound: "bass", volume: 0.32 }}
      />
      {timeline.chapters.map((chapter) => (
        <Composition
          key={chapter.id}
          id={chapter.compositionId}
          component={ChapterPreview}
          durationInFrames={Math.max(1, chapter.durationInFrames)}
          fps={timeline.fps}
          width={timeline.width}
          height={timeline.height}
          defaultProps={{
            chapterId: chapter.id,
            showCaptions: false,
            musicVolume: 0.08,
          }}
        />
      ))}
    </>
  );
};
