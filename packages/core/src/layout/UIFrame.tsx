import React, { useLayoutEffect, useRef, useState } from "react";
import { useResponsiveLayout } from "./responsive";

/**
 * Places app-space UI (pt units) inside the responsive layout's UI box and scales it
 * to fit both width and height (measured from its own rendered content).
 */
export const UIFrame: React.FC<{
  width: number;
  maxScale?: number;
  fontFamily?: string;
  color?: string;
  children?: React.ReactNode;
  style?: React.CSSProperties;
}> = ({ width, maxScale = 3, fontFamily, color, children, style }) => {
  const L = useResponsiveLayout();
  const ref = useRef<HTMLDivElement>(null);
  const [h, setH] = useState(0);
  useLayoutEffect(() => {
    if (ref.current && ref.current.offsetHeight !== h) {
      setH(ref.current.offsetHeight);
    }
  });
  const fitW = L.ui.w / width;
  const fitH = h > 0 ? L.ui.h / h : fitW;
  const s = Math.min(maxScale * L.k, fitW, fitH);
  const left = L.ui.x + (L.ui.w - width * s) / 2;
  const top =
    L.ui.y + (L.uiVAlign === "center" ? Math.max(0, (L.ui.h - h * s) / 2) : 0);

  return (
    <div
      ref={ref}
      style={{
        position: "absolute",
        left,
        top,
        width,
        transform: `scale(${s})`,
        transformOrigin: "top left",
        ...(fontFamily ? { fontFamily } : {}),
        ...(color ? { color } : {}),
        ...style,
      }}
    >
      {children}
    </div>
  );
};
