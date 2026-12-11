import React from "react";
import { Composition, Still } from "remotion";
import { EXTRA_THUMBNAILS, Thumbnail } from "./Thumbnail";
import { ChapterPreview, Video } from "./Video";
import { timeline } from "./lib/timeline";
import { SocialShort } from "./social/SocialShort";
import { SocialStill } from "./social/SocialStill";
import { resolveShortRange, socialAssets } from "./social/config";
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
      {EXTRA_THUMBNAILS.map((variant) => (
        <Still
          key={variant.id}
          id={variant.id}
          component={variant.component}
          width={1280}
          height={720}
        />
      ))}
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
      {socialAssets.stills.map((spec) => (
        <Composition
          key={spec.id}
          id={spec.id}
          component={SocialStill}
          durationInFrames={1}
          fps={timeline.fps}
          width={timeline.width}
          height={timeline.height}
          defaultProps={{ spec }}
        />
      ))}
      {socialAssets.shorts.map((spec) => {
        const range = resolveShortRange(spec);
        return (
          <Composition
            key={spec.id}
            id={spec.id}
            component={SocialShort}
            durationInFrames={range.durationInFrames}
            fps={timeline.fps}
            width={1080}
            height={1920}
            defaultProps={{ spec }}
          />
        );
      })}
    </>
  );
};
