/**
 * [INPUT]: depends on platform from "os", safeArea and windowSize from "nsh"
 * [OUTPUT]: exports IS_MOBILE_OS, SINGLE_PANE_MAX_WIDTH, viewportWidth, viewportHeight, isSinglePane, safeEdges, mobileDrawerWidth
 * [POS]: Responsive layout policy shared by the shell and header components. Desktops keep the original 3-pane workspace untouched; Android/iOS turn the sidebar into an overlay drawer, show list + reader side by side on wide tablets, and collapse to a single pane with back navigation on phones/small tablets.
 * [PROTOCOL]: Update this header on change, then check AGENTS.md
 */
import { safeArea, windowSize } from "nsh";
import { platform } from "os";

const os = platform();

/** Android / iOS: NSH mobile surfaces where the desktop window chrome does not exist. */
export const IS_MOBILE_OS = os === "android" || os === "ios";

/** Below this window width (points) mobile shows one pane at a time (stream list OR reader). */
export const SINGLE_PANE_MAX_WIDTH = 820;

function positive(n: number | undefined | null): number {
  return typeof n === "number" && Number.isFinite(n) && n > 0 ? n : 0;
}

/** Reactive surface width in points; falls back to the desktop reference width when unavailable. */
export function viewportWidth(): number {
  try {
    const w = positive(windowSize()?.width);
    return w > 0 ? w : 1280;
  } catch {
    return 1280;
  }
}

/** Reactive surface height in points; falls back to the desktop reference height when unavailable. */
export function viewportHeight(): number {
  try {
    const h = positive(windowSize()?.height);
    return h > 0 ? h : 820;
  } catch {
    return 820;
  }
}

/** True on phones and narrow tablets: only one of stream list / reader / media workspace is visible. */
export function isSinglePane(): boolean {
  return IS_MOBILE_OS && viewportWidth() < SINGLE_PANE_MAX_WIDTH;
}

export interface SafeEdges {
  top: number;
  right: number;
  bottom: number;
  left: number;
}

/** System UI insets (status bar, cutout, gesture bar) in points; zero on desktop. */
export function safeEdges(): SafeEdges {
  if (!IS_MOBILE_OS) return { top: 0, right: 0, bottom: 0, left: 0 };
  try {
    const e = safeArea();
    return {
      top: positive(e?.top),
      right: positive(e?.right),
      bottom: positive(e?.bottom),
      left: positive(e?.left),
    };
  } catch {
    return { top: 0, right: 0, bottom: 0, left: 0 };
  }
}

/** Width of the overlay navigation drawer on mobile: at least 280pt, never covering the whole screen. */
export function mobileDrawerWidth(configured: number): number {
  const max = Math.max(240, viewportWidth() - 56);
  return Math.min(Math.max(configured || 226, 280), max);
}
