import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { clamp, easeOut } from "@promo-kit/core";
import { FitBox, usePromoLayout } from "../layout";
import {
  BeatTransition,
  FramedPhone,
  KineticCopyBlock,
  SfxCue,
} from "../primitives";
import { AUBERGINE, IOS18_FONT, IOS18_MONO, MORPH_THEMES } from "../theme";

/**
 * Scene 7 (1275-1515f, 8.0s):
 * - Part A (0..124): Live Theme Morph cycling every 20 frames across 6 real BYOKchatThemes.swift
 *   palettes (Aubergine -> Midnight -> Evergreen -> Velvet -> Ember -> Daylight) beside real 10-settings-themes.png.
 * - Part B (124..240): Snaps into Privacy by Design — Apple Keychain vault + encrypted direct path
 *   (iPhone -> Your Provider API) with zero proxy server + .byokchat backup.
 */
export const ThemesPrivacyScene: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const L = usePromoLayout();

  const swapP = interpolate(frame, [118, 132], [0, 1], {
    ...clamp,
    easing: easeOut,
  });

  // Active morphed theme (cycles every 20 frames in Part A)
  const themeIdx = Math.min(
    MORPH_THEMES.length - 1,
    Math.floor(Math.max(0, frame - 6) / 19)
  );
  const activeTheme = MORPH_THEMES[themeIdx];
  const floatY = Math.sin((frame / 30) * 1.9) * 6;

  // Part B Keychain beam pulse
  const beamP = interpolate((frame - 134) % 45, [0, 44], [0, 1], clamp);
  const vaultSpring = spring({
    frame: frame - 132,
    fps,
    config: { damping: 14, stiffness: 170, mass: 0.75 },
  });

  return (
    <BeatTransition duration={240} enter="whip-left" exit="zoom-out">
      <SfxCue name="bubble-pop" at={25} volume={0.24} />
      <SfxCue name="bubble-pop" at={44} volume={0.24} />
      <SfxCue name="bubble-pop" at={63} volume={0.24} />
      <SfxCue name="bubble-pop" at={82} volume={0.24} />
      <SfxCue name="bubble-pop" at={101} volume={0.24} />
      <SfxCue name="whoosh-fast" at={120} volume={0.34} />
      <SfxCue name="power-up" at={134} volume={0.3} />
      <SfxCue name="success-ding" at={168} volume={0.3} />

      <KineticCopyBlock
        eyebrow={swapP < 0.5 ? "Handcrafted Themes" : "Private by Design"}
        headlineLines={
          swapP < 0.5
            ? ["A theme for", "every mood."]
            : ["Keys in Keychain.", "Chats on-device."]
        }
        highlightLine={1}
        subtitle={
          swapP < 0.5
            ? "Aubergine, Midnight, Evergreen, Velvet, Ember, Daylight & more — live native switching."
            : "Direct device-to-provider requests. Zero proxy servers. Portable .byokchat backups."
        }
        chips={
          swapP < 0.5
            ? ["Aubergine", "Midnight", "Daylight", "+ Pro Themes"]
            : ["Apple Keychain", "Zero Proxy", ".byokchat Backup"]
        }
        accent={swapP < 0.5 ? activeTheme.accent : "#34D399"}
        secondaryAccent={swapP < 0.5 ? activeTheme.secondaryAccent : "#6E8BFF"}
      />

      {/* Part A: Live 6-Theme Morph + Real 10-settings-themes.png */}
      {swapP < 0.98 ? (
        <FitBox box={L.stage} designWidth={880} designHeight={860}>
          <div
            style={{
              position: "relative",
              width: "100%",
              height: "100%",
              opacity: 1 - swapP,
              transform: `translateX(${-swapP * 110}px)`,
              fontFamily: IOS18_FONT,
            }}
          >
            {/* Real Settings Themes Phone */}
            <div
              style={{
                position: "absolute",
                left: 12,
                top: 34 + floatY,
                transform: "rotate(-2deg)",
              }}
            >
              <FramedPhone
                image="iOS/1.8/10-settings-themes.png"
                width={384}
                finish="black"
                glowColor={`${activeTheme.accent}55`}
              />
            </div>

            {/* Live Theme-Morphing Mini Chat Preview */}
            <div
              style={{
                position: "absolute",
                right: 10,
                top: 66,
                width: 454,
                display: "flex",
                flexDirection: "column",
                gap: 18,
              }}
            >
              <div
                style={{
                  borderRadius: 34,
                  padding: 26,
                  background: `linear-gradient(160deg, ${activeTheme.gradientStart} 0%, ${activeTheme.bg} 62%, ${activeTheme.gradientEnd} 100%)`,
                  border: `2px solid ${activeTheme.border}`,
                  boxShadow: `0 28px 70px rgba(0,0,0,0.58), 0 0 44px ${activeTheme.accent}33`,
                  display: "flex",
                  flexDirection: "column",
                  gap: 16,
                }}
              >
                <div
                  style={{
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "space-between",
                  }}
                >
                  <span
                    style={{
                      fontSize: 22,
                      fontWeight: 800,
                      color: activeTheme.ink,
                    }}
                  >
                    {activeTheme.title}
                  </span>
                  <span
                    style={{
                      padding: "5px 12px",
                      borderRadius: 999,
                      background: `${activeTheme.accent}24`,
                      border: `1px solid ${activeTheme.accent}77`,
                      color: activeTheme.accent,
                      fontFamily: IOS18_MONO,
                      fontSize: 12,
                      fontWeight: 800,
                      textTransform: "uppercase",
                    }}
                  >
                    {activeTheme.isDark ? "Dark" : "Light"}
                  </span>
                </div>

                <div
                  style={{
                    alignSelf: "flex-end",
                    padding: "13px 18px",
                    borderRadius: 20,
                    background: activeTheme.elevated,
                    border: `1px solid ${activeTheme.border}`,
                    color: activeTheme.ink,
                    fontSize: 16,
                    fontWeight: 600,
                  }}
                >
                  Summarize Q4 architecture notes
                </div>

                <div
                  style={{
                    padding: "15px 18px",
                    borderRadius: 20,
                    background: activeTheme.surface,
                    border: `1px solid ${activeTheme.border}`,
                    color: activeTheme.ink,
                    fontSize: 16,
                    lineHeight: 1.45,
                  }}
                >
                  <div
                    style={{
                      fontFamily: IOS18_MONO,
                      fontSize: 12,
                      fontWeight: 700,
                      color: activeTheme.accent,
                      marginBottom: 6,
                    }}
                  >
                    ✦ CLAUDE SONNET 5.5
                  </div>
                  Native rendering, local storage, and live theme switching built for iOS 26.
                </div>

                <div
                  style={{
                    padding: "11px 16px",
                    borderRadius: 999,
                    background: activeTheme.elevated,
                    border: `1px solid ${activeTheme.border}`,
                    display: "flex",
                    justifyContent: "space-between",
                    alignItems: "center",
                    fontSize: 15,
                    color: activeTheme.sub,
                  }}
                >
                  <span>Message...</span>
                  <span
                    style={{
                      width: 28,
                      height: 28,
                      borderRadius: 999,
                      background: activeTheme.accent,
                      color: activeTheme.isDark ? "#111827" : "#FFFFFF",
                      display: "inline-flex",
                      alignItems: "center",
                      justifyContent: "center",
                      fontWeight: 900,
                      fontSize: 14,
                    }}
                  >
                    ↑
                  </span>
                </div>
              </div>

              {/* 6 Theme Swatch Pills */}
              <div
                style={{
                  display: "grid",
                  gridTemplateColumns: "1fr 1fr 1fr",
                  gap: 10,
                }}
              >
                {MORPH_THEMES.map((t, idx) => {
                  const selected = idx === themeIdx;
                  return (
                    <div
                      key={t.id}
                      style={{
                        padding: "11px 12px",
                        borderRadius: 16,
                        background: selected
                          ? "rgba(255,255,255,0.14)"
                          : "rgba(46,36,56,0.72)",
                        border: `1.5px solid ${selected ? t.accent : AUBERGINE.border}`,
                        display: "flex",
                        alignItems: "center",
                        gap: 9,
                      }}
                    >
                      <span
                        style={{
                          width: 15,
                          height: 15,
                          borderRadius: 999,
                          background: t.accent,
                          boxShadow: selected ? `0 0 12px ${t.accent}` : undefined,
                          flexShrink: 0,
                        }}
                      />
                      <span
                        style={{
                          fontSize: 14,
                          fontWeight: 700,
                          color: AUBERGINE.ink,
                        }}
                      >
                        {t.title}
                      </span>
                    </div>
                  );
                })}
              </div>
            </div>
          </div>
        </FitBox>
      ) : null}

      {/* Part B: Apple Keychain Direct-Request Privacy Architecture */}
      {swapP > 0.02 ? (
        <FitBox box={L.stage} designWidth={740} designHeight={740}>
          <div
            style={{
              width: "100%",
              height: "100%",
              borderRadius: 42,
              background: `linear-gradient(160deg, #1E1728 0%, #14101D 60%, #0D1524 100%)`,
              border: "2px solid rgba(52, 211, 153, 0.36)",
              boxShadow:
                "0 36px 96px rgba(0,0,0,0.66), 0 0 60px rgba(52,211,153,0.14)",
              padding: 40,
              boxSizing: "border-box",
              display: "flex",
              flexDirection: "column",
              justifyContent: "space-between",
              opacity: swapP,
              transform: `scale(${0.92 + 0.08 * vaultSpring})`,
              fontFamily: IOS18_FONT,
            }}
          >
            {/* Direct Encrypted Request Diagram */}
            <div
              style={{
                display: "flex",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 18,
                padding: "30px 26px",
                borderRadius: 28,
                background: "rgba(255,255,255,0.04)",
                border: "1px solid rgba(255,255,255,0.12)",
              }}
            >
              <div style={{ textAlign: "center", width: 170 }}>
                <div
                  style={{
                    width: 80,
                    height: 80,
                    margin: "0 auto 12px",
                    borderRadius: 24,
                    background: "rgba(183,131,242,0.22)",
                    border: "1.5px solid rgba(183,131,242,0.55)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    fontSize: 34,
                    color: "#EAD8FF",
                    fontWeight: 800,
                  }}
                >
                  ⌘
                </div>
                <div style={{ fontSize: 19, fontWeight: 800, color: AUBERGINE.ink }}>
                  Your iPhone
                </div>
                <div style={{ fontSize: 13, color: AUBERGINE.sub, marginTop: 3 }}>
                  Apple Keychain
                </div>
              </div>

              {/* Animated Direct Beam */}
              <div style={{ flex: 1, position: "relative", textAlign: "center" }}>
                <div
                  style={{
                    fontFamily: IOS18_MONO,
                    fontSize: 12,
                    fontWeight: 800,
                    letterSpacing: 1.4,
                    color: "#34D399",
                    marginBottom: 12,
                  }}
                >
                  DIRECT TLS · ZERO PROXY
                </div>
                <div
                  style={{
                    height: 4,
                    borderRadius: 999,
                    background: "rgba(52,211,153,0.24)",
                    position: "relative",
                    overflow: "hidden",
                  }}
                >
                  <div
                    style={{
                      position: "absolute",
                      top: 0,
                      bottom: 0,
                      left: `${beamP * 75}%`,
                      width: "28%",
                      borderRadius: 999,
                      background: "linear-gradient(90deg, transparent, #34D399, #6E8BFF)",
                    }}
                  />
                </div>
                <div
                  style={{
                    marginTop: 10,
                    fontSize: 13,
                    color: AUBERGINE.sub,
                  }}
                >
                  No BYOK account required
                </div>
              </div>

              <div style={{ textAlign: "center", width: 170 }}>
                <div
                  style={{
                    width: 80,
                    height: 80,
                    margin: "0 auto 12px",
                    borderRadius: 24,
                    background: "rgba(52,211,153,0.18)",
                    border: "1.5px solid rgba(52,211,153,0.55)",
                    display: "flex",
                    alignItems: "center",
                    justifyContent: "center",
                    fontSize: 32,
                    color: "#6EE7B7",
                    fontWeight: 800,
                  }}
                >
                  ✦
                </div>
                <div style={{ fontSize: 19, fontWeight: 800, color: AUBERGINE.ink }}>
                  Your Provider
                </div>
                <div style={{ fontSize: 13, color: AUBERGINE.sub, marginTop: 3 }}>
                  Cloud or Local AI
                </div>
              </div>
            </div>

            {/* 3 Privacy Pillars */}
            <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
              {[
                {
                  title: "API Keys in Apple Keychain",
                  desc: "Encrypted on-device — never stored on our servers.",
                  badge: "KEYCHAIN",
                },
                {
                  title: "History & Analytics Stay Local",
                  desc: "Chats, projects, files, and usage live strictly on your iPhone.",
                  badge: "ON-DEVICE",
                },
                {
                  title: "Full .byokchat Backup & Restore",
                  desc: "Export or restore your entire workspace whenever you choose.",
                  badge: "PORTABLE",
                },
              ].map((row, idx) => {
                const rp = spring({
                  frame: frame - (144 + idx * 10),
                  fps,
                  config: { damping: 15, stiffness: 175, mass: 0.75 },
                });
                return (
                  <div
                    key={row.title}
                    style={{
                      padding: "18px 22px",
                      borderRadius: 22,
                      background: "rgba(46, 36, 56, 0.72)",
                      border: `1.5px solid ${AUBERGINE.border}`,
                      display: "flex",
                      alignItems: "center",
                      justifyContent: "space-between",
                      gap: 16,
                      opacity: interpolate(rp, [0, 0.5], [0, 1], clamp),
                      transform: `translateY(${(1 - rp) * 24}px)`,
                    }}
                  >
                    <div>
                      <div
                        style={{
                          fontSize: 20,
                          fontWeight: 800,
                          color: AUBERGINE.ink,
                        }}
                      >
                        {row.title}
                      </div>
                      <div style={{ fontSize: 15, color: AUBERGINE.sub, marginTop: 3 }}>
                        {row.desc}
                      </div>
                    </div>
                    <span
                      style={{
                        padding: "5px 12px",
                        borderRadius: 999,
                        background: "rgba(52,211,153,0.18)",
                        border: "1px solid rgba(52,211,153,0.48)",
                        color: "#6EE7B7",
                        fontFamily: IOS18_MONO,
                        fontSize: 12,
                        fontWeight: 800,
                        flexShrink: 0,
                      }}
                    >
                      {row.badge}
                    </span>
                  </div>
                );
              })}
            </div>
          </div>
        </FitBox>
      ) : null}
    </BeatTransition>
  );
};
