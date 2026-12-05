import React from "react";
import { Globe2, Landmark, Layers, Scale, ShieldCheck } from "lucide-react";
import { useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CheckRow, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import { BrandChip, BrandLogo } from "../../ui/logos";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  sceneWindow,
  slideUpStyle,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const EcosystemChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p18, p19, p20] = clips;
  const b18 = clipRange(p18, chapter.startFrame, 0, 880);
  const b19 = clipRange(p19, chapter.startFrame, b18.end, 820);
  const b20 = clipRange(p20, chapter.startFrame, b19.end, 800);

  // Beat 18 cues (P18)
  const partnersCue = cueFrame(p18, "partners", 260, chapter.startFrame);
  const neutralCue = cueFrame(p18, "neutral", 430, chapter.startFrame);
  const toolkitsCue = cueFrame(p18, "toolkits", 510, chapter.startFrame);

  // Beat 19 cues (P19)
  const gardensCue = cueFrame(p19, "gardens", 220, chapter.startFrame);
  const delegateCue = cueFrame(p19, "delegate", 360, chapter.startFrame);
  const briefCue = cueFrame(p19, "brief", 530, chapter.startFrame);
  const busCue = cueFrame(p19, "bus", 680, chapter.startFrame);

  // Beat 20 cues (P20)
  const boundaryCue = cueFrame(p20, "boundary", 150, chapter.startFrame);
  const fasterCue = cueFrame(p20, "faster", 360, chapter.startFrame);
  const orgCue = cueFrame(p20, "organizational", 510, chapter.startFrame);
  const betweenCue = cueFrame(p20, "between", 720, chapter.startFrame);

  const w18 = sceneWindow(frame, b18.start, b18.end);
  const w19 = sceneWindow(frame, b19.start, b19.end);
  const w20 = sceneWindow(frame, b20.start, b20.end, { keepAtEnd: true });

  const pAdkToLg = progressBetween(frame, delegateCue, delegateCue + 36);
  const pLgToCrew = progressBetween(frame, briefCue, briefCue + 36);
  const busSnap = progressBetween(frame, busCue, busCue + 28);

  return (
    <Stage chapterIndex="07" chapterTitle="Ecosystem & Governance" tone="emerald">
      {/* Beat 18 SFX */}
      <Sfx name="pop-in" from={partnersCue} volume={0.28} />
      <Sfx name="chime-positive" from={neutralCue} durationInFrames={38} volume={0.3} />
      <Sfx name="swish" from={toolkitsCue} volume={0.26} />

      {/* Beat 19 SFX */}
      <Sfx name="pop-out" from={gardensCue} durationInFrames={30} volume={0.24} />
      <Sfx name="data-blip" from={delegateCue} volume={0.28} />
      <Sfx name="bubble-pop" from={briefCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={busCue} volume={0.3} />

      {/* Beat 20 SFX */}
      <Sfx name="slide" from={boundaryCue} durationInFrames={26} volume={0.26} />
      <Sfx name="click-subtle" from={fasterCue} volume={0.28} />
      <Sfx name="chime-positive" from={orgCue} durationInFrames={36} volume={0.28} />
      <Sfx name="success-ding" from={betweenCue} durationInFrames={34} volume={0.28} />

      {/* BEAT 18: Neutral Linux Foundation Governance */}
      <SceneBeat window={w18}>
        <div style={slideUpStyle(frame, fps, b18.start + 2, 14)}>
          <SectionTitle title="Neutral Open Governance & Ecosystem" tone="emerald" align="center" style={{ marginBottom: 40 }} />
        </div>

        <div style={{ width: 1640, margin: "0 auto", display: "flex", flexDirection: "column", gap: 40 }}>
          {/* 3-stage Governance Arc */}
          <div style={{ display: "grid", gridTemplateColumns: "1fr 64px 1.2fr 64px 1fr", alignItems: "center", gap: 10 }}>
            <div style={{ opacity: frame >= partnersCue ? 1 : 0.42 }}>
              <NodeBox
                tag="LAUNCH"
                title="50+ Launch Partners"
                subtitle="Initiated by Google alongside major enterprise & AI platforms"
                tone="cyan"
                glow={frame >= partnersCue}
              />
            </div>

            <svg width={64} height={40} viewBox="0 0 64 40">
              <SvgLink x1={4} y1={20} x2={60} y2={20} progress={frame >= neutralCue ? 1 : 0.3} tone="emerald" strokeWidth={4} arrow />
            </svg>

            <div style={{ opacity: frame >= neutralCue ? 1 : 0.4 }}>
              <NodeBox
                tag="NEUTRAL STEWARDSHIP"
                title="Linux Foundation"
                subtitle="Vendor-neutral governance & open specification roadmap"
                tone="emerald"
                glow={frame >= neutralCue}
              >
                <div style={{ marginTop: 14, display: "flex", alignItems: "center", gap: 10 }}>
                  <Landmark size={24} color={TOKENS.colors.accentEmerald} />
                  <Pill tone="emerald" size="sm">NO VENDOR LOCK-IN</Pill>
                </div>
              </NodeBox>
            </div>

            <svg width={64} height={40} viewBox="0 0 64 40">
              <SvgLink x1={4} y1={20} x2={60} y2={20} progress={frame >= toolkitsCue ? 1 : 0.3} tone="cyan" strokeWidth={4} arrow />
            </svg>

            <div style={{ opacity: frame >= toolkitsCue ? 1 : 0.4 }}>
              <NodeBox
                tag="OPEN CONFORMANCE"
                title="TCK & Official SDKs"
                subtitle="Shared test suites keep every runtime interoperable"
                tone="cyan"
                glow={frame >= toolkitsCue}
              />
            </div>
          </div>

          {/* Official SDKs & Languages Bar */}
          <div
            style={{
              padding: "28px 34px",
              borderRadius: 24,
              backgroundColor: "rgba(255,255,255,0.03)",
              border: `1.5px solid ${frame >= toolkitsCue ? TONE_STYLES.emerald.border : TOKENS.colors.border}`,
              opacity: frame >= toolkitsCue ? 1 : 0.32,
              display: "flex",
              alignItems: "center",
              justifyContent: "space-between",
              flexWrap: "wrap",
              gap: 16,
            }}
          >
            <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
              <Globe2 size={26} color={TOKENS.colors.accentEmerald} />
              <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 20, fontWeight: 700, color: TOKENS.colors.textSecondary }}>
                OFFICIAL OPEN-SOURCE SDKS:
              </span>
            </div>
            <div style={{ display: "flex", gap: 14, flexWrap: "wrap" }}>
              <BrandChip name="python" label="Python" size={24} tone="cyan" />
              <BrandChip name="typescript" label="TypeScript" size={24} tone="cyan" />
              <Pill tone="emerald" size="md">Go</Pill>
              <Pill tone="emerald" size="md">Java</Pill>
              <Pill tone="emerald" size="md">.NET / C#</Pill>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 19: Full-Canvas Cross-Framework Hub-and-Spoke Mesh (No SectionTitle) */}
      <SceneBeat window={w19}>
        <div style={{ position: "relative", width: 1760, height: 880, margin: "0 auto" }}>
          <svg
            width={1760}
            height={880}
            viewBox="0 0 1760 880"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* Central A2A Ring */}
            <circle
              cx={880}
              cy={440}
              r={148}
              fill="rgba(56, 189, 248, 0.08)"
              stroke={TOKENS.colors.accent}
              strokeWidth={4}
            />
            <circle
              cx={880}
              cy={440}
              r={174}
              fill="none"
              stroke={TONE_STYLES.cyan.border}
              strokeWidth={1.5}
              strokeDasharray="10 10"
            />

            {/* Spokes from 6 framework nodes to center ring */}
            <SvgLink x1={430} y1={170} x2={765} y2={350} progress={0.35 + pAdkToLg * 0.65} tone="cyan" strokeWidth={4} arrow />
            <SvgLink x1={995} y1={350} x2={1330} y2={170} progress={0.35 + pAdkToLg * 0.65} tone="cyan" strokeWidth={4} arrow />
            <SvgLink x1={1330} y1={196} x2={1010} y2={480} progress={pLgToCrew} tone="emerald" strokeWidth={4} />
            <SvgLink x1={995} y1={525} x2={1330} y2={700} progress={0.3 + pLgToCrew * 0.7} tone="emerald" strokeWidth={4} arrow />

            {/* Cloud/Workflow spokes snapping on "bus" */}
            <SvgLink x1={430} y1={700} x2={765} y2={525} progress={0.2 + busSnap * 0.8} tone="amber" strokeWidth={3.5} />
            <SvgLink x1={380} y1={440} x2={730} y2={440} progress={0.2 + busSnap * 0.8} tone="amber" strokeWidth={3.5} />
            <SvgLink x1={1380} y1={440} x2={1030} y2={440} progress={0.2 + busSnap * 0.8} tone="amber" strokeWidth={3.5} />

            {/* Live packets */}
            <SvgPacket x1={430} y1={170} x2={765} y2={350} progress={pAdkToLg} tone="cyan" radius={10} label="research" />
            <SvgPacket x1={995} y1={350} x2={1330} y2={170} progress={pAdkToLg} tone="cyan" radius={10} />
            <SvgPacket x1={995} y1={525} x2={1330} y2={700} progress={pLgToCrew} tone="emerald" radius={10} label="brief" />
          </svg>

          {/* Center Ring Label */}
          <div
            style={{
              position: "absolute",
              left: 740,
              top: 378,
              width: 280,
              textAlign: "center",
            }}
          >
            <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 800, color: TOKENS.colors.accent, letterSpacing: "0.1em" }}>
              OPEN WIRE BUS
            </div>
            <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 42, fontWeight: 800, color: TOKENS.colors.textPrimary, lineHeight: 1.1 }}>
              A2A
            </div>
            <div style={{ fontSize: 16, color: TOKENS.colors.textSecondary, marginTop: 4 }}>
              Any runtime · Any cloud
            </div>
          </div>

          {/* 6 Ecosystem Nodes */}
          <div style={{ position: "absolute", left: 70, top: 88, width: 360 }}>
            <NodeBox tag="PLANNER" title="Google ADK" subtitle="Orchestrates high-level goals" tone="cyan" glow={frame >= delegateCue} compact>
              <div style={{ marginTop: 10 }}>
                <BrandChip name="gcp" label="Google Cloud / ADK" size={18} tone="cyan" />
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 1330, top: 88, width: 360 }}>
            <NodeBox tag="RESEARCHER" title="LangGraph Service" subtitle="Stateful deep research graph" tone="cyan" glow={pAdkToLg > 0.5} compact>
              <div style={{ marginTop: 10 }}>
                <BrandChip name="langgraph" label="LangGraph" size={18} tone="cyan" />
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 1330, top: 636, width: 360 }}>
            <NodeBox tag="WRITER" title="CrewAI Specialist" subtitle="Drafts structured executive brief" tone="emerald" glow={pLgToCrew > 0.4} compact>
              <div style={{ marginTop: 10 }}>
                <Pill tone="emerald" size="sm">
                  <Layers size={15} /> CrewAI Agent
                </Pill>
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 70, top: 636, width: 360, opacity: 0.35 + busSnap * 0.65 }}>
            <NodeBox tag="CLOUD PLATFORM" title="AWS Bedrock Agent" subtitle="Enterprise cloud runtime" tone="amber" glow={busSnap > 0.6} compact>
              <div style={{ marginTop: 10, display: "flex", alignItems: "center", gap: 10 }}>
                <BrandLogo name="bedrock" size={24} />
                <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, color: TOKENS.colors.accentWarm }}>Bedrock + A2A</span>
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 40, top: 376, width: 340, opacity: 0.35 + busSnap * 0.65 }}>
            <NodeBox tag="WORKFLOW ENGINE" title="n8n / Custom API" subtitle="Automation pipelines" tone="amber" glow={busSnap > 0.6} compact>
              <div style={{ marginTop: 10 }}>
                <BrandChip name="n8n" label="n8n Workflows" size={18} tone="amber" />
              </div>
            </NodeBox>
          </div>

          <div style={{ position: "absolute", left: 1380, top: 376, width: 340, opacity: 0.35 + busSnap * 0.65 }}>
            <NodeBox tag="MANAGED AGENT" title="Vertex AI Engine" subtitle="Hosted enterprise fleet" tone="amber" glow={busSnap > 0.6} compact>
              <div style={{ marginTop: 10 }}>
                <BrandChip name="vertexai" label="Vertex AI" size={18} tone="amber" />
              </div>
            </NodeBox>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 20: Spacious 2-Column Decision Matrix (Keep at End) */}
      <SceneBeat window={w20}>
        <div style={slideUpStyle(frame, fps, b20.start + 2, 14)}>
          <SectionTitle title="When to Use A2A vs. Local Orchestration" tone="cyan" align="center" style={{ marginBottom: 34 }} />
        </div>

        <div style={{ width: 1640, margin: "0 auto", display: "flex", flexDirection: "column", gap: 30 }}>
          <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 38 }}>
            {/* Keep It Local */}
            <div
              style={{
                padding: "30px 32px",
                borderRadius: 24,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= fasterCue ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
                opacity: frame >= fasterCue ? 1 : 0.42,
                display: "flex",
                flexDirection: "column",
                gap: 16,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 6 }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.accentWarm }}>
                  Keep It Local (In-Process)
                </span>
                <Scale size={26} color={TOKENS.colors.accentWarm} />
              </div>
              <CheckRow label="Single team & single repo" detail="Shared memory buffer inside one process" status="FAST" tone="amber" active={frame >= fasterCue} />
              <CheckRow label="Tight sub-millisecond loops" detail="Direct function calls or local state graph" status="SIMPLE" tone="amber" active={frame >= fasterCue} />
              <CheckRow label="Unified local stack trace" detail="Zero network serialization overhead" status="LOW LATENCY" tone="amber" active={frame >= fasterCue} />
            </div>

            {/* Use A2A */}
            <div
              style={{
                padding: "30px 32px",
                borderRadius: 24,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${frame >= orgCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                boxShadow: frame >= orgCue ? `0 0 36px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: frame >= orgCue ? 1 : 0.42,
                display: "flex",
                flexDirection: "column",
                gap: 16,
              }}
            >
              <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", marginBottom: 6 }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 30, fontWeight: 700, color: TOKENS.colors.accentEmerald }}>
                  Reach for A2A (Network)
                </span>
                <ShieldCheck size={26} color={TOKENS.colors.accentEmerald} />
              </div>
              <CheckRow label="Cross-team & vendor boundaries" detail="Independent deploys, SLAs & ownership" status="DECOUPLED" tone="emerald" active={frame >= orgCue} />
              <CheckRow label="Mixed languages & frameworks" detail="Python ADK ↔ TypeScript ↔ LangGraph" status="PORTABLE" tone="emerald" active={frame >= orgCue} />
              <CheckRow label="Opaque enterprise security" detail="OAuth scopes without leaking internal tools" status="SAFE" tone="emerald" active={frame >= orgCue} />
            </div>
          </div>

          <div
            style={{
              textAlign: "center",
              opacity: fadeIn(frame, betweenCue - 8, 14),
            }}
          >
            <span
              style={{
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 44,
                fontWeight: 700,
                color: TOKENS.colors.accent,
              }}
            >
              Rule of thumb: Local orchestration inside a team · A2A between teams
            </span>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
