import { parseShortcodePreviewSegments } from '../core/DiscourseHtmlParser';
import { APP_STORAGE_BOTTOM_INSET, APP_STORAGE_TOP_INSET } from '../EntryAbility';
import { ImageGalleryItem } from '../model/ContentBlock';
import { DiscourseCategory, UploadedImageAsset } from '../model/DiscourseModels';
import { DEFAULT_ACCENT_HEX, STORAGE_ACCENT_COLOR, STORAGE_ACCENT_FG } from '../service/AppPreferences';
import { EmojiStore } from '../service/EmojiStore';
import { ImageUploadService } from '../service/ImageUploadService';
import { WebApiBridge } from '../service/WebApiBridge';
import { EmojiPickerPanel } from './EmojiPickerPanel';
import { RichEmojiText } from './PostContentRenderer';
import { LiquidGlassButton } from './UscfGlassKit';

@Component
export struct FloorJumpOverlay {
  @Prop totalFloors: number = 1;
  @Prop currentFloor: number = 1;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';
  @State private floorInput: string = '';
  onJump: (floor: number) => void = () => {};
  onDismiss: () => void = () => {};

  aboutToAppear(): void {
    this.floorInput = String(this.currentFloor);
  }

  private submitJump(target: number): void {
    const clamped = Math.max(1, Math.min(Math.max(1, this.totalFloors), target));
    this.onJump(clamped);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.onDismiss();
        })

      Column({ space: 14 }) {
        Text(`直达楼层 (共 ${this.totalFloors} 楼)`)
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .width('100%')

        TextInput({ placeholder: `输入 1 - ${this.totalFloors}`, text: this.floorInput })
          .type(InputType.Number)
          .height(42)
          .borderRadius(12)
          .backgroundColor($r('app.color.elevated_bg'))
          .fontColor($r('app.color.text_primary'))
          .onChange((val: string) => {
            this.floorInput = val;
          })

        Row({ space: 8 }) {
          Button('1 楼', { type: ButtonType.Capsule })
            .height(34)
            .fontSize(12)
            .layoutWeight(1)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.submitJump(1);
            })
          Button('50%', { type: ButtonType.Capsule })
            .height(34)
            .fontSize(12)
            .layoutWeight(1)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.submitJump(Math.max(1, Math.floor(this.totalFloors / 2)));
            })
          Button('末楼', { type: ButtonType.Capsule })
            .height(34)
            .fontSize(12)
            .layoutWeight(1)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.submitJump(this.totalFloors);
            })
        }
        .width('100%')

        Row({ space: 10 }) {
          Button('取消', { type: ButtonType.Capsule })
            .height(40)
            .layoutWeight(1)
            .backgroundColor($r('app.color.elevated_bg'))
            .fontColor($r('app.color.text_secondary'))
            .onClick(() => {
              this.onDismiss();
            })
          Button('跳转', { type: ButtonType.Capsule })
            .height(40)
            .layoutWeight(1)
            .backgroundColor(this.accentColor)
            .fontColor(this.accentFg)
            .onClick(() => {
              const parsed = Number(this.floorInput.trim());
              if (!isNaN(parsed) && parsed >= 1) {
                this.submitJump(Math.floor(parsed));
              }
            })
        }
        .width('100%')
      }
      .width('86%')
      .constraintSize({ maxWidth: 360 })
      .padding(22)
      .borderRadius(24)
      .backgroundBlurStyle(BlurStyle.COMPONENT_ULTRA_THICK)
      .border({ width: 0.75, color: $r('app.color.glass_border') })
    }
    .width('100%')
    .height('100%')
    .zIndex(90)
  }
}

@Component
struct FullscreenSlideImage {
  @Prop @Watch('onUrlChanged') imageUrl: string = '';
  onTap: () => void = () => {};

  @State private resolvedSrc: string = '';
  @State private triedBridge: boolean = false;
  @State private failed: boolean = false;

  aboutToAppear(): void {
    this.syncUrl();
  }

  onUrlChanged(): void {
    this.syncUrl();
  }

  private syncUrl(): void {
    this.resolvedSrc = this.imageUrl;
    this.triedBridge = false;
    this.failed = false;
  }

  private handleError(): void {
    if (!this.triedBridge && this.imageUrl.startsWith('https://www.uscardforum.com')) {
      this.triedBridge = true;
      WebApiBridge.getInstance().fetchSameOriginImageDataUri(this.imageUrl).then((dataUri: string) => {
        if (dataUri.startsWith('data:image/')) {
          this.resolvedSrc = dataUri;
          this.failed = false;
        } else {
          this.failed = true;
        }
      }).catch(() => {
        this.failed = true;
      });
    } else {
      this.failed = true;
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.failed) {
        Text('图片暂不可用，可点击右上角查看原图')
          .fontSize(13)
          .fontColor('#CBD5E1')
      } else {
        Image(this.resolvedSrc)
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          .onError(() => {
            this.handleError();
          })
      }
    }
    .width('100%')
    .height('100%')
    .onClick(() => {
      this.onTap();
    })
  }
}

@Component
export struct ImageViewerOverlay {
  @Prop images: ImageGalleryItem[] = [];
  @Prop initialIndex: number = 0;
  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  onDismiss: () => void = () => {};
  onOpenWeb: (url: string) => void = () => {};

  @State private currentIndex: number = 0;
  private swiperController: SwiperController = new SwiperController();

  aboutToAppear(): void {
    const maxIdx = Math.max(0, this.images.length - 1);
    this.currentIndex = Math.max(0, Math.min(maxIdx, this.initialIndex));
  }

  private activeItem(): ImageGalleryItem {
    if (this.images.length === 0) {
      return { url: '', caption: '' };
    }
    const idx = Math.max(0, Math.min(this.images.length - 1, this.currentIndex));
    return this.images[idx];
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        Swiper(this.swiperController) {
          ForEach(this.images, (item: ImageGalleryItem, idx: number) => {
            FullscreenSlideImage({
              imageUrl: item.url,
              onTap: () => {
                this.onDismiss();
              }
            })
              .padding({ left: 8, right: 8, top: this.topInset + 56, bottom: 12 })
          }, (item: ImageGalleryItem, idx: number) => `viewer_slide_${idx}_${item.url}`)
        }
        .index(this.currentIndex)
        .loop(false)
        .indicator(false)
        .duration(220)
        .onChange((idx: number) => {
          this.currentIndex = idx;
        })
        .layoutWeight(1)
        .width('100%')

        // Caption + horizontal thumbnail jump bar when there are multiple images
        Column({ space: 8 }) {
          if (this.activeItem().caption.length > 0) {
            Text(this.activeItem().caption)
              .fontSize(13)
              .fontColor('#E2E8F0')
              .textAlign(TextAlign.Center)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .padding({ left: 20, right: 20 })
              .width('100%')
          }

          if (this.images.length > 1) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.images, (thumb: ImageGalleryItem, ti: number) => {
                  Image(thumb.url)
                    .width(46)
                    .height(46)
                    .objectFit(ImageFit.Cover)
                    .borderRadius(8)
                    .opacity(ti === this.currentIndex ? 1.0 : 0.55)
                    .border(ti === this.currentIndex
                      ? { width: 2, color: '#FFFFFF' }
                      : { width: 0.5, color: '#44FFFFFF' })
                    .onClick(() => {
                      this.currentIndex = ti;
                      this.swiperController.changeIndex(ti, true);
                    })
                }, (thumb: ImageGalleryItem, ti: number) => `viewer_thumb_${ti}_${thumb.url}`)
              }
              .padding({ left: 16, right: 16 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .align(Alignment.Center)
            .width('100%')
          }
        }
        .width('100%')
        .padding({ top: 6, bottom: this.bottomInset + 14 })
      }
      .width('100%')
      .height('100%')

      // Dark-mode Liquid Glass floating top controls with 1/N slide indicator
      Row({ space: 10 }) {
        LiquidGlassButton({
          symbol: $r('sys.symbol.xmark'),
          buttonHeight: 40,
          fixedWidth: 40,
          iconSize: 16,
          darkOverlay: true,
          onTap: () => {
            this.onDismiss();
          }
        })

        Blank()

        if (this.images.length > 1) {
          Text(`${this.currentIndex + 1} / ${this.images.length}`)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .padding({ left: 12, right: 12, top: 7, bottom: 7 })
            .borderRadius(16)
            .backgroundColor('#66000000')
            .border({ width: 0.5, color: '#33FFFFFF' })
        }

        Blank()

        if (this.activeItem().url.startsWith('http')) {
          LiquidGlassButton({
            symbol: $r('sys.symbol.compass'),
            label: '原图',
            buttonHeight: 40,
            iconSize: 16,
            darkOverlay: true,
            onTap: () => {
              this.onOpenWeb(this.activeItem().url);
            }
          })
        } else {
          Row().width(40)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: 16, right: 16, top: this.topInset + 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F2000000')
    .zIndex(95)
  }
}

// Discourse Web-Parity Composer supporting both New Topic AND Rich Reply with real /uploads.json image insertion!
@Component
export struct ComposeTopicOverlay {
  @Prop categories: DiscourseCategory[] = [];
  @Prop replyMode: boolean = false;
  @Prop replyHeaderTitle: string = '';
  @Prop initialBody: string = '';

  @StorageProp(APP_STORAGE_TOP_INSET) topInset: number = 36;
  @StorageProp(APP_STORAGE_BOTTOM_INSET) bottomInset: number = 16;
  @StorageProp(STORAGE_ACCENT_COLOR) accentColor: string = DEFAULT_ACCENT_HEX;
  @StorageProp(STORAGE_ACCENT_FG) accentFg: string = '#FFFFFF';

  @State private titleText: string = '';
  @State private bodyText: string = '';
  @State private tagsText: string = '';
  @State private selectedCategoryId: number = 0;
  @State private submitting: boolean = false;
  @State private uploadingImages: boolean = false;
  @State private previewMode: boolean = false;
  @State private showEmojiPicker: boolean = false;
  @State private uploadedImages: UploadedImageAsset[] = [];
  @State private errorMsg: string = '';
  @State private statusHint: string = '';

  onDismiss: () => void = () => {};
  onSubmit: (title: string, body: string, categoryId: number, tags: string[]) => Promise<void> = async () => {};

  aboutToAppear(): void {
    if (this.initialBody.length > 0 && this.bodyText.length === 0) {
      this.bodyText = this.initialBody;
    }
    if (!this.replyMode && this.categories.length > 0 && this.selectedCategoryId === 0) {
      this.selectedCategoryId = this.categories[0].id;
    }
  }

  private appendInlineToken(token: string): void {
    if (this.bodyText.length === 0) {
      this.bodyText = `${token} `;
    } else if (this.bodyText.endsWith(' ') || this.bodyText.endsWith('\n')) {
      this.bodyText = `${this.bodyText}${token} `;
    } else {
      this.bodyText = `${this.bodyText} ${token} `;
    }
  }

  private appendSnippet(snippet: string): void {
    if (this.bodyText.length === 0) {
      this.bodyText = snippet;
    } else if (this.bodyText.endsWith('\n') || snippet.startsWith('\n')) {
      this.bodyText = `${this.bodyText}${snippet}`;
    } else {
      this.bodyText = `${this.bodyText}\n${snippet}`;
    }
  }

  private async handlePickAndUploadImages(): Promise<void> {
    if (this.uploadingImages) {
      return;
    }
    this.errorMsg = '';
    this.uploadingImages = true;
    this.statusHint = '正在上传图片至美卡论坛...';
    try {
      const assets = await ImageUploadService.pickAndUploadImages(4);
      if (assets.length > 0) {
        for (let i = 0; i < assets.length; i++) {
          this.uploadedImages = this.uploadedImages.concat([assets[i]]);
          this.appendSnippet(assets[i].markdown);
        }
        this.statusHint = `已插入 ${assets.length} 张图片`;
      } else {
        this.statusHint = '';
      }
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
      this.statusHint = '';
    } finally {
      this.uploadingImages = false;
    }
  }

  private removeUploadedImage(asset: UploadedImageAsset): void {
    const next: UploadedImageAsset[] = [];
    for (let i = 0; i < this.uploadedImages.length; i++) {
      if (this.uploadedImages[i].markdown !== asset.markdown) {
        next.push(this.uploadedImages[i]);
      }
    }
    this.uploadedImages = next;
    this.bodyText = this.bodyText.split(asset.markdown).join('').replace(/\n{3,}/g, '\n\n').trim();
  }

  private async handlePublish(): Promise<void> {
    if (this.submitting || this.uploadingImages) {
      return;
    }
    const cleanTitle = this.titleText.trim();
    const cleanBody = this.bodyText.trim();
    if (!this.replyMode && cleanTitle.length < 4) {
      this.errorMsg = '标题至少需要 4 个字符';
      return;
    }
    if (cleanBody.length < 2) {
      this.errorMsg = '请输入正文内容或插入图片后再发布';
      return;
    }
    this.errorMsg = '';
    this.submitting = true;
    const rawTags = this.tagsText.split(/[,，\s]+/);
    const tags: string[] = [];
    for (let i = 0; i < rawTags.length; i++) {
      const t = rawTags[i].trim();
      if (t.length > 0) {
        tags.push(t);
      }
    }
    try {
      await this.onSubmit(cleanTitle, cleanBody, this.selectedCategoryId, tags);
    } catch (err) {
      this.errorMsg = err instanceof Error ? err.message : String(err);
    } finally {
      this.submitting = false;
    }
  }

  private previewDisplayText(): string {
    let text = this.bodyText;
    for (let i = 0; i < this.uploadedImages.length; i++) {
      text = text.split(this.uploadedImages[i].markdown).join(`[已插入图片 ${i + 1}]`);
    }
    return text.trim().length > 0 ? text : '（暂无正文内容）';
  }

  @Builder
  private toolbarChip(label: string, onClickAction: () => void) {
    Text(label)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor($r('app.color.text_primary'))
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .borderRadius(12)
      .backgroundColor($r('app.color.elevated_bg'))
      .onClick(() => {
        onClickAction();
      })
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll() {
        Column({ space: 12 }) {
          if (this.errorMsg.length > 0) {
            Text(this.errorMsg)
              .fontSize(13)
              .fontColor($r('app.color.danger'))
              .padding(10)
              .width('100%')
              .borderRadius(12)
              .backgroundColor($r('app.color.warning_bg'))
          }

          if (this.statusHint.length > 0) {
            Row({ space: 8 }) {
              if (this.uploadingImages) {
                LoadingProgress().width(16).height(16).color(this.accentColor)
              }
              Text(this.statusHint)
                .fontSize(12)
                .fontColor(this.accentColor)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .borderRadius(12)
            .backgroundColor($r('app.color.surface_tint'))
          }

          if (!this.replyMode) {
            // Category selector (including subcategories)
            Column({ space: 8 }) {
              Text('选择板块')
                .fontSize(12.5)
                .fontWeight(FontWeight.Medium)
                .fontColor($r('app.color.text_secondary'))
              Scroll() {
                Row({ space: 8 }) {
                  ForEach(this.categories, (cat: DiscourseCategory) => {
                    Row({ space: 6 }) {
                      Circle().width(8).height(8).fill(cat.color)
                      Text(cat.name)
                        .fontSize(12.5)
                        .fontColor(this.selectedCategoryId === cat.id
                          ? this.accentFg
                          : $r('app.color.text_primary'))
                    }
                    .padding({ left: 11, right: 11, top: 6, bottom: 6 })
                    .borderRadius(15)
                    .backgroundColor(this.selectedCategoryId === cat.id
                      ? this.accentColor
                      : $r('app.color.group_bg'))
                    .border({ width: 0.5, color: $r('app.color.border_subtle') })
                    .onClick(() => {
                      this.selectedCategoryId = cat.id;
                    })
                  }, (cat: DiscourseCategory) => `compose_cat_${cat.id}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .align(Alignment.Start)
              .width('100%')
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)

            TextInput({ placeholder: '输入主题标题（简洁清晰）...', text: this.titleText })
              .height(44)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .borderRadius(14)
              .backgroundColor($r('app.color.group_bg'))
              .fontColor($r('app.color.text_primary'))
              .onChange((val: string) => {
                this.titleText = val;
              })

            TextInput({ placeholder: '标签（可选，逗号或空格分隔）', text: this.tagsText })
              .height(38)
              .fontSize(13)
              .borderRadius(14)
              .backgroundColor($r('app.color.group_bg'))
              .fontColor($r('app.color.text_primary'))
              .onChange((val: string) => {
                this.tagsText = val;
              })
          } else if (this.replyHeaderTitle.length > 0) {
            Text(this.replyHeaderTitle)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
          }

          // Discourse Web-style Markdown & Image Toolbar + Edit/Preview toggle
          Column({ space: 8 }) {
            Row({ space: 6 }) {
              // Real Image Upload Button
              Row({ space: 5 }) {
                if (this.uploadingImages) {
                  LoadingProgress().width(14).height(14).color(this.accentFg)
                } else {
                  SymbolGlyph($r('sys.symbol.ohos_photo'))
                    .fontSize(15)
                    .fontColor([this.accentFg])
                }
                Text(this.uploadingImages ? '上传中' : '插图')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.accentFg)
              }
              .padding({ left: 11, right: 11, top: 6, bottom: 6 })
              .borderRadius(14)
              .backgroundColor(this.accentColor)
              .onClick(() => {
                this.handlePickAndUploadImages();
              })

              // Official Sticker / Emoji Picker toggle
              Row({ space: 4 }) {
                SymbolGlyph($r('sys.symbol.face_smiling'))
                  .fontSize(15)
                  .fontColor([this.showEmojiPicker ? this.accentFg : $r('app.color.text_primary')])
                Text('表情')
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.showEmojiPicker ? this.accentFg : $r('app.color.text_primary'))
              }
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(14)
              .backgroundColor(this.showEmojiPicker ? this.accentColor : $r('app.color.elevated_bg'))
              .onClick(() => {
                this.showEmojiPicker = !this.showEmojiPicker;
                if (this.showEmojiPicker) {
                  this.previewMode = false;
                }
              })

              Scroll() {
                Row({ space: 6 }) {
                  this.toolbarChip('加粗', () => { this.appendSnippet('**加粗文字**'); })
                  this.toolbarChip('引用', () => { this.appendSnippet('> 引用内容'); })
                  this.toolbarChip('折叠', () => { this.appendSnippet('[details="点击展开"]\n隐藏内容\n[/details]'); })
                  this.toolbarChip('代码', () => { this.appendSnippet('```\n代码\n```'); })
                  this.toolbarChip('链接', () => { this.appendSnippet('[链接标题](https://)'); })
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .align(Alignment.Start)
              .layoutWeight(1)

              Text(this.previewMode ? '编辑' : '预览')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.accentColor)
                .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                .borderRadius(12)
                .backgroundColor($r('app.color.surface_tint'))
                .onClick(() => {
                  this.previewMode = !this.previewMode;
                  if (this.previewMode) {
                    this.showEmojiPicker = false;
                  }
                })
            }
            .width('100%')

            // Official USCF Sticker & Emoji Picker Drawer
            if (this.showEmojiPicker) {
              EmojiPickerPanel({
                panelHeight: 210,
                onSelectEmoji: (shortcode: string) => {
                  this.appendInlineToken(shortcode);
                },
                onClose: () => {
                  this.showEmojiPicker = false;
                }
              })
            }

            // Editor or Live Preview Box
            if (!this.previewMode) {
              TextArea({ placeholder: '支持 Discourse Markdown、官方贴纸 (:yaoming: :doge:) 与相册插图...', text: this.bodyText })
                .height(230)
                .fontSize(15)
                .borderRadius(14)
                .backgroundColor($r('app.color.group_bg'))
                .fontColor($r('app.color.text_primary'))
                .onChange((val: string) => {
                  this.bodyText = val;
                })
            } else {
              Column({ space: 10 }) {
                RichEmojiText({
                  segments: parseShortcodePreviewSegments(this.previewDisplayText(), EmojiStore.getUrlMap()),
                  fallbackText: this.previewDisplayText(),
                  fontSizeVp: 15,
                  lineHeightVp: 23,
                  textColor: $r('app.color.text_primary')
                })
                if (this.uploadedImages.length > 0) {
                  ForEach(this.uploadedImages, (asset: UploadedImageAsset) => {
                    Image(asset.previewSrc || asset.url)
                      .width('100%')
                      .constraintSize({ maxHeight: 260 })
                      .objectFit(ImageFit.Contain)
                      .borderRadius(12)
                      .backgroundColor($r('app.color.elevated_bg'))
                  }, (asset: UploadedImageAsset) => `prev_img_${asset.id}_${asset.markdown}`)
                }
              }
              .width('100%')
              .constraintSize({ minHeight: 230 })
              .padding(14)
              .borderRadius(14)
              .backgroundColor($r('app.color.group_bg'))
              .border({ width: 0.5, color: $r('app.color.border_subtle') })
            }
          }
          .width('100%')

          // Uploaded Image Thumbnail Tray
          if (this.uploadedImages.length > 0) {
            Column({ space: 6 }) {
              Text(`已上传图片 (${this.uploadedImages.length}) · 已自动写入正文 Markdown`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary'))
                .width('100%')
              Scroll() {
                Row({ space: 10 }) {
                  ForEach(this.uploadedImages, (asset: UploadedImageAsset) => {
                    Stack({ alignContent: Alignment.TopEnd }) {
                      Image(asset.previewSrc || asset.url)
                        .width(86)
                        .height(86)
                        .borderRadius(12)
                        .objectFit(ImageFit.Cover)
                        .backgroundColor($r('app.color.elevated_bg'))
                        .border({ width: 0.5, color: $r('app.color.border_subtle') })

                      Button({ type: ButtonType.Circle }) {
                        SymbolGlyph($r('sys.symbol.xmark'))
                          .fontSize(10)
                          .fontColor(['#FFFFFF'])
                      }
                      .width(22)
                      .height(22)
                      .margin({ top: 4, right: 4 })
                      .backgroundColor('#B3000000')
                      .onClick(() => {
                        this.removeUploadedImage(asset);
                      })
                    }
                    .width(86)
                    .height(86)
                  }, (asset: UploadedImageAsset) => `thumb_${asset.id}_${asset.markdown}`)
                }
              }
              .scrollable(ScrollDirection.Horizontal)
              .scrollBar(BarState.Off)
              .align(Alignment.Start)
              .width('100%')
            }
            .width('100%')
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: this.topInset + 64, bottom: this.bottomInset + 28 })
      }
      .align(Alignment.TopStart)
      .width('100%')
      .height('100%')

      // Floating Liquid Glass Top Action Bar
      Row({ space: 10 }) {
        LiquidGlassButton({
          label: '取消',
          buttonHeight: 38,
          onTap: () => {
            this.onDismiss();
          }
        })

        Text(this.replyMode ? '撰写回复' : '发布新主题')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        LiquidGlassButton({
          label: this.submitting ? '发送中' : (this.replyMode ? '发送' : '发布'),
          buttonHeight: 38,
          filled: true,
          busy: this.submitting,
          enabledState: !this.submitting && !this.uploadingImages,
          onTap: () => {
            this.handlePublish();
          }
        })
      }
      .width('100%')
      .padding({ left: 14, right: 14, top: this.topInset + 8, bottom: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg'))
    .zIndex(85)
  }
}
