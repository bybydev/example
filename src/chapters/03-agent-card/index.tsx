import React from "react";
import { Globe, KeyRound, Search, ShieldAlert, ShieldCheck } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { Stage } from "../../ui/Stage";
import { CodePanel, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import type { CodeLine } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  progressBetween,
  sceneWindow,
  slideUpStyle,
  springAt,
} from "../../ui/motion";
import { Pill, SceneBeat, SectionTitle } from "../../ui/primitives";
import type { ChapterComponentProps } from "../index";

export const AgentCardChapter: React.FC<ChapterComponentProps> = ({ chapter, clips }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const [p5, p6, p7] = clips;
  const b5 = clipRange(p5, chapter.startFrame, 0, 900);
  const b6 = clipRange(p6, chapter.startFrame, b5.end, 900);
  const b7 = clipRange(p7, chapter.startFrame, b6.end, 900);

  // Beat 5 cues (P5)
  const introCue = cueFrame(p5, "introduction", 70, chapter.startFrame);
  const addressCue = cueFrame(p5, "address", 320, chapter.startFrame);
  const passportCue = cueFrame(p5, "passport", 700, chapter.startFrame);

  // Beat 6 cues (P6)
  const identityCue = cueFrame(p6, "identity", 180, chapter.startFrame);
  const capabilitiesCue = cueFrame(p6, "capabilities", 300, chapter.startFrame);
  const skillsCue = cueFrame(p6, "skills", 480, chapter.startFrame);
  const tokensCue = cueFrame(p6, "tokens", 740, chapter.startFrame);

  // Beat 7 cues (P7)
  const domainCue = cueFrame(p7, "domain", 220, chapter.startFrame);
  const registryCue = cueFrame(p7, "registry", 390, chapter.startFrame);
  const signatureCue = cueFrame(p7, "signature", 620, chapter.startFrame);
  const hijackingCue = cueFrame(p7, "hijacking", 780, chapter.startFrame);

  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end);
  const w7 = sceneWindow(frame, b7.start, b7.end, { keepAtEnd: true });

  const getPkt = progressBetween(frame, addressCue, addressCue + 40);
  const resPkt = progressBetween(frame, addressCue + 46, addressCue + 84);
  const cardSpring = springAt(frame, fps, passportCue, { damping: 16, stiffness: 150 });

  // Active JSON section in Beat 6
  const activeSec =
    frame >= tokensCue
      ? 4
      : frame >= skillsCue
        ? 3
        : frame >= capabilitiesCue
          ? 2
          : frame >= identityCue
            ? 1
            : 0;

  const cardJsonLines: CodeLine[] = [
    { text: "{", tone: "neutral" },
    { text: '  "name": "Invoice Auditor",', tone: activeSec === 1 ? "cyan" : undefined, highlight: activeSec === 1 },
    { text: '  "url": "https://finance.corp/a2a",', tone: activeSec === 1 ? "cyan" : undefined, highlight: activeSec === 1 },
    { text: '  "version": "1.0.0",', tone: activeSec === 1 ? "cyan" : undefined, highlight: activeSec === 1 },
    { text: '  "capabilities": {', tone: activeSec === 2 ? "amber" : undefined, highlight: activeSec === 2 },
    { text: '    "streaming": true,', tone: activeSec === 2 ? "amber" : undefined, highlight: activeSec === 2 },
    { text: '    "pushNotifications": true', tone: activeSec === 2 ? "amber" : undefined, highlight: activeSec === 2 },
    { text: "  },", tone: activeSec === 2 ? "amber" : undefined, highlight: activeSec === 2 },
    { text: '  "defaultInputModes": ["text", "file", "data"],', tone: activeSec === 3 ? "emerald" : undefined, highlight: activeSec === 3 },
    { text: '  "skills": [{', tone: activeSec === 3 ? "emerald" : undefined, highlight: activeSec === 3 },
    { text: '    "id": "audit_invoice",', tone: activeSec === 3 ? "emerald" : undefined, highlight: activeSec === 3 },
    { text: '    "examples": ["Verify Q4 vendor receipt"]', tone: activeSec === 3 ? "emerald" : undefined, highlight: activeSec === 3 },
    { text: "  }],", tone: activeSec === 3 ? "emerald" : undefined, highlight: activeSec === 3 },
    { text: '  "securitySchemes": {', tone: activeSec === 4 ? "rose" : undefined, highlight: activeSec === 4 },
    { text: '    "oauth2": { "type": "oauth2", "flows": { ... } }', tone: activeSec === 4 ? "rose" : undefined, highlight: activeSec === 4 },
    { text: "  }", tone: activeSec === 4 ? "rose" : undefined, highlight: activeSec === 4 },
    { text: "}", tone: "neutral" },
  ];

  const hijackP = progressBetween(frame, hijackingCue, hijackingCue + 30);

  return (
    <Stage chapterIndex="03" chapterTitle="The Agent Card" tone="cyan">
      {/* Beat 5 SFX */}
      <Sfx name="pop-in" from={introCue} volume={0.28} />
      <Sfx name="data-blip" from={addressCue} volume={0.28} />
      <Sfx name="camera-shutter" from={passportCue} volume={0.3} />

      {/* Beat 6 SFX */}
      <Sfx name="click-subtle" from={identityCue} volume={0.28} />
      <Sfx name="toggle-on" from={capabilitiesCue} durationInFrames={30} volume={0.26} />
      <Sfx name="marker-draw" from={skillsCue} volume={0.28} />
      <Sfx name="magnetic-snap" from={tokensCue} volume={0.3} />

      {/* Beat 7 SFX */}
      <Sfx name="pop-in" from={domainCue} volume={0.28} />
      <Sfx name="ping-radar" from={registryCue} durationInFrames={36} volume={0.25} />
      <Sfx name="success-ding" from={signatureCue} durationInFrames={34} volume={0.3} />
      <Sfx name="error-buzz" from={hijackingCue} volume={0.24} />

      {/* BEAT 5: Full-Canvas HTTP Discovery Handshake + Passport Card (No SectionTitle) */}
      <SceneBeat window={w5}>
        <div style={{ position: "relative", width: 1760, height: 880, margin: "0 auto" }}>
          <svg
            width={1760}
            height={880}
            viewBox="0 0 1760 880"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* GET /.well-known/agent-card.json */}
            <SvgLink x1={470} y1={164} x2={1290} y2={164} progress={0.25 + getPkt * 0.75} tone="cyan" strokeWidth={4.5} arrow />
            <SvgPacket x1={470} y1={164} x2={1290} y2={164} progress={getPkt} tone="cyan" radius={10} label="GET" />

            {/* 200 OK JSON Card */}
            <SvgLink x1={1290} y1={224} x2={470} y2={224} progress={resPkt} tone="emerald" strokeWidth={4.5} arrow />
            <SvgPacket x1={1290} y1={224} x2={470} y2={224} progress={resPkt} tone="emerald" radius={10} label="200 OK" />

            {/* Subtle connector down to passport */}
            <SvgLink x1={880} y1={236} x2={880} y2={352} progress={cardSpring} tone="cyan" dashed strokeWidth={3} />
          </svg>

          {/* Left Client Node */}
          <div style={{ position: "absolute", left: 90, top: 108, width: 374, ...slideUpStyle(frame, fps, b5.start + 4, 16) }}>
            <NodeBox tag="CALLER" title="Client Agent" subtitle="Needs a specialist" tone="cyan" glow={frame >= introCue} />
          </div>

          {/* Right Remote Server Node */}
          <div style={{ position: "absolute", left: 1296, top: 108, width: 374, ...slideUpStyle(frame, fps, b5.start + 8, 16) }}>
            <NodeBox tag="REMOTE A2A SERVER" title="finance.corp" subtitle="Publishes discovery card" tone="emerald" glow={resPkt > 0.2} />
          </div>

          {/* Endpoint Path Pill */}
          <div
            style={{
              position: "absolute",
              left: 615,
              top: 106,
              opacity: 0.35 + getPkt * 0.65,
            }}
          >
            <Pill tone="cyan" size="md">
              GET /.well-known/agent-card.json
            </Pill>
          </div>

          {/* Hero Digital Passport Card */}
          <div
            style={{
              position: "absolute",
              left: 440,
              top: 356,
              width: 880,
              opacity: 0.25 + cardSpring * 0.75,
              transform: `scale(${interpolate(cardSpring, [0, 1], [0.94, 1])})`,
            }}
          >
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${cardSpring > 0.4 ? TOKENS.colors.accent : TOKENS.colors.borderStrong}`,
                borderRadius: 28,
                padding: "32px 38px",
                boxShadow:
                  cardSpring > 0.4
                    ? `0 0 50px ${TOKENS.colors.accentGlow}, 0 24px 48px rgba(0,0,0,0.45)`
                    : "0 18px 40px rgba(0,0,0,0.35)",
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 22 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
                  <Globe size={32} color={TOKENS.colors.accent} />
                  <div>
                    <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 14, fontWeight: 700, color: TOKENS.colors.accent, letterSpacing: "0.1em" }}>
                      MACHINE-READABLE PASSPORT
                    </div>
                    <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
                      Invoice Auditor Agent
                    </div>
                  </div>
                </div>
                <Pill tone="emerald" size="md">A2A v1.0</Pill>
              </div>

              <div
                style={{
                  display: "grid",
                  gridTemplateColumns: "1fr 1fr",
                  gap: 18,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  color: TOKENS.colors.textSecondary,
                  marginBottom: 22,
                }}
              >
                <div>
                  <span style={{ color: TOKENS.colors.textMuted }}>endpoint: </span>
                  <span style={{ color: TOKENS.colors.textPrimary }}>https://finance.corp/a2a</span>
                </div>
                <div>
                  <span style={{ color: TOKENS.colors.textMuted }}>capabilities: </span>
                  <span style={{ color: TOKENS.colors.accentWarm }}>streaming · push</span>
                </div>
              </div>

              <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
                <Pill tone="cyan" size="sm">skill: audit_invoice</Pill>
                <Pill tone="cyan" size="sm">skill: verify_tax_id</Pill>
                <Pill tone="emerald" size="sm">modes: text · file · data</Pill>
                <Pill tone="amber" size="sm">auth: OAuth 2.0</Pill>
              </div>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 6: Split Code + 4 Live Annotations (No SectionTitle) */}
      <SceneBeat window={w6}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.32fr 0.88fr",
            gap: 44,
            alignItems: "center",
            width: 1700,
            margin: "0 auto",
          }}
        >
          <div style={slideUpStyle(frame, fps, b6.start + 4, 14)}>
            <CodePanel
              title="agent-card.json"
              badge="DISCOVERY CONTRACT"
              tone={activeSec === 4 ? "rose" : activeSec === 3 ? "emerald" : activeSec === 2 ? "amber" : "cyan"}
              lines={cardJsonLines}
              fontSize={21}
            />
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: 22 }}>
            {[
              {
                num: "01",
                title: "Identity & Endpoint",
                desc: "Human-readable name, service URL, and protocol version.",
                tone: "cyan" as const,
                active: activeSec >= 1,
                focused: activeSec === 1,
              },
              {
                num: "02",
                title: "Capability Flags",
                desc: "Declares SSE streaming and async push notification support.",
                tone: "amber" as const,
                active: activeSec >= 2,
                focused: activeSec === 2,
              },
              {
                num: "03",
                title: "Skills & Modalities",
                desc: "Concrete jobs, example prompts, plus text, file, or JSON inputs.",
                tone: "emerald" as const,
                active: activeSec >= 3,
                focused: activeSec === 3,
              },
              {
                num: "04",
                title: "Security Schemes",
                desc: "Specifies OAuth 2.0, mTLS, or API keys required by callers.",
                tone: "rose" as const,
                active: activeSec >= 4,
                focused: activeSec === 4,
              },
            ].map((item) => {
              const t = TONE_STYLES[item.tone];
              return (
                <div
                  key={item.num}
                  style={{
                    padding: "20px 24px",
                    borderRadius: 18,
                    backgroundColor: item.focused ? t.bg : "rgba(255,255,255,0.025)",
                    borderLeft: `4px solid ${item.active ? t.main : TOKENS.colors.border}`,
                    borderTop: `1px solid ${item.focused ? t.border : "rgba(255,255,255,0.06)"}`,
                    borderRight: `1px solid ${item.focused ? t.border : "rgba(255,255,255,0.06)"}`,
                    borderBottom: `1px solid ${item.focused ? t.border : "rgba(255,255,255,0.06)"}`,
                    opacity: item.active ? 1 : 0.36,
                  }}
                >
                  <div style={{ display: "flex", alignItems: "center", gap: 12, marginBottom: 6 }}>
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 16, fontWeight: 800, color: t.main }}>
                      {item.num}
                    </span>
                    <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 26, fontWeight: 700, color: TOKENS.colors.textPrimary }}>
                      {item.title}
                    </span>
                  </div>
                  <div style={{ fontSize: 19, color: TOKENS.colors.textSecondary, lineHeight: 1.38 }}>
                    {item.desc}
                  </div>
                </div>
              );
            })}
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 7: Spacious 3-Column Discovery & Trust Modes (Keep at End) */}
      <SceneBeat window={w7}>
        <div style={slideUpStyle(frame, fps, b7.start + 2, 14)}>
          <SectionTitle title="Three Ways Agents Discover & Trust Cards" tone="cyan" align="center" style={{ marginBottom: 42 }} />
        </div>

        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1fr 1fr 1fr",
            gap: 36,
            width: 1680,
            margin: "0 auto",
          }}
        >
          {/* Mode 1: Well-known URL */}
          <div style={{ opacity: frame >= domainCue ? 1 : 0.38 }}>
            <NodeBox
              tag="01 · OPEN WEB"
              title="Well-Known Domain"
              subtitle="Direct HTTPS fetch at /.well-known/agent-card.json for public or partner agents."
              tone="cyan"
              glow={frame >= domainCue}
              style={{ height: 390, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
            >
              <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 16 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <Globe size={34} color={TOKENS.colors.accent} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.accent }}>
                    https://domain/.well-known/
                  </span>
                </div>
                <Pill tone="cyan" size="sm">Zero central registry needed</Pill>
              </div>
            </NodeBox>
          </div>

          {/* Mode 2: Curated Registry */}
          <div style={{ opacity: frame >= registryCue ? 1 : 0.38 }}>
            <NodeBox
              tag="02 · ENTERPRISE"
              title="Private Agent Registry"
              subtitle="Curated internal catalog indexing approved specialists searchable by skill tags."
              tone="amber"
              glow={frame >= registryCue}
              style={{ height: 390, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
            >
              <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 16 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <Search size={34} color={TOKENS.colors.accentWarm} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.accentWarm }}>
                    query(skill="invoice_audit")
                  </span>
                </div>
                <Pill tone="amber" size="sm">Approved fleet discovery</Pill>
              </div>
            </NodeBox>
          </div>

          {/* Mode 3: Signed Cards */}
          <div style={{ opacity: frame >= signatureCue ? 1 : 0.38 }}>
            <NodeBox
              tag="03 · HIGH TRUST"
              title="Signed Agent Cards"
              subtitle="Cryptographic JWS signatures verified against a trusted public key before delegation."
              tone="emerald"
              glow={frame >= signatureCue}
              style={{ height: 390, display: "flex", flexDirection: "column", justifyContent: "space-between" }}
            >
              <div style={{ marginTop: 24, display: "flex", flexDirection: "column", gap: 14 }}>
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <ShieldCheck size={34} color={TOKENS.colors.accentEmerald} />
                  <KeyRound size={26} color={TOKENS.colors.accentEmerald} />
                  <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 18, color: TOKENS.colors.accentEmerald }}>
                    signature: VERIFIED
                  </span>
                </div>
                {frame >= hijackingCue ? (
                  <div
                    style={{
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 10,
                      padding: "10px 14px",
                      borderRadius: 12,
                      backgroundColor: TONE_STYLES.rose.bg,
                      border: `1.5px solid ${TOKENS.colors.accentRose}`,
                      opacity: hijackP,
                    }}
                  >
                    <ShieldAlert size={20} color={TOKENS.colors.accentRose} />
                    <span style={{ fontFamily: TOKENS.fonts.mono, fontSize: 15, fontWeight: 700, color: TOKENS.colors.accentRose }}>
                      Spoofed endpoint BLOCKED
                    </span>
                  </div>
                ) : (
                  <Pill tone="emerald" size="sm">Tamper-proof metadata</Pill>
                )}
              </div>
            </NodeBox>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
