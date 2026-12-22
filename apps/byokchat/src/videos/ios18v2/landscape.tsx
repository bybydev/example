import React from "react";
import {
  AbsoluteFill,
  Img,
  Sequence,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { clamp, easeOut } from "@promo-kit/core";
import {
  BodyText,
  CheckGlyph,
  DirectLinkDiagram,
  Headline,
  IosSwitch,
  Kicker,
  Phone,
  RawCropCard,
  Scene,
  SfxCue,
} from "./components";
import { V2_PRIVACY_POINTS, V2_TOOLS } from "./data";
import { V2, V2_FONT, V2_MONO, V2_TIMING } from "./theme";

/* -------------------------------------------------------------------------- */
/*  01. Hook — Quiet typographic promise                                      */
/* -------------------------------------------------------------------------- */

const HookScene: React.FC = () => {
  return (
    <Scene duration={V2_TIMING.hook.duration} fadeIn={0} fadeOut={10} push={0.014}>
      <SfxCue name="thud-low" at={4} volume={0.28} />

      <AbsoluteFill
        style={{
          alignItems: "center",
          justifyContent: "center",
          flexDirection: "column",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={8} align="center" color={V2.violet}>
          BYOK Chat · iOS 1.8
        </Kicker>

        <div style={{ marginTop: 34 }}>
          <Headline
            align="center"
            size={152}
            lines={["Your AI.", "Your keys."]}
            highlightLine={1}
            start={14}
            stagger={10}
            lineHeight={1.0}
            letterSpacing={-5.4}
          />
        </div>

        <BodyText
          start={46}
          align="center"
          size={29}
          color={V2.sub}
          width={780}
          style={{ marginTop: 34 }}
        >
          The native AI workspace for iPhone.
        </BodyText>
      </AbsoluteFill>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  02. Meet BYOK Chat — real hero phone + calm promise                       */
/* -------------------------------------------------------------------------- */

const ChatScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 118, mass: 0.9 },
  });
  const intro = 1 - phoneP;
  const floatY = Math.sin((frame / 30) * 1.5) * 6;
  const drift = Math.min(1, frame / V2_TIMING.chat.duration);

  return (
    <Scene duration={V2_TIMING.chat.duration} fadeIn={0} fadeOut={10} push={0.006}>
      <SfxCue name="whoosh-soft" at={0} volume={0.2} />

      {/* Soft halo behind the phone */}
      <div
        style={{
          position: "absolute",
          right: 40,
          top: 10,
          width: 1040,
          height: 1040,
          borderRadius: "50%",
          background: `radial-gradient(circle, ${V2.violet}30 0%, ${V2.blue}16 36%, transparent 68%)`,
          opacity: phoneP,
        }}
      />

      <div
        style={{
          position: "absolute",
          left: 140,
          top: 0,
          bottom: 0,
          width: 830,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={8} color={V2.violet}>
          A native AI workspace
        </Kicker>
        <Headline
          lines={["BYOK Chat."]}
          size={132}
          highlightLine={0}
          start={14}
          letterSpacing={-4.8}
          lineHeight={1.0}
          style={{ marginTop: 26 }}
        />
        <Headline
          lines={["Every provider. One chat."]}
          size={58}
          start={28}
          stagger={5}
          letterSpacing={-2.2}
          style={{ marginTop: 26 }}
        />
        <BodyText start={46} width={710} size={27} style={{ marginTop: 24 }}>
          18+ built-in providers, local models &amp; custom endpoints — natively
          on iPhone.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          right: 180,
          top: 32,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translate(${intro * 64}px, ${intro * 46 + floatY}px) rotate(${-2 + intro * 5.5}deg) scale(${0.94 + 0.06 * phoneP + drift * 0.014})`,
          transformOrigin: "50% 58%",
        }}
      >
        <Phone
          image="iOS/1.8/01-chat-hero.png"
          width={500}
          finish="burgundy"
          glowColor="rgba(183, 131, 242, 0.34)"
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  03. Native rendering — real rich-render phone + macro crops               */
/* -------------------------------------------------------------------------- */

const RenderScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const phoneP = spring({
    frame: frame - 6,
    fps,
    config: { damping: 16, stiffness: 130, mass: 0.85 },
  });
  const crop1 = spring({
    frame: frame - 42,
    fps,
    config: { damping: 15, stiffness: 160, mass: 0.78 },
  });
  const crop2 = spring({
    frame: frame - 64,
    fps,
    config: { damping: 15, stiffness: 160, mass: 0.78 },
  });
  const crop3 = spring({
    frame: frame - 86,
    fps,
    config: { damping: 15, stiffness: 160, mass: 0.78 },
  });
  const floatA = Math.sin((frame / 30) * 1.6) * 6;
  const floatB = Math.sin((frame / 30) * 1.4 + 1.2) * 4;

  return (
    <Scene duration={V2_TIMING.render.duration} fadeIn={0} fadeOut={10} push={0.006}>
      <SfxCue name="swish" at={42} volume={0.18} />

      <div
        style={{
          position: "absolute",
          left: 120,
          top: 0,
          bottom: 0,
          width: 610,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={8} color={V2.violet}>
          Native rendering
        </Kicker>
        <Headline
          lines={["Not just text.", "Diagrams, tables", "& math."]}
          size={66}
          highlightLine={2}
          start={12}
          stagger={6}
          letterSpacing={-2.3}
          lineHeight={1.06}
          style={{ marginTop: 24 }}
        />
        <BodyText start={38} width={540} size={25} style={{ marginTop: 24 }}>
          Streaming markdown, Mermaid diagrams, tables and LaTeX — rendered
          natively.
        </BodyText>
      </div>

      {/* Real rich-render capture */}
      <div
        style={{
          position: "absolute",
          left: 770,
          top: 136 + floatA,
          opacity: interpolate(phoneP, [0, 0.4], [0, 1], clamp),
          transform: `translateY(${(1 - phoneP) * 54}px) rotate(${-2 + (1 - phoneP) * 4}deg) scale(${0.94 + 0.06 * phoneP})`,
        }}
      >
        <Phone
          image="iOS/1.8/03-chat-rich-render.png"
          width={392}
          finish="burgundy"
          glowColor="rgba(110, 139, 255, 0.32)"
        />
      </div>

      {/* Macro crops from the same real capture */}
      <div
        style={{
          position: "absolute",
          right: 118,
          top: 138,
          zIndex: 5,
          opacity: interpolate(crop1, [0, 0.45], [0, 1], clamp),
          transform: `translate(${(1 - crop1) * 84}px, ${floatB}px) rotate(${1.4 - (1 - crop1) * 2.4}deg)`,
        }}
      >
        <RawCropCard
          image="iOS/1.8/03-chat-rich-render.png"
          cropX={38}
          cropY={340}
          cropW={1130}
          cropH={540}
          displayWidth={520}
          label="Mermaid"
          accentColor={V2.violet}
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 160,
          top: 446,
          zIndex: 6,
          opacity: interpolate(crop2, [0, 0.45], [0, 1], clamp),
          transform: `translate(${(1 - crop2) * 92}px, ${-floatB * 0.7}px) rotate(${-1.1 + (1 - crop2) * 2}deg)`,
        }}
      >
        <RawCropCard
          image="iOS/1.8/03-chat-rich-render.png"
          cropX={38}
          cropY={1020}
          cropW={1130}
          cropH={760}
          displayWidth={540}
          label="Native Tables"
          accentColor={V2.blue}
        />
      </div>

      <div
        style={{
          position: "absolute",
          right: 112,
          bottom: 56,
          zIndex: 7,
          opacity: interpolate(crop3, [0, 0.45], [0, 1], clamp),
          transform: `translateY(${(1 - crop3) * 44 + floatB * 0.5}px) rotate(${1 - (1 - crop3) * 1.6}deg)`,
        }}
      >
        <RawCropCard
          image="iOS/1.8/03-chat-rich-render.png"
          cropX={38}
          cropY={1915}
          cropW={1130}
          cropH={265}
          displayWidth={480}
          label="LaTeX Math"
          accentColor={V2.sub}
        />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  04. Tools & MCP — live recreated toggles, no screenshot duplication       */
/* -------------------------------------------------------------------------- */

const ToolsScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const panelP = spring({
    frame: frame - 8,
    fps,
    config: { damping: 16, stiffness: 120, mass: 0.9 },
  });

  return (
    <Scene duration={V2_TIMING.tools.duration} fadeIn={0} fadeOut={10} push={0.006}>
      <SfxCue name="toggle-on" at={38} volume={0.2} />
      <SfxCue name="toggle-on" at={92} volume={0.2} />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 730,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.violet}>
          New in 1.8
        </Kicker>
        <Headline
          lines={["AI that fetches", "& remembers."]}
          size={88}
          highlightLine={1}
          start={10}
          stagger={7}
          letterSpacing={-3.4}
          style={{ marginTop: 26 }}
        />
        <BodyText start={30} width={640} size={26} style={{ marginTop: 26 }}>
          Web search, web fetch, saved memory and past-chat recall — plus remote
          MCP with per-tool approvals.
        </BodyText>
      </div>

      <div
        style={{
          position: "absolute",
          right: 110,
          top: 0,
          bottom: 0,
          width: 760,
          display: "flex",
          alignItems: "center",
          fontFamily: V2_FONT,
        }}
      >
        <div
          style={{
            width: "100%",
            borderRadius: 34,
            padding: "30px 34px 18px",
            boxSizing: "border-box",
            background:
              "linear-gradient(165deg, rgba(48, 37, 62, 0.78) 0%, rgba(24, 17, 34, 0.88) 100%)",
            border: "1px solid rgba(255,255,255,0.11)",
            boxShadow:
              "0 40px 90px rgba(0,0,0,0.48), inset 0 1px 0 rgba(255,255,255,0.08)",
            opacity: interpolate(panelP, [0, 0.45], [0, 1], clamp),
            transform: `translateY(${(1 - panelP) * 46}px) scale(${0.965 + 0.035 * panelP})`,
          }}
        >
          <div
            style={{
              display: "flex",
              justifyContent: "space-between",
              alignItems: "center",
              paddingBottom: 14,
              borderBottom: "1px solid rgba(255,255,255,0.08)",
              fontFamily: V2_MONO,
              fontSize: 13,
              fontWeight: 700,
              letterSpacing: 2.4,
              textTransform: "uppercase",
              color: V2.faint,
            }}
          >
            <span>Built-in tools</span>
            <span>v1.8</span>
          </div>

          {V2_TOOLS.map((item, idx) => {
            const rowP = spring({
              frame: frame - (14 + idx * 6),
              fps,
              config: { damping: 16, stiffness: 150, mass: 0.78 },
            });
            const toggleP = spring({
              frame: frame - item.toggleAt,
              fps,
              config: { damping: 14, stiffness: 200, mass: 0.72 },
            });
            const isLast = idx === V2_TOOLS.length - 1;
            return (
              <div
                key={item.name}
                style={{
                  position: "relative",
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "space-between",
                  gap: 24,
                  padding: "25px 2px",
                  borderBottom: isLast
                    ? undefined
                    : "1px solid rgba(255,255,255,0.07)",
                  opacity: interpolate(rowP, [0, 0.5], [0, 1], clamp),
                  transform: `translateX(${(1 - rowP) * 24}px)`,
                }}
              >
                <span
                  style={{
                    position: "absolute",
                    left: -34,
                    top: "50%",
                    width: 3,
                    height: 46,
                    marginTop: -23,
                    borderRadius: 999,
                    background: item.color,
                    opacity: toggleP,
                    transform: `scaleY(${0.4 + 0.6 * toggleP})`,
                  }}
                />
                <div style={{ flex: 1, minWidth: 0 }}>
                  <div
                    style={{
                      fontSize: 27,
                      fontWeight: 800,
                      letterSpacing: -0.6,
                      color: V2.ink,
                    }}
                  >
                    {item.name}
                  </div>
                  <div
                    style={{
                      marginTop: 6,
                      fontSize: 17,
                      lineHeight: 1.4,
                      color: V2.sub,
                    }}
                  >
                    {item.desc}
                  </div>
                </div>
                <IosSwitch progress={toggleP} accent={item.color} />
              </div>
            );
          })}
        </div>
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  05. Privacy — warm ivory canvas, direct-connection diagram                */
/* -------------------------------------------------------------------------- */

const PRIVACY_GRADIENT =
  "linear-gradient(96deg, #0F7F63 0%, #2B8A72 44%, #6D4AD8 100%)";

const PrivacyScene: React.FC = () => {
  const frame = useCurrentFrame();

  return (
    <Scene duration={V2_TIMING.privacy.duration} fadeIn={12} fadeOut={10} push={0.01}>
      <SfxCue name="chime-positive" at={22} volume={0.22} />

      {/* Warm paper canvas for contrast against the dark film */}
      <AbsoluteFill
        style={{
          background:
            "radial-gradient(circle at 72% 38%, #FFFDF8 0%, #F4EEE4 52%, #EBE2D4 100%)",
        }}
      />
      <div
        style={{
          position: "absolute",
          left: -180,
          top: -220,
          width: 780,
          height: 780,
          borderRadius: "50%",
          background:
            "radial-gradient(circle, rgba(15,127,99,0.12) 0%, transparent 64%)",
        }}
      />

      <div
        style={{
          position: "absolute",
          left: 130,
          top: 0,
          bottom: 0,
          width: 760,
          display: "flex",
          flexDirection: "column",
          justifyContent: "center",
          fontFamily: V2_FONT,
        }}
      >
        <Kicker start={6} color={V2.ivoryAccent}>
          Private by architecture
        </Kicker>
        <Headline
          lines={["Your keys.", "Your chats.", "Your iPhone."]}
          size={88}
          lineHeight={1.02}
          color={V2.ivoryInk}
          highlightLine={2}
          gradient={PRIVACY_GRADIENT}
          start={10}
          stagger={6}
          letterSpacing={-3.4}
          style={{ marginTop: 24 }}
        />

        <div
          style={{
            marginTop: 34,
            display: "flex",
            flexDirection: "column",
            gap: 16,
          }}
        >
          {V2_PRIVACY_POINTS.map((point, idx) => {
            const p = interpolate(frame - (28 + idx * 7), [0, 16], [0, 1], {
              ...clamp,
              easing: easeOut,
            });
            return (
              <div
                key={point}
                style={{
                  display: "flex",
                  alignItems: "center",
                  gap: 14,
                  opacity: p,
                  transform: `translateX(${(1 - p) * 18}px)`,
                }}
              >
                <span
                  style={{
                    width: 28,
                    height: 28,
                    borderRadius: "50%",
                    background: "rgba(15,127,99,0.12)",
                    display: "inline-flex",
                    alignItems: "center",
                    justifyContent: "center",
                    flexShrink: 0,
                  }}
                >
                  <CheckGlyph size={15} color={V2.ivoryAccent} />
                </span>
                <span
                  style={{
                    fontSize: 24,
                    fontWeight: 600,
                    color: V2.ivorySub,
                  }}
                >
                  {point}
                </span>
              </div>
            );
          })}
        </div>
      </div>

      <div
        style={{
          position: "absolute",
          right: 88,
          top: 0,
          bottom: 0,
          display: "flex",
          alignItems: "center",
        }}
      >
        <DirectLinkDiagram start={4} />
      </div>
    </Scene>
  );
};

/* -------------------------------------------------------------------------- */
/*  06. End card                                                              */
/* -------------------------------------------------------------------------- */

const FinaleScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const iconP = spring({
    frame: frame - 2,
    fps,
    config: { damping: 14, stiffness: 150, mass: 0.85 },
  });
  const ctaP = spring({
    frame: frame - 28,
    fps,
    config: { damping: 15, stiffness: 170, mass: 0.8 },
  });
  const metaP = interpolate(frame - 22, [0, 16], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const urlP = interpolate(frame - 38, [0, 16], [0, 1], {
    ...clamp,
    easing: easeOut,
  });
  const pulse = 1 + Math.sin(((frame - 48) / 30) * 2.4) * 0.012;

  return (
    <Scene duration={V2_TIMING.finale.duration} fadeIn={10} fadeOut={0} push={0.01}>
      <SfxCue name="success-ding" at={30} volume={0.22} />

      <AbsoluteFill
        style={{
          alignItems: "center",
          justifyContent: "center",
          flexDirection: "column",
          fontFamily: V2_FONT,
          textAlign: "center",
        }}
      >
        <div
          style={{
            position: "relative",
            marginBottom: 26,
            width: 166,
            height: 166,
            opacity: interpolate(iconP, [0, 0.4], [0, 1], clamp),
            transform: `scale(${0.55 + 0.45 * iconP})`,
          }}
        >
          <div
            style={{
              position: "absolute",
              inset: -64,
              borderRadius: "50%",
              background:
                "radial-gradient(circle, rgba(183,131,242,0.42) 0%, rgba(110,139,255,0.2) 44%, transparent 72%)",
              filter: "blur(20px)",
            }}
          />
          <Img
            src={staticFile("shared/icon.png")}
            style={{
              position: "relative",
              width: 166,
              height: 166,
              borderRadius: 40,
              display: "block",
              boxShadow:
                "0 26px 64px rgba(0,0,0,0.6), 0 0 0 1.5px rgba(255,255,255,0.16)",
            }}
          />
        </div>

        <Headline
          align="center"
          lines={["BYOK Chat"]}
          size={112}
          start={10}
          letterSpacing={-4.0}
          lineHeight={1.0}
        />

        <Headline
          align="center"
          lines={["Your AI. Your keys."]}
          size={48}
          highlightLine={0}
          start={16}
          letterSpacing={-1.4}
          style={{ marginTop: 8 }}
        />

        <div
          style={{
            marginTop: 14,
            fontFamily: V2_MONO,
            fontSize: 20,
            fontWeight: 600,
            letterSpacing: 1.2,
            color: V2.sub,
            opacity: metaP,
            transform: `translateY(${(1 - metaP) * 10}px)`,
          }}
        >
          Free to start on iPhone &amp; Mac
        </div>

        <div
          style={{
            marginTop: 34,
            padding: "22px 48px",
            borderRadius: 999,
            background: "linear-gradient(135deg, #FFFFFF 0%, #F0E4FF 100%)",
            color: "#130E1B",
            fontSize: 28,
            fontWeight: 800,
            letterSpacing: -0.5,
            boxShadow:
              "0 22px 58px rgba(183, 131, 242, 0.34), 0 0 0 1px rgba(255,255,255,0.55)",
            opacity: interpolate(ctaP, [0, 0.5], [0, 1], clamp),
            transform: `translateY(${(1 - ctaP) * 22}px) scale(${frame > 48 ? pulse : 0.92 + 0.08 * ctaP})`,
          }}
        >
          Available on the App Store
        </div>

        <div
          style={{
            marginTop: 22,
            fontFamily: V2_MONO,
            fontSize: 23,
            fontWeight: 700,
            letterSpacing: 1.4,
            color: "#D8B4FE",
            opacity: urlP,
            transform: `translateY(${(1 - urlP) * 8}px)`,
          }}
        >
          byok.pro
        </div>
      </AbsoluteFill>
    </Scene>
  );
};

export const V2LandscapeComposition: React.FC = () => {
  return (
    <>
      <Sequence
        from={V2_TIMING.hook.start}
        durationInFrames={V2_TIMING.hook.duration}
        name="01 Hook"
      >
        <HookScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.chat.start}
        durationInFrames={V2_TIMING.chat.duration}
        name="02 Chat"
      >
        <ChatScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.render.start}
        durationInFrames={V2_TIMING.render.duration}
        name="03 Render"
      >
        <RenderScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.tools.start}
        durationInFrames={V2_TIMING.tools.duration}
        name="04 Tools"
      >
        <ToolsScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.privacy.start}
        durationInFrames={V2_TIMING.privacy.duration}
        name="05 Privacy"
      >
        <PrivacyScene />
      </Sequence>
      <Sequence
        from={V2_TIMING.finale.start}
        durationInFrames={V2_TIMING.finale.duration}
        name="06 Finale"
      >
        <FinaleScene />
      </Sequence>
    </>
  );
};
