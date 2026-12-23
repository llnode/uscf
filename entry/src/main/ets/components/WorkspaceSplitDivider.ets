import { clampSplitListWidth } from '../core/WorkspaceLayoutPolicy';
import { DEFAULT_ACCENT_HEX, STORAGE_ACCENT_COLOR } from '../service/AppPreferences';

// Qly-style draggable vertical split divider:
// The 1vp divider line and 12x44vp rounded capsule grip share one 28vp transparent gesture node
// so dragging tracks the pointer at 60fps with zero visual lag.
// Double-tapping the grip handle resets back to the default proportional column width.
@Component
export struct WorkspaceSplitDivider {
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @State private dragging: boolean = false;

  onResizeStart: () => void = () => {};
  onResize: (offsetX: number) => void = () => {};
  onResizeEnd: () => void = () => {};
  onDoubleTapReset: () => void = () => {};

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column() {}
        .id('uscf-split-divider-line')
        .width(this.dragging ? 2 : 1)
        .height('100%')
        .backgroundColor(this.dragging ? this.accentColor : $r('app.color.border_subtle'))

      Stack({ alignContent: Alignment.Center }) {
        Column() {}
          .width(2.5)
          .height(22)
          .borderRadius(1.25)
          .backgroundColor(this.dragging ? '#FFFFFF' : $r('app.color.text_tertiary'))
      }
      .id('uscf-split-divider-handle')
      .width(12)
      .height(44)
      .borderRadius(6)
      .backgroundColor(this.dragging ? this.accentColor : $r('app.color.elevated_bg'))
      .border({ width: 0.5, color: this.dragging ? this.accentColor : $r('app.color.border_subtle') })
    }
    .id('uscf-split-divider')
    .width(28)
    .height('100%')
    .backgroundColor(Color.Transparent)
    .accessibilityText('拖动调整列表栏宽度，双击恢复默认宽度')
    .gesture(
      GestureGroup(GestureMode.Exclusive,
        PanGesture({ direction: PanDirection.Horizontal, distance: 1 })
          .onActionStart(() => {
            this.dragging = true;
            this.onResizeStart();
          })
          .onActionUpdate((event: GestureEvent) => {
            this.onResize(event.offsetX);
          })
          .onActionEnd(() => {
            this.dragging = false;
            this.onResizeEnd();
          })
          .onActionCancel(() => {
            this.dragging = false;
            this.onResizeEnd();
          }),
        TapGesture({ count: 2 })
          .onAction(() => {
            this.dragging = false;
            this.onDoubleTapReset();
          })
      )
    )
  }
}

// Qly-style per-frame resizable 2-column split container (Middle List Pane + Right Reader/Settings Pane).
// Keeps per-frame drag width local so the root Index page only updates & persists when dragging settles.
@Component
export struct ResizableWorkspaceSplit {
  @Prop @Watch('syncInitialWidth') preferredListWidth: number = 0;
  @Prop fallbackAvailableWidth: number = 640;
  @BuilderParam listContent: () => void;
  @BuilderParam readerContent: () => void;
  onWidthSettled: (width: number) => void = () => {};
  onResetWidth: () => void = () => {};

  @State private liveListWidth: number = 0;
  @State private availableWidth: number = 0;
  private dragStartWidth: number = 0;
  private dragging: boolean = false;

  aboutToAppear(): void {
    this.syncInitialWidth();
  }

  private resolvedAvailableWidth(): number {
    if (this.availableWidth > 0) {
      return this.availableWidth;
    }
    return this.fallbackAvailableWidth > 0 ? this.fallbackAvailableWidth : 640;
  }

  private syncInitialWidth(): void {
    if (this.dragging) {
      return;
    }
    const target = clampSplitListWidth(this.preferredListWidth, this.resolvedAvailableWidth());
    if (Math.abs(target - this.liveListWidth) > 0.5) {
      this.liveListWidth = target;
    }
  }

  private effectiveListWidth(): number {
    const avail = this.resolvedAvailableWidth();
    const desired = this.liveListWidth > 0 ? this.liveListWidth : this.preferredListWidth;
    return clampSplitListWidth(desired, avail);
  }

  private handleResizeStart(): void {
    this.dragging = true;
    this.dragStartWidth = this.effectiveListWidth();
  }

  private handleResize(offsetX: number): void {
    const avail = this.resolvedAvailableWidth();
    this.liveListWidth = clampSplitListWidth(this.dragStartWidth + offsetX, avail);
  }

  private handleResizeEnd(): void {
    this.dragging = false;
    const settled = this.effectiveListWidth();
    this.liveListWidth = settled;
    this.onWidthSettled(settled);
  }

  private handleDoubleTapReset(): void {
    this.dragging = false;
    this.liveListWidth = clampSplitListWidth(0, this.resolvedAvailableWidth());
    this.onResetWidth();
  }

  build() {
    Stack() {
      Row() {
        Column() {
          this.listContent()
        }
        .width(this.effectiveListWidth())
        .height('100%')
        .clip(true)

        Column() {
          this.readerContent()
        }
        .layoutWeight(1)
        .height('100%')
        .clip(true)
      }
      .width('100%')
      .height('100%')

      WorkspaceSplitDivider({
        onResizeStart: () => {
          this.handleResizeStart();
        },
        onResize: (offsetX: number) => {
          this.handleResize(offsetX);
        },
        onResizeEnd: () => {
          this.handleResizeEnd();
        },
        onDoubleTapReset: () => {
          this.handleDoubleTapReset();
        }
      })
        .position({
          x: Math.max(0, this.effectiveListWidth() - 14),
          y: 0
        })
        .zIndex(20)
    }
    .width('100%')
    .height('100%')
    .direction(Direction.Ltr)
    .onAreaChange((_old: Area, area: Area) => {
      const w = Math.round(Number(area.width) || 0);
      if (w > 100 && Math.abs(w - this.availableWidth) > 0.5) {
        this.availableWidth = w;
        if (!this.dragging) {
          this.liveListWidth = clampSplitListWidth(this.preferredListWidth, w);
        }
      }
    })
  }
}
