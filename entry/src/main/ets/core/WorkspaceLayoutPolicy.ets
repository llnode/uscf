export interface SplitListBounds {
  minWidth: number;
  maxWidth: number;
  defaultWidth: number;
}

export interface WorkspaceMetrics {
  splitMode: boolean;
  showSidebar: boolean;
  compactRail: boolean;
  sidebarWidth: number;
  listPaneWidth: number;
  minListWidth: number;
  maxListWidth: number;
  readerPaneWidth: number;
  showBottomDock: boolean;
}

// Qly-style responsive width bounds for the resizable list pane (Column 2) inside split workspaces.
export function computeSplitListBounds(availableWidthVp: number): SplitListBounds {
  const base = isNaN(availableWidthVp) || availableWidthVp <= 0 ? 640 : Math.max(360, Math.round(availableWidthVp));
  const minList = base >= 900 ? 280 : (base >= 680 ? 236 : (base >= 500 ? 204 : 184));
  const minReader = base >= 900 ? 360 : (base >= 680 ? 300 : (base >= 500 ? 260 : 236));
  const maxList = Math.max(minList, Math.min(520, base - minReader - 1));
  const ratio = base >= 1100 ? 0.34 : (base >= 860 ? 0.37 : (base >= 680 ? 0.39 : 0.42));
  const defaultCap = Math.min(maxList, 396);
  const defaultWidth = Math.min(defaultCap, Math.max(minList, Math.round(base * ratio)));
  return {
    minWidth: minList,
    maxWidth: maxList,
    defaultWidth: defaultWidth
  };
}

// Clamps a dragged or persisted list-pane width safely within Qly's responsive min/max bounds.
export function clampSplitListWidth(desiredWidthVp: number, availableWidthVp: number): number {
  const bounds = computeSplitListBounds(availableWidthVp);
  if (isNaN(desiredWidthVp) || desiredWidthVp <= 0) {
    return bounds.defaultWidth;
  }
  return Math.round(Math.max(bounds.minWidth, Math.min(bounds.maxWidth, desiredWidthVp)));
}

// Qly-inspired adaptive 1 / 3-column layout metrics with draggable Column 2 width:
// - Phone (< 600vp): single column + floating Liquid Glass bottom dock.
// - Foldable / Tablet portrait (600..959vp, HarmonyOS MD breakpoint): compact icon rail + resizable list + right reader.
// - Tablet landscape / PC (>= 960vp): 176vp full sidebar + resizable list + right reader.
export function computeWorkspaceMetrics(windowWidth: number, preferredListWidth: number = 0): WorkspaceMetrics {
  const safeWidth = isNaN(windowWidth) || windowWidth <= 0 ? 400 : windowWidth;
  const splitMode = safeWidth >= 600;
  if (!splitMode) {
    return {
      splitMode: false,
      showSidebar: false,
      compactRail: false,
      sidebarWidth: 0,
      listPaneWidth: safeWidth,
      minListWidth: safeWidth,
      maxListWidth: safeWidth,
      readerPaneWidth: 0,
      showBottomDock: true
    };
  }

  const compactRail = safeWidth < 960;
  const sidebarWidth = compactRail ? (safeWidth < 680 ? 62 : 68) : 176;
  const remaining = Math.max(360, safeWidth - sidebarWidth);
  const bounds = computeSplitListBounds(remaining);
  const listPaneWidth = clampSplitListWidth(preferredListWidth, remaining);
  const readerPaneWidth = Math.max(236, remaining - listPaneWidth);

  return {
    splitMode: true,
    showSidebar: true,
    compactRail: compactRail,
    sidebarWidth: sidebarWidth,
    listPaneWidth: listPaneWidth,
    minListWidth: bounds.minWidth,
    maxListWidth: bounds.maxWidth,
    readerPaneWidth: readerPaneWidth,
    showBottomDock: false
  };
}
