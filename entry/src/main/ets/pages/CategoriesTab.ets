import { EmptyStateView } from '../components/CommonWidgets';
import { headerGlassModifier } from '../components/UscfGlassKit';
import { formatCompactCount } from '../core/DiscourseParsers';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { BridgeState, CategoryRouteParam, DiscourseCategory } from '../model/DiscourseModels';
import {
  DEFAULT_ACCENT_HEX,
  DEFAULT_GLASS_STYLE_INDEX,
  DEFAULT_TAB_BAR_HEIGHT,
  STORAGE_ACCENT_COLOR,
  STORAGE_GLASS_STYLE,
  STORAGE_TAB_HEIGHT
} from '../service/AppPreferences';

@Component
export struct CategoriesTab {
  @Prop bridgeState: BridgeState = BridgeState.IDLE;
  @Prop categories: DiscourseCategory[] = [];
  @Prop isLoading: boolean = false;
  @Prop showExpandSidebar: boolean = false;
  @Prop hasBottomDock: boolean = true;

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_GLASS_STYLE) glassStyleIndex: number = DEFAULT_GLASS_STYLE_INDEX;
  @StorageProp(STORAGE_TAB_HEIGHT) tabHeight: number = DEFAULT_TAB_BAR_HEIGHT;

  onExpandSidebar: () => void = () => {};
  onRefresh: () => void = () => {};
  onVerifyTap: () => void = () => {};
  onOpenCategory: (param: CategoryRouteParam) => void = () => {};

  @Builder
  private buildFloatingHeader() {
    Row({ space: 8 }) {
      if (this.showExpandSidebar) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.line_3_horizontal'))
            .fontSize(18)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onExpandSidebar();
        })
      }

      Row({ space: 6 }) {
        SymbolGlyph($r('sys.symbol.square_grid_2x2'))
          .fontSize(15)
          .fontColor([this.accentColor])
        Text('全部板块')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.glass_ink'))
      }
      .height(40)
      .padding({ left: 14, right: 16 })
      .borderRadius(20)
      .backgroundColor(Color.Transparent)
      .attributeModifier(headerGlassModifier(this.glassStyleIndex))

      Blank()

      if (this.bridgeState === BridgeState.READY) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.arrow_clockwise'))
            .fontSize(17)
            .fontColor([$r('app.color.glass_ink')])
        }
        .width(40)
        .height(40)
        .borderRadius(20)
        .backgroundColor(Color.Transparent)
        .attributeModifier(headerGlassModifier(this.glassStyleIndex))
        .onClick(() => {
          this.onRefresh();
        })
      }
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      if (this.isLoading && this.categories.length === 0) {
        Column({ space: 12 }) {
          LoadingProgress()
            .width(34)
            .height(34)
            .color(this.accentColor)
          Text('正在加载板块列表...')
            .fontSize(13)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else if (this.categories.length === 0) {
        Column() {
          Column().height(this.topInset + 56)
          EmptyStateView({
            title: this.bridgeState === BridgeState.CHALLENGE_REQUIRED ? '等待安全验证' : '暂无板块数据',
            subtitle: this.bridgeState === BridgeState.CHALLENGE_REQUIRED
              ? '请先完成 Cloudflare 验证后加载论坛板块'
              : '点击下方按钮重新加载',
            actionLabel: this.bridgeState === BridgeState.CHALLENGE_REQUIRED ? '去验证' : '重新加载',
            onAction: () => {
              if (this.bridgeState === BridgeState.CHALLENGE_REQUIRED) {
                this.onVerifyTap();
              } else {
                this.onRefresh();
              }
            }
          })
        }
        .width('100%')
        .height('100%')
      } else {
        List({ space: 10 }) {
          ListItem() {
            Column().height(this.topInset + 52)
          }

          ForEach(this.categories, (cat: DiscourseCategory) => {
            ListItem() {
              Column({ space: 8 }) {
                Row({ space: 10 }) {
                  Column()
                    .width(5)
                    .height(36)
                    .borderRadius(3)
                    .backgroundColor(cat.color)

                  Column({ space: 3 }) {
                    Row({ space: 8 }) {
                      Text(cat.name)
                        .fontSize(16)
                        .fontWeight(FontWeight.Bold)
                        .fontColor($r('app.color.text_primary'))
                        .layoutWeight(1)
                      Text(`${formatCompactCount(cat.topicCount)} 主题`)
                        .fontSize(12)
                        .fontColor($r('app.color.text_tertiary'))
                    }
                    .width('100%')

                    if (cat.description.length > 0) {
                      Text(cat.description)
                        .fontSize(12.5)
                        .fontColor($r('app.color.text_secondary'))
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .width('100%')
                    }
                  }
                  .layoutWeight(1)
                  .alignItems(HorizontalAlign.Start)
                }
                .width('100%')

                if (cat.subcategories.length > 0) {
                  Flex({ wrap: FlexWrap.Wrap }) {
                    ForEach(cat.subcategories, (sub: DiscourseCategory) => {
                      Row({ space: 5 }) {
                        Circle()
                          .width(6)
                          .height(6)
                          .fill(sub.color)
                        Text(sub.name)
                          .fontSize(12)
                          .fontColor($r('app.color.text_secondary'))
                      }
                      .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                      .margin({ right: 6, top: 4 })
                      .borderRadius(10)
                      .backgroundColor($r('app.color.elevated_bg'))
                      .onClick(() => {
                        this.onOpenCategory({
                          categoryId: sub.id,
                          name: sub.name,
                          slug: sub.slug,
                          color: sub.color
                        });
                      })
                    }, (sub: DiscourseCategory) => `subcat_${sub.id}`)
                  }
                  .width('100%')
                  .padding({ left: 15 })
                }
              }
              .width('100%')
              .padding({ left: 14, right: 16, top: 14, bottom: 14 })
              .borderRadius(16)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
              .onClick(() => {
                this.onOpenCategory({
                  categoryId: cat.id,
                  name: cat.name,
                  slug: cat.slug,
                  color: cat.color
                });
              })
            }
          }, (cat: DiscourseCategory) => `cat_dir_${cat.id}`)

          ListItem() {
            Column().height(this.bottomInset + (this.hasBottomDock ? this.tabHeight + 30 : 20))
          }
        }
        .width('100%')
        .height('100%')
        .padding({ left: 12, right: 12 })
      }

      // Soft top status-bar gradient mask
      Column()
        .width('100%')
        .height(this.topInset + 14)
        .linearGradient({
          angle: 180,
          colors: [[$r('app.color.page_bg'), 0.0], [$r('app.color.page_bg'), 0.58], [$r('app.color.page_bg_fade'), 1.0]]
        })
        .hitTestBehavior(HitTestMode.None)

      // Floating Liquid Glass Header
      Navigation()
        .mode(NavigationMode.Stack)
        .titleMode(NavigationTitleMode.Mini)
        .hideBackButton(true)
        .hideToolBar(true)
        .title({ builder: this.buildFloatingHeader, height: 48 }, { backgroundColor: Color.Transparent })
        .width('100%')
        .height(48)
        .margin({ top: this.topInset + 4 })
        .backgroundColor(Color.Transparent)
        .clip(false)
        .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
  }
}
