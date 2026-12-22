import { computeSortBarLayout, FeedSortChipSpec, SortBarLayoutResult } from '../core/FeedSortPolicy';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  STORAGE_ACCENT_COLOR,
  STORAGE_ACCENT_FG,
  STORAGE_GLASS_STYLE
} from '../service/AppPreferences';
import { createMenuGlassMaterial, headerGlassModifier, isSystemGlassSupported } from './UscfGlassKit';

// Tiktoq-style adaptive Liquid Glass segmented button group (hosted inside Navigation().title).
// Automatically shows all buttons when space permits, and smoothly folds overflow choices behind
// a trailing `更多▾` / `[当前]▾` trigger whose tap reveals ALL choices in a Liquid Glass popup.
@Component
export struct TiktoqSortPill {
  @Prop specs: FeedSortChipSpec[] = [];
  @Prop activeId: string = '';
  @Prop availableWidthVp: number = 240;
  @Prop primaryVisibleCap: number = 4;
  @Prop pillHeight: number = 38;
  onSelect: (id: string) => void = () => {};

  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;

  @State private popupOpen: boolean = false;

  private layout(): SortBarLayoutResult {
    return computeSortBarLayout(this.availableWidthVp, this.specs, this.activeId, this.primaryVisibleCap);
  }

  @Builder
  private buildAllChoicesPopup() {
    Column({ space: 2 }) {
      Text('选择展示方式')
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_tertiary'))
        .padding({ left: 12, right: 12, top: 6, bottom: 4 })
        .width('100%')

      ForEach(this.specs, (item: FeedSortChipSpec) => {
        Row({ space: 8 }) {
          Text(item.label)
            .fontSize(14)
            .fontWeight(this.activeId === item.id ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.activeId === item.id ? this.accentColor : $r('app.color.glass_ink'))
            .layoutWeight(1)
          if (this.activeId === item.id) {
            SymbolGlyph($r('sys.symbol.checkmark'))
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor([this.accentColor])
          }
        }
        .width('100%')
        .height(38)
        .padding({ left: 12, right: 12 })
        .borderRadius(12)
        .backgroundColor(this.activeId === item.id ? $r('app.color.surface_tint') : Color.Transparent)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.popupOpen = false;
          this.onSelect(item.id);
        })
      }, (item: FeedSortChipSpec) => `tq_pop_${item.id}_${this.activeId === item.id}`)
    }
    .width(156)
    .padding(6)
  }

  build() {
    Row({ space: 2 }) {
      ForEach(this.layout().inlineChips, (item: FeedSortChipSpec) => {
        Text(item.label)
          .fontSize(12.5)
          .fontWeight(this.activeId === item.id ? FontWeight.Bold : FontWeight.Medium)
          .fontColor(this.activeId === item.id ? this.accentFg : $r('app.color.glass_ink'))
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius((this.pillHeight - 6) / 2)
          .backgroundColor(this.activeId === item.id ? this.accentColor : Color.Transparent)
          .onClick(() => {
            this.popupOpen = false;
            this.onSelect(item.id);
          })
      }, (item: FeedSortChipSpec) => `tq_in_${item.id}_${this.activeId === item.id}_${this.availableWidthVp}`)

      if (this.layout().collapsed) {
        Row({ space: 3 }) {
          Text(this.layout().dropdownLabel)
            .fontSize(12.5)
            .fontWeight(this.layout().dropdownActive ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.layout().dropdownActive ? this.accentFg : $r('app.color.glass_ink'))
            .maxLines(1)
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(11)
            .fontColor([this.layout().dropdownActive ? this.accentFg : $r('app.color.glass_ink')])
        }
        .height(this.pillHeight - 6)
        .padding({ left: 10, right: 8 })
        .borderRadius((this.pillHeight - 6) / 2)
        .backgroundColor(this.layout().dropdownActive ? this.accentColor : Color.Transparent)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.popupOpen = !this.popupOpen;
        })
        .bindPopup(this.popupOpen, {
          builder: this.buildAllChoicesPopup,
          placement: Placement.BottomRight,
          enableArrow: false,
          radius: 18,
          systemMaterial: isSystemGlassSupported() ? createMenuGlassMaterial() : undefined,
          onStateChange: (ev) => {
            if (!ev.isVisible) {
              this.popupOpen = false;
            }
          }
        })
      }
    }
    .height(this.pillHeight)
    .padding({ left: 3, right: 3 })
    .borderRadius(this.pillHeight / 2)
    .backgroundColor(Color.Transparent)
    .attributeModifier(headerGlassModifier(this.glassStyleIndex))
    .alignItems(VerticalAlign.Center)
  }
}
