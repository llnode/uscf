export interface WorkspaceMetrics {
  splitMode: boolean;
  showSidebar: boolean;
  compactRail: boolean;
  sidebarWidth: number;
  listPaneWidth: number;
  readerPaneWidth: number;
  showBottomDock: boolean;
}

// Qly-inspired adaptive 1 / 2 / 3-column layout metrics:
// - Phone (< 600vp): single column + floating Liquid Glass bottom dock.
// - Foldable / Tablet portrait (600..959vp, HarmonyOS MD breakpoint): compact frosted rail + compact topic list + right topic reader.
// - Tablet landscape / PC (>= 960vp): 176vp full frosted sidebar + compact topic list + right topic reader.
// - Collapsing the sidebar on wide screens gives 2 full columns (middle list + right reader) + compact dock in middle pane.
export function computeWorkspaceMetrics(windowWidth: number, sidebarCollapsed: boolean): WorkspaceMetrics {
  const safeWidth = isNaN(windowWidth) || windowWidth <= 0 ? 400 : windowWidth;
  const splitMode = safeWidth >= 600;
  if (!splitMode) {
    return {
      splitMode: false,
      showSidebar: false,
      compactRail: false,
      sidebarWidth: 0,
      listPaneWidth: safeWidth,
      readerPaneWidth: 0,
      showBottomDock: true
    };
  }

  const showSidebar = !sidebarCollapsed;
  const compactRail = safeWidth < 960;
  const sidebarWidth = showSidebar ? (compactRail ? (safeWidth < 680 ? 62 : 68) : 176) : 0;
  const remaining = Math.max(360, safeWidth - sidebarWidth);

  const minList = remaining >= 900 ? 310 : (remaining >= 680 ? 272 : (remaining >= 560 ? 236 : 216));
  const minReader = remaining >= 900 ? 420 : (remaining >= 680 ? 360 : (remaining >= 560 ? 320 : 296));
  const maxList = Math.max(minList, Math.min(430, remaining - minReader));
  const ratio = remaining >= 1050 ? 0.35 : (remaining >= 820 ? 0.38 : 0.40);
  const listPaneWidth = Math.min(maxList, Math.max(minList, Math.round(remaining * ratio)));
  const readerPaneWidth = Math.max(minReader, remaining - listPaneWidth);

  return {
    splitMode: true,
    showSidebar: showSidebar,
    compactRail: compactRail,
    sidebarWidth: sidebarWidth,
    listPaneWidth: listPaneWidth,
    readerPaneWidth: readerPaneWidth,
    showBottomDock: !showSidebar
  };
}
