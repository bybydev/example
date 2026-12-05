import React from "react";
import { Cpu, FileCode2, Folder, Lock, Search, Terminal } from "lucide-react";
import { interpolate, useCurrentFrame, useVideoConfig } from "remotion";
import { Sfx } from "../../lib/audio";
import { TOKENS, TONE_STYLES } from "../../theme/tokens";
import { CodePanel, NodeBox, SvgLink, SvgPacket } from "../../ui/diagrams";
import {
  clipRange,
  cueFrame,
  fadeIn,
  progressBetween,
  pulse,
  sceneWindow,
  springAt,
} from "../../ui/motion";
import { AnimatedNumber, MeterBar, Pill, SceneBeat } from "../../ui/primitives";
import { Stage } from "../../ui/Stage";
import type { ChapterComponentProps } from "../index";

export const ProgressiveDisclosureChapter: React.FC<ChapterComponentProps> = ({
  chapter,
  clips,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const p5 = clips[0];
  const p6 = clips[1];
  const p7 = clips[2];
  const p8 = clips[3];

  const b5 = clipRange(p5, chapter.startFrame, 0, 780);
  const b6 = clipRange(p6, chapter.startFrame, b5.end, 820);
  const b7 = clipRange(p7, chapter.startFrame, b6.end, 820);
  const b8 = clipRange(p8, chapter.startFrame, b7.end, 820);

  const w5 = sceneWindow(frame, b5.start, b5.end);
  const w6 = sceneWindow(frame, b6.start, b6.end);
  const w7 = sceneWindow(frame, b7.start, b7.end);
  const w8 = sceneWindow(frame, b8.start, b8.end, { keepAtEnd: true });

  // Beat 5 cues
  const discoveryCue = cueFrame(p5, "discovery", 260, chapter.startFrame);
  const activationCue = cueFrame(p5, "activation", 450, chapter.startFrame);
  const executionCue = cueFrame(p5, "execution", 600, chapter.startFrame);

  // Beat 6 cues
  const scansCue = cueFrame(p6, "scans", 120, chapter.startFrame);
  const eightyCue = cueFrame(p6, "eighty", 340, chapter.startFrame);
  const thirtyCue = cueFrame(p6, "thirty", 460, chapter.startFrame);
  const ninetyCue = cueFrame(p6, "ninety", 680, chapter.startFrame);

  // Beat 7 cues
  const documentCue = cueFrame(p7, "document", 120, chapter.startFrame);
  const matchCue = cueFrame(p7, "match", 260, chapter.startFrame);
  const readingCue = cueFrame(p7, "reading", 440, chapter.startFrame);
  const untouchedCue = cueFrame(p7, "untouched", 660, chapter.startFrame);

  // Beat 8 cues
  const validationCue = cueFrame(p8, "validation", 180, chapter.startFrame);
  const terminalCue = cueFrame(p8, "terminal", 440, chapter.startFrame);
  const neverCue = cueFrame(p8, "never", 540, chapter.startFrame);
  const outputCue = cueFrame(p8, "output", 660, chapter.startFrame);

  // Beat 5 animations
  const t1On = frame >= discoveryCue;
  const t2On = frame >= activationCue;
  const t3On = frame >= executionCue;
  const link12 = progressBetween(frame, activationCue - 8, activationCue + 16);
  const link23 = progressBetween(frame, executionCue - 8, executionCue + 16);

  // Beat 6 animations
  const scanX = progressBetween(frame, scansCue, scansCue + 70);
  const barProgress = progressBetween(frame, thirtyCue, thirtyCue + 50);
  const heroProgress = progressBetween(frame, ninetyCue, ninetyCue + 36);

  // Beat 7 loop animations (4-node rectangle: TL -> TR -> BR -> BL -> TL)
  const edge1 = progressBetween(frame, matchCue - 12, matchCue + 12);
  const edge2 = progressBetween(frame, readingCue - 10, readingCue + 16);
  const edge3 = progressBetween(frame, readingCue + 14, untouchedCue - 10);
  const edge4 = progressBetween(frame, untouchedCue - 8, untouchedCue + 20);
  const loopPulse = pulse(frame, matchCue, 66);

  // Beat 8 animations
  const execPacket = progressBetween(frame, terminalCue, terminalCue + 42);
  const lockedOut = frame >= neverCue;
  const stdoutSpring = springAt(frame, fps, outputCue);

  return (
    <Stage chapterIndex="03" chapterTitle="Progressive Disclosure" tone="cyan">
      {/* Beat 5 SFX */}
      <Sfx name="pop-in" from={discoveryCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={activationCue} volume={0.34} />
      <Sfx name="success-ding" from={executionCue} durationInFrames={36} volume={0.3} />

      {/* Beat 6 SFX */}
      <Sfx name="ping-radar" from={scansCue} durationInFrames={48} volume={0.28} />
      <Sfx name="tick-digital" from={eightyCue} volume={0.3} />
      <Sfx name="scale-up" from={thirtyCue} durationInFrames={44} volume={0.28} />
      <Sfx name="chime-positive" from={ninetyCue} durationInFrames={48} volume={0.32} />

      {/* Beat 7 SFX */}
      <Sfx name="bubble-pop" from={documentCue} volume={0.3} />
      <Sfx name="magnetic-snap" from={matchCue} volume={0.34} />
      <Sfx name="data-blip" from={readingCue} volume={0.3} />
      <Sfx name="success-ding" from={untouchedCue} durationInFrames={36} volume={0.3} />

      {/* Beat 8 SFX */}
      <Sfx name="slide" from={validationCue} durationInFrames={30} volume={0.28} />
      <Sfx name="typing-loop" from={terminalCue} durationInFrames={60} volume={0.18} />
      <Sfx name="toggle-off" from={neverCue} volume={0.32} />
      <Sfx name="chime-positive" from={outputCue} durationInFrames={48} volume={0.32} />

      {/* BEAT 5: 3-Tier Progressive Disclosure Funnel (Full-Canvas Busy Diagram) */}
      <SceneBeat window={w5}>
        <div style={{ position: "relative", width: "100%", height: 760 }}>
          {/* SVG connectors between the 3 tiers */}
          <svg
            width={1760}
            height={760}
            viewBox="0 0 1760 760"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            <SvgLink
              x1={520}
              y1={360}
              x2={610}
              y2={360}
              progress={link12}
              tone="amber"
              strokeWidth={4}
              arrow
            />
            <SvgPacket
              x1={520}
              y1={360}
              x2={610}
              y2={360}
              progress={t2On ? pulse(frame, activationCue, 54) : 0}
              tone="amber"
              radius={8}
            />
            <SvgLink
              x1={1140}
              y1={360}
              x2={1230}
              y2={360}
              progress={link23}
              tone="emerald"
              strokeWidth={4}
              arrow
            />
            <SvgPacket
              x1={1140}
              y1={360}
              x2={1230}
              y2={360}
              progress={t3On ? pulse(frame, executionCue, 54) : 0}
              tone="emerald"
              radius={8}
            />
          </svg>

          <div
            style={{
              display: "grid",
              gridTemplateColumns: "510px 90px 520px 90px 510px",
              alignItems: "center",
              height: "100%",
            }}
          >
            {/* Tier 1: Discovery */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${t1On ? TOKENS.colors.accent : TOKENS.colors.border}`,
                borderRadius: 26,
                padding: "32px 30px",
                boxShadow: t1On ? `0 0 46px ${TOKENS.colors.accentGlow}` : "none",
                opacity: t1On ? 1 : 0.48,
                display: "flex",
                flexDirection: "column",
                gap: 20,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="cyan" size="md">
                  TIER 1 · DISCOVERY
                </Pill>
                <Search size={28} color={TOKENS.colors.accent} />
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
                Always in Context
              </div>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  borderRadius: 16,
                  padding: "16px 18px",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  lineHeight: 1.7,
                  color: TOKENS.colors.accent,
                }}
              >
                <div>name: pdf-invoice</div>
                <div>description: Generate branded PDFs...</div>
              </div>
              <MeterBar label="Startup Footprint" percent={12} tone="cyan" valueLabel="~80 tok/skill" />
            </div>

            <div />

            {/* Tier 2: Activation */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${t2On ? TOKENS.colors.accentWarm : TOKENS.colors.border}`,
                borderRadius: 26,
                padding: "32px 30px",
                boxShadow: t2On ? `0 0 46px ${TOKENS.colors.accentWarmGlow}` : "none",
                opacity: t2On ? 1 : 0.42,
                display: "flex",
                flexDirection: "column",
                gap: 20,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="amber" size="md">
                  TIER 2 · ACTIVATION
                </Pill>
                <FileCode2 size={28} color={TOKENS.colors.accentWarm} />
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
                Loaded on Match
              </div>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  borderRadius: 16,
                  padding: "16px 18px",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  lineHeight: 1.7,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                <div style={{ color: TOKENS.colors.accentWarm, fontWeight: 700 }}>SKILL.md Body</div>
                <div>1. Parse inputs &amp; constraints</div>
                <div>2. Follow numbered workflow</div>
                <div>3. Run verification checks</div>
              </div>
              <MeterBar label="Active Playbook" percent={46} tone="amber" valueLabel="~1K–3K tok" />
            </div>

            <div />

            {/* Tier 3: Execution */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${t3On ? TOKENS.colors.accentEmerald : TOKENS.colors.border}`,
                borderRadius: 26,
                padding: "32px 30px",
                boxShadow: t3On ? `0 0 46px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: t3On ? 1 : 0.42,
                display: "flex",
                flexDirection: "column",
                gap: 20,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <Pill tone="emerald" size="md">
                  TIER 3 · EXECUTION
                </Pill>
                <Terminal size={28} color={TOKENS.colors.accentEmerald} />
              </div>
              <div style={{ fontFamily: TOKENS.fonts.display, fontSize: 34, fontWeight: 700 }}>
                Fetched on Demand
              </div>
              <div
                style={{
                  backgroundColor: TOKENS.colors.surfaceMuted,
                  borderRadius: 16,
                  padding: "16px 18px",
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  lineHeight: 1.7,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                <div style={{ color: TOKENS.colors.accentEmerald, fontWeight: 700 }}>
                  scripts/ → stdout only
                </div>
                <div>references/ → edge-case lookup</div>
                <div>assets/ → templates &amp; fonts</div>
              </div>
              <MeterBar
                label="Script Source in Context"
                percent={4}
                tone="emerald"
                valueLabel="0 tok code"
              />
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 6: Tier 1 Discovery & Context Economics (Full-Canvas Busy Diagram) */}
      <SceneBeat window={w6}>
        <div style={{ display: "flex", flexDirection: "column", gap: 44 }}>
          {/* Top: 30 Skill Folders Scanner -> Compact Catalog */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1.2fr 120px 1fr",
              alignItems: "center",
              gap: 16,
            }}
          >
            {/* 30-folder grid with live radar sweep */}
            <div
              style={{
                position: "relative",
                backgroundColor: TOKENS.colors.surfaceMuted,
                border: `1.5px solid ${TOKENS.colors.borderStrong}`,
                borderRadius: 24,
                padding: 24,
                overflow: "hidden",
              }}
            >
              <div
                style={{
                  display: "flex",
                  justifyContent: "space-between",
                  marginBottom: 16,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 16,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                <span>30 INSTALLED SKILL DIRECTORIES</span>
                <span style={{ color: TOKENS.colors.accent }}>YAML HEADER ONLY</span>
              </div>
              <div
                style={{
                  display: "grid",
                  gridTemplateColumns: "repeat(6, 1fr)",
                  gap: 10,
                }}
              >
                {Array.from({ length: 30 }).map((_, idx) => {
                  const col = idx % 6;
                  const scanned = scanX >= col / 6;
                  return (
                    <div
                      key={idx}
                      style={{
                        height: 46,
                        borderRadius: 10,
                        backgroundColor: scanned
                          ? TONE_STYLES.cyan.bg
                          : "rgba(255,255,255,0.03)",
                        border: `1px solid ${
                          scanned ? TONE_STYLES.cyan.border : "rgba(255,255,255,0.08)"
                        }`,
                        display: "flex",
                        alignItems: "center",
                        justifyContent: "center",
                        gap: 6,
                      }}
                    >
                      <Folder
                        size={17}
                        color={scanned ? TOKENS.colors.accent : TOKENS.colors.textMuted}
                      />
                      <span
                        style={{
                          fontFamily: TOKENS.fonts.mono,
                          fontSize: 13,
                          color: scanned ? TOKENS.colors.accent : TOKENS.colors.textMuted,
                        }}
                      >
                        S{String(idx + 1).padStart(2, "0")}
                      </span>
                    </div>
                  );
                })}
              </div>

              {/* Animated cyan scanner beam */}
              {scanX > 0 && scanX < 1 ? (
                <div
                  style={{
                    position: "absolute",
                    top: 0,
                    bottom: 0,
                    left: `${scanX * 100}%`,
                    width: 6,
                    backgroundColor: TOKENS.colors.accent,
                    boxShadow: `0 0 28px 8px ${TOKENS.colors.accentGlow}`,
                  }}
                />
              ) : null}
            </div>

            <svg width={120} height={120} viewBox="0 0 120 120">
              <SvgLink
                x1={8}
                y1={60}
                x2={112}
                y2={60}
                progress={scanX}
                tone="cyan"
                strokeWidth={4}
                arrow
              />
            </svg>

            {/* Compact Catalog Card */}
            <div
              style={{
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${
                  frame >= eightyCue ? TOKENS.colors.accent : TOKENS.colors.border
                }`,
                borderRadius: 24,
                padding: "26px 28px",
                boxShadow: frame >= eightyCue ? `0 0 38px ${TOKENS.colors.accentGlow}` : "none",
                display: "flex",
                flexDirection: "column",
                gap: 16,
              }}
            >
              <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                <span style={{ fontFamily: TOKENS.fonts.display, fontSize: 28, fontWeight: 700 }}>
                  Tier 1 Catalog
                </span>
                <Pill tone="cyan" size="sm">
                  ~80 tok / skill
                </Pill>
              </div>
              <div
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  lineHeight: 1.75,
                  color: TOKENS.colors.textSecondary,
                }}
              >
                <div>• pdf-invoice: Generate branded PDFs...</div>
                <div>• sql-migration: Validate schema locks...</div>
                <div>• release-notes: Draft PR changelogs...</div>
                <div style={{ color: TOKENS.colors.textMuted }}>... + 27 more compact entries</div>
              </div>
            </div>
          </div>

          {/* Bottom: Token Savings Comparison + Big -94% Hero Stat */}
          <div
            style={{
              display: "grid",
              gridTemplateColumns: "1.45fr 0.55fr",
              gap: 44,
              alignItems: "center",
              paddingTop: 26,
              borderTop: `1px solid ${TOKENS.colors.border}`,
            }}
          >
            <div style={{ display: "flex", flexDirection: "column", gap: 28 }}>
              <MeterBar
                label="Mega-Prompt (30 Workflows Preloaded)"
                percent={barProgress * 100}
                tone="rose"
                valueLabel={`${Math.round(barProgress * 40000).toLocaleString("en-US")} tok`}
                height={34}
              />
              <MeterBar
                label="Tier 1 Catalog (30 Skills Metadata)"
                percent={barProgress * 6}
                tone="cyan"
                valueLabel={`${Math.round(barProgress * 2400).toLocaleString("en-US")} tok`}
                height={34}
              />
            </div>

            <div
              style={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                justifyContent: "center",
                padding: "28px 24px",
                borderRadius: 26,
                backgroundColor: TONE_STYLES.emerald.bg,
                border: `2px solid ${TOKENS.colors.accentEmerald}`,
                boxShadow:
                  frame >= ninetyCue ? `0 0 46px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                opacity: frame >= ninetyCue ? 1 : 0.3,
              }}
            >
              <AnimatedNumber
                from={0}
                to={94}
                progress={heroProgress}
                prefix="-"
                suffix="%"
                tone="emerald"
                size={84}
              />
              <span
                style={{
                  marginTop: 8,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 700,
                  color: TOKENS.colors.textPrimary,
                  letterSpacing: "0.06em",
                }}
              >
                STARTUP TOKENS SAVED
              </span>
            </div>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 7: Tier 2 Activation 4-Node Rectangular Loop (Full-Canvas Busy Diagram) */}
      <SceneBeat window={w7}>
        <div style={{ position: "relative", width: "100%", height: 760 }}>
          {/* 4-node non-overlapping rectangular polygon connectors */}
          <svg
            width={1760}
            height={760}
            viewBox="0 0 1760 760"
            style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
          >
            {/* Top edge: TL -> TR */}
            <SvgLink x1={690} y1={170} x2={1055} y2={170} progress={edge1} tone="cyan" strokeWidth={4} arrow />
            <SvgPacket
              x1={690}
              y1={170}
              x2={1055}
              y2={170}
              progress={frame >= matchCue ? loopPulse : 0}
              tone="cyan"
              label="PROMPT"
            />

            {/* Right edge: TR -> BR */}
            <SvgLink x1={1410} y1={310} x2={1410} y2={460} progress={edge2} tone="amber" strokeWidth={4} arrow />
            <SvgPacket
              x1={1410}
              y1={310}
              x2={1410}
              y2={460}
              progress={frame >= readingCue ? pulse(frame, readingCue, 54) : 0}
              tone="amber"
              label="read_file()"
            />

            {/* Bottom edge: BR -> BL */}
            <SvgLink x1={1055} y1={590} x2={690} y2={590} progress={edge3} tone="emerald" strokeWidth={4} arrow />
            <SvgPacket
              x1={1055}
              y1={590}
              x2={690}
              y2={590}
              progress={frame >= readingCue + 16 ? pulse(frame, readingCue + 16, 54) : 0}
              tone="emerald"
              label="INJECT PLAYBOOK"
            />

            {/* Left edge: BL -> TL */}
            <SvgLink x1={345} y1={460} x2={345} y2={310} progress={edge4} tone="emerald" strokeWidth={4} arrow />
          </svg>

          {/* Top-Left: User Prompt */}
          <div style={{ position: "absolute", left: 40, top: 64, width: 640 }}>
            <NodeBox
              tag="STEP 1 · USER REQUEST"
              title="Generate Q4 Branded PDF Invoice"
              subtitle="Natural developer prompt — no manual slash command required."
              tone="cyan"
              glow={frame >= documentCue}
            />
          </div>

          {/* Top-Right: Model + Tier 1 Index */}
          <div style={{ position: "absolute", right: 40, top: 44, width: 660 }}>
            <NodeBox
              tag="STEP 2 · TIER 1 ROUTING"
              title="Model Matches Intent Against Catalog"
              tone="amber"
              glow={frame >= matchCue}
            >
              <div
                style={{
                  marginTop: 14,
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 17,
                  display: "flex",
                  flexDirection: "column",
                  gap: 6,
                }}
              >
                <div
                  style={{
                    color: frame >= matchCue ? TOKENS.colors.accentEmerald : TOKENS.colors.textSecondary,
                    backgroundColor: frame >= matchCue ? TONE_STYLES.emerald.bg : "transparent",
                    padding: "6px 10px",
                    borderRadius: 8,
                    fontWeight: 700,
                  }}
                >
                  [✓] pdf-invoice — MATCHED
                </div>
                <div style={{ color: TOKENS.colors.textMuted, paddingLeft: 10 }}>
                  [ ] sql-migration · [ ] release-notes · +27 idle
                </div>
              </div>
            </NodeBox>
          </div>

          {/* Bottom-Right: Standard File Read Tool */}
          <div style={{ position: "absolute", right: 40, bottom: 52, width: 660 }}>
            <NodeBox
              tag="STEP 3 · STANDARD TOOL CALL (NO MAGIC API)"
              title='read_file("skills/pdf-invoice/SKILL.md")'
              subtitle="Fetches full Markdown playbook directly from local disk."
              tone="amber"
              glow={frame >= readingCue}
            />
          </div>

          {/* Bottom-Left: Active Task Context */}
          <div style={{ position: "absolute", left: 40, bottom: 52, width: 640 }}>
            <NodeBox
              tag="STEP 4 · ACTIVE CONTEXT"
              title="Only pdf-invoice Playbook Loaded"
              subtitle="Guides the rest of the task cleanly with zero cross-skill clutter."
              tone="emerald"
              glow={frame >= untouchedCue}
            >
              <div style={{ marginTop: 14, display: "flex", gap: 12 }}>
                <Pill tone="emerald" size="sm">
                  +1.4K tok active
                </Pill>
                <Pill tone="cyan" size="sm">
                  29 other skills untouched
                </Pill>
              </div>
            </NodeBox>
          </div>
        </div>
      </SceneBeat>

      {/* BEAT 8: Tier 3 Execution & Zero-Context Scripts (Full-Canvas Busy Diagram, keepAtEnd) */}
      <SceneBeat window={w8}>
        <div
          style={{
            display: "grid",
            gridTemplateColumns: "1.05fr 260px 0.95fr",
            alignItems: "center",
            gap: 16,
            height: 760,
          }}
        >
          {/* Left: Outside Context Sandbox */}
          <div
            style={{
              border: `2px dashed ${
                lockedOut ? TOKENS.colors.accentEmerald : TOKENS.colors.borderStrong
              }`,
              borderRadius: 28,
              padding: 28,
              backgroundColor: "rgba(23, 33, 56, 0.55)",
              display: "flex",
              flexDirection: "column",
              gap: 20,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <Pill tone="emerald" size="md">
                OUTSIDE CONTEXT WINDOW
              </Pill>
              <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                <Lock size={22} color={lockedOut ? TOKENS.colors.accentEmerald : TOKENS.colors.textMuted} />
                <span
                  style={{
                    fontFamily: TOKENS.fonts.mono,
                    fontSize: 15,
                    fontWeight: 700,
                    color: lockedOut ? TOKENS.colors.accentEmerald : TOKENS.colors.textMuted,
                  }}
                >
                  {lockedOut ? "0 TOK READ" : "ON DISK"}
                </span>
              </div>
            </div>

            <CodePanel
              title="scripts/validate_migration.py"
              badge="400 lines · ~3,200 tok"
              tone={frame >= validationCue ? "emerald" : "cyan"}
              fontSize={18}
              lines={[
                { text: "def check_migration(sql_path: str):", tone: "cyan" },
                { text: "    ast = parse_postgres_ddl(sql_path)" },
                { text: "    if not ast.has_lock_timeout():", tone: "amber", highlight: frame >= terminalCue },
                { text: '        return fail(line=14, err="missing lock_timeout")', tone: "rose", highlight: frame >= terminalCue },
                { text: "    verify_concurrent_indexes(ast)" },
                { text: "    verify_rollback_script(sql_path)" },
                { text: "    # ... 390 more lines never read by LLM ...", tone: "neutral" },
              ]}
            />

            <div
              style={{
                display: "flex",
                justifyContent: "space-between",
                alignItems: "center",
                padding: "12px 16px",
                borderRadius: 14,
                backgroundColor: "rgba(255,255,255,0.04)",
                fontFamily: TOKENS.fonts.mono,
                fontSize: 16,
                color: TOKENS.colors.textSecondary,
              }}
            >
              <span>references/postgres-locks.md</span>
              <span style={{ color: TOKENS.colors.accentWarm }}>Read ONLY on edge case</span>
            </div>
          </div>

          {/* Center: Shell Exec Gate */}
          <div style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: 14 }}>
            <div
              style={{
                width: 170,
                padding: "18px 16px",
                borderRadius: 20,
                backgroundColor: TOKENS.colors.surface,
                border: `2px solid ${
                  frame >= terminalCue ? TOKENS.colors.accentEmerald : TOKENS.colors.border
                }`,
                boxShadow:
                  frame >= terminalCue ? `0 0 36px ${TOKENS.colors.accentEmeraldGlow}` : "none",
                textAlign: "center",
              }}
            >
              <Cpu size={34} color={TOKENS.colors.accentEmerald} style={{ margin: "0 auto 8px" }} />
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 17, fontWeight: 800 }}>
                SHELL EXEC
              </div>
              <div style={{ fontFamily: TOKENS.fonts.mono, fontSize: 13, color: TOKENS.colors.textSecondary }}>
                Code stays on disk
              </div>
            </div>

            <svg width={240} height={80} viewBox="0 0 240 80">
              <SvgLink
                x1={10}
                y1={40}
                x2={230}
                y2={40}
                progress={execPacket}
                tone="emerald"
                strokeWidth={4}
                arrow
              />
              <SvgPacket
                x1={10}
                y1={40}
                x2={230}
                y2={40}
                progress={execPacket}
                tone="emerald"
                radius={9}
                label="STDOUT ONLY"
              />
            </svg>
          </div>

          {/* Right: Agent Context Window receiving compact stdout */}
          <div
            style={{
              backgroundColor: TOKENS.colors.surface,
              border: `2px solid ${
                frame >= outputCue ? TOKENS.colors.accent : TOKENS.colors.borderStrong
              }`,
              borderRadius: 28,
              padding: 30,
              boxShadow: frame >= outputCue ? `0 0 44px ${TOKENS.colors.accentGlow}` : "none",
              display: "flex",
              flexDirection: "column",
              gap: 24,
            }}
          >
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
              <Pill tone="cyan" size="md">
                AGENT CONTEXT WINDOW
              </Pill>
              <span
                style={{
                  fontFamily: TOKENS.fonts.mono,
                  fontSize: 18,
                  fontWeight: 800,
                  color: TOKENS.colors.accentEmerald,
                }}
              >
                28 tokens
              </span>
            </div>

            <div
              style={{
                opacity: 0.25 + stdoutSpring * 0.75,
                transform: `translateY(${interpolate(stdoutSpring, [0, 1], [16, 0])}px)`,
              }}
            >
              <CodePanel
                title="stdout · compact result"
                badge="DETERMINISTIC"
                tone="emerald"
                fontSize={19}
                lines={[
                  { text: "{" },
                  { text: '  "ok": false,', tone: "rose", highlight: frame >= outputCue },
                  { text: '  "line": 14,', tone: "amber" },
                  { text: '  "error": "missing lock_timeout"', tone: "emerald" },
                  { text: "}" },
                ]}
              />
            </div>

            <div
              style={{
                fontFamily: TOKENS.fonts.handwritten,
                fontSize: 36,
                fontWeight: 700,
                color: TOKENS.colors.accentEmerald,
                textAlign: "center",
                opacity: fadeIn(frame, outputCue + 8, 12),
              }}
            >
              Deterministic validation at ~0 token cost!
            </div>
          </div>
        </div>
      </SceneBeat>
    </Stage>
  );
};
