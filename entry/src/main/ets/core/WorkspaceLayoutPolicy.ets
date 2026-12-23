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

// Qly/Qnews-style responsive width bounds for the resizable list pane (Column 2) inside split workspaces.
export function computeSplitListBounds(availableWidthVp: number): SplitListBounds {
  const base = isNaN(availableWidthVp) || availableWidthVp <= 0 ? 640 : Math.max(360, Math.round(availableWidthVp));
  const minList = base >= 900 ? 280 : (base >= 680 ? 236 : (base >= 500 ? 204 : 184));
  const minReader = base >= 900 ? 360 : (base >= 680 ? 300 : (base >= 500 ? 260 : 236));
  const maxList = Math.max(minList, Math.min(540, base - minReader - 1));
  const ratio = base >= 1100 ? 0.35 : (base >= 860 ? 0.38 : (base >= 680 ? 0.40 : 0.42));
  const defaultCap = Math.min(maxList, 420);
  const defaultWidth = Math.min(defaultCap, Math.max(minList, Math.round(base * ratio)));
  return {
    minWidth: minList,
    maxWidth: maxList,
    defaultWidth: defaultWidth
  };
}

// Clamps a dragged or persisted list-pane width safely within responsive min/max bounds.
export function clampSplitListWidth(desiredWidthVp: number, availableWidthVp: number): number {
  const bounds = computeSplitListBounds(availableWidthVp);
  if (isNaN(desiredWidthVp) || desiredWidthVp <= 0) {
    return bounds.defaultWidth;
  }
  return Math.round(Math.max(bounds.minWidth, Math.min(bounds.maxWidth, desiredWidthVp)));
}

// Qnews-aligned adaptive 1 / 3-column layout metrics:
// - Phone (< 600vp): single column + floating Liquid Glass bottom dock.
// - Foldable / Tablet / 2-in-1 PC (>= 600vp): Qnews/Qgram-Reels-style dual vertical
//   floating Liquid Glass button groups (Top: Logo + 首页/搜索/通知 + 发帖; Bottom: 我的/设置)
//   reserving 80vp (with labels) / 68vp (icon-only) + resizable list pane + right reader pane.
export function computeWorkspaceMetrics(
  windowWidth: number,
  preferredListWidth: number = 0,
  showTabLabels: boolean = true
): WorkspaceMetrics {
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

  // Both Tablet and PC use the Qnews floating dual Liquid Glass vertical button-group rail:
  // margin-left 10 + (pillWidth 58/46 + outer 4) + right-gap 8 = 80vp (with labels) / 68vp (icon-only).
  const compactRail = true;
  const sidebarWidth = showTabLabels ? 80 : 68;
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
