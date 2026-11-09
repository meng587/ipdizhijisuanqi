import { CardButton, CardFuncConfigStore, getFuncLabel } from '../model/CardFuncConfigStore';
import { formBindingData, formProvider } from '@kit.FormKit';
import { common } from '@kit.AbilityKit';
import { curves, router } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';

const DOMAIN = 0x0003;
const TAG = 'CardSettings';
const ALL_FUNC_IDS: number[] = [-1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14];
const CARD_MAX_COUNT: number = 6;
const CARD_MIN_COUNT: number = 1;
const CARD_ITEM_INTERVAL: number = 64;
const DRAG_NONE: number = -100;

/**
 * 卡片设置页：双入口复用（应用内 router 跳转 + 桌面长按卡片「编辑」拉起 EntryEditAbility）。
 * 已选列表长按拖拽排序；可添加区点选增删；上限 6 / 下限 1 校验；变更即时持久化；
 * 「立即刷新」遍历 formId 注册表按尺寸裁剪后主动刷新桌面卡片。
 */
@Entry
@Component
struct CardSettings {
  @State selectedIds: number[] = [];
  @State availableIds: number[] = [];
  @State selectedLongPressItem: number = DRAG_NONE;
  @State selectedDragItem: number = DRAG_NONE;
  @State dragOffsetY: number = 0;
  private dragRefOffset: number = 0;

  aboutToAppear(): void {
    const context: common.Context = getContext(this);
    CardFuncConfigStore.loadConfig(context).then((ids: number[]) => {
      this.selectedIds = ids;
      this.refreshAvailableIds();
    }).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'loadConfig failed, code: %{public}d, message: %{public}s', error.code, error.message);
      this.selectedIds = CardFuncConfigStore.getDefaultConfig();
      this.refreshAvailableIds();
    });
  }

  onBackPress(): boolean {
    this.handleBack();
    return true;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  showToast(message: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message: message, duration: 1600, bottom: '45%' });
  }

  refreshAvailableIds(): void {
    const remaining: number[] = [];
    for (let i = 0; i < ALL_FUNC_IDS.length; i++) {
      if (this.selectedIds.indexOf(ALL_FUNC_IDS[i]) < 0) {
        remaining.push(ALL_FUNC_IDS[i]);
      }
    }
    this.availableIds = remaining;
  }

  persistConfig(): void {
    this.refreshAvailableIds();
    CardFuncConfigStore.saveConfig(getContext(this), this.selectedIds.slice(0)).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'saveConfig failed, code: %{public}d, message: %{public}s', error.code, error.message);
    });
  }

  addFunc(funcId: number): void {
    if (this.selectedIds.indexOf(funcId) >= 0) {
      return;
    }
    if (this.selectedIds.length >= CARD_MAX_COUNT) {
      this.tickHaptic();
      this.showToast($r('app.string.card_settings_limit_upper'));
      return;
    }
    this.tickHaptic();
    const next: number[] = this.selectedIds.slice(0);
    next.push(funcId);
    this.selectedIds = next;
    this.persistConfig();
  }

  removeFunc(funcId: number): void {
    if (this.selectedIds.length <= CARD_MIN_COUNT) {
      this.tickHaptic();
      this.showToast($r('app.string.card_settings_limit_lower'));
      return;
    }
    this.tickHaptic();
    const next: number[] = this.selectedIds.slice(0);
    const index: number = next.indexOf(funcId);
    if (index < 0) {
      return;
    }
    next.splice(index, 1);
    this.selectedIds = next;
    this.persistConfig();
  }

  /**
   * 返回逻辑：页面栈仅一页（EntryEditAbility 全屏编辑场景）时 terminateSelf 退出，
   * 应用内 router 场景走 router.back。
   */
  handleBack(): void {
    const state: router.RouterState = router.getState();
    if (state.index === 0) {
      const abilityContext: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      abilityContext.terminateSelf().catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'terminateSelf failed, code: %{public}d, message: %{public}s',
          error.code, error.message);
      });
      return;
    }
    router.back();
  }

  /**
   * 立即刷新桌面卡片：listForms → 遍历注册表 → buildButtons（按尺寸裁剪）→ updateForm，
   * 逐个 try/catch 失败计数，完成后 toast 结果。
   */
  async refreshCards(): Promise<void> {
    this.tickHaptic();
    const context: common.Context = getContext(this);
    let registry: Record<string, string> = {};
    try {
      registry = await CardFuncConfigStore.listForms(context);
    } catch (error) {
      const err = error as BusinessError;
      hilog.error(DOMAIN, TAG, 'listForms failed, code: %{public}d, message: %{public}s', err.code, err.message);
    }
    const formIds: string[] = Object.keys(registry);
    if (formIds.length === 0) {
      hilog.info(DOMAIN, TAG, 'refreshCards: no registered forms');
      this.showToast($r('app.string.card_settings_no_cards'));
      return;
    }
    const configIds: number[] = this.selectedIds.slice(0);
    let successCount: number = 0;
    let failCount: number = 0;
    for (let i = 0; i < formIds.length; i++) {
      const formId: string = formIds[i];
      const dimension: string = registry[formId];
      const buttons: CardButton[] = CardFuncConfigStore.buildButtons(configIds, dimension);
      const formData: Record<string, Object> = { 'btnList': buttons };
      try {
        await formProvider.updateForm(formId, formBindingData.createFormBindingData(formData));
        successCount++;
      } catch (error) {
        failCount++;
        const err = error as BusinessError;
        hilog.error(DOMAIN, TAG, 'updateForm failed, formId: %{public}s, code: %{public}d, message: %{public}s',
          formId, err.code, err.message);
      }
    }
    hilog.info(DOMAIN, TAG, 'refreshCards done, success: %{public}d, fail: %{public}d', successCount, failCount);
    this.showToast($r('app.string.card_settings_refresh_result', successCount, failCount));
  }

  @Builder
  SelectedFuncRow(funcId: number) {
    Row() {
      SymbolGlyph($r('sys.symbol.line_3_horizontal'))
        .fontSize(14)
        .fontColor([$r('app.color.text_secondary_color')])
      Text(getFuncLabel(funcId))
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary_color'))
        .layoutWeight(1)
        .margin({ left: 10 })
      Column() {
        SymbolGlyph($r('sys.symbol.minus_circle_fill'))
          .fontSize(20)
          .fontColor([$r('app.color.error_text_color')])
      }
      .width(32)
      .height(32)
      .borderRadius(16)
      .justifyContent(FlexAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
      .onClick(() => {
        this.removeFunc(funcId);
      })
    }
    .width('100%')
    .height(56)
    .padding({ left: 14, right: 10 })
    .borderRadius(14)
    .backgroundColor($r('app.color.card_bg_color'))
    .border({ width: 1, color: $r('app.color.card_border_color') })
    .margin({ top: 8 })
    .translate({ y: this.selectedDragItem === funcId ? this.dragOffsetY : 0 })
    .zIndex(this.selectedDragItem === funcId ? 10 : 0)
    .opacity(this.selectedDragItem === funcId ? 0.92 : 1)
    .scale(this.selectedLongPressItem === funcId ? { x: 1.02, y: 1.02 } : { x: 1, y: 1 })
    .gesture(
      GestureGroup(GestureMode.Sequence,
        LongPressGesture({ repeat: false })
          .onAction(() => {
            this.tickHaptic();
            this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
              this.selectedLongPressItem = funcId;
            });
          })
          .onActionEnd(() => {
            this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
              this.selectedLongPressItem = DRAG_NONE;
            });
            if (this.selectedDragItem === funcId) {
              this.persistConfig();
              this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
                this.selectedDragItem = DRAG_NONE;
                this.dragOffsetY = 0;
              });
            }
          }),
        PanGesture({ fingers: 1, direction: PanDirection.Vertical, distance: 0 })
          .onActionStart(() => {
            this.selectedDragItem = funcId;
            this.dragOffsetY = 0;
            this.dragRefOffset = 0;
          })
          .onActionUpdate((event: GestureEvent) => {
            this.dragOffsetY = event.offsetY - this.dragRefOffset;
            const index: number = this.selectedIds.indexOf(funcId);
            if (this.dragOffsetY > CARD_ITEM_INTERVAL / 2 && index >= 0 && index < this.selectedIds.length - 1) {
              this.tickHaptic();
              this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 400, 38) }, (): void => {
                this.dragOffsetY -= CARD_ITEM_INTERVAL;
                this.dragRefOffset += CARD_ITEM_INTERVAL;
                const moved: number[] = this.selectedIds.splice(index, 1);
                this.selectedIds.splice(index + 1, 0, moved[0]);
              });
            } else if (this.dragOffsetY < -CARD_ITEM_INTERVAL / 2 && index > 0) {
              this.tickHaptic();
              this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 400, 38) }, (): void => {
                this.dragOffsetY += CARD_ITEM_INTERVAL;
                this.dragRefOffset -= CARD_ITEM_INTERVAL;
                const moved: number[] = this.selectedIds.splice(index, 1);
                this.selectedIds.splice(index - 1, 0, moved[0]);
              });
            }
          })
          .onActionEnd(() => {
            this.persistConfig();
            this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
              this.selectedLongPressItem = DRAG_NONE;
              this.selectedDragItem = DRAG_NONE;
              this.dragOffsetY = 0;
            });
          })
      )
    )
  }

  @Builder
  AvailableFuncChip(funcId: number) {
    Row({ space: 5 }) {
      SymbolGlyph($r('sys.symbol.plus_circle_fill'))
        .fontSize(15)
        .fontColor([$r('app.color.primary_color')])
      Text(getFuncLabel(funcId))
        .fontSize(13)
        .fontColor($r('app.color.text_primary_color'))
    }
    .padding({ left: 12, right: 14, top: 8, bottom: 8 })
    .borderRadius(18)
    .backgroundColor($r('app.color.card_bg_color'))
    .border({ width: 1, color: $r('app.color.card_border_color') })
    .margin({ top: 8, right: 8 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
    .opacity(this.selectedIds.length >= CARD_MAX_COUNT ? 0.45 : 1)
    .onClick(() => {
      this.addFunc(funcId);
    })
  }

  build() {
    Column() {
      Row() {
        Column() {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(20)
            .fontColor([$r('app.color.text_primary_color')])
        }
        .width(36)
        .height(36)
        .borderRadius(18)
        .justifyContent(FlexAlign.Center)
        .backgroundColor($r('app.color.card_bg_color'))
        .border({ width: 1, color: $r('app.color.card_border_color') })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
        .onClick(() => {
          this.handleBack();
        })

        Text($r('app.string.card_settings_title'))
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.text_primary_color'))
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        Row()
          .width(36)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 44 })

      Scroll() {
        Column() {
          Row() {
            Column()
              .width(4)
              .height(14)
              .borderRadius(2)
              .backgroundColor($r('app.color.primary_color'))
            Text($r('app.string.card_settings_selected_title'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary_color'))
              .margin({ left: 6 })
            Blank()
            Text($r('app.string.card_settings_selected_count', this.selectedIds.length))
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.primary_color'))
          }
          .width('100%')
          .margin({ top: 10 })

          Text($r('app.string.card_settings_drag_hint'))
            .fontSize(11)
            .fontColor($r('app.color.text_secondary_color'))
            .width('100%')
            .margin({ top: 8 })

          ForEach(this.selectedIds, (funcId: number) => {
            this.SelectedFuncRow(funcId)
          }, (funcId: number) => `selected_${funcId}`)

          Row() {
            Column()
              .width(4)
              .height(14)
              .borderRadius(2)
              .backgroundColor($r('app.color.primary_color'))
            Text($r('app.string.card_settings_available_title'))
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.text_secondary_color'))
              .margin({ left: 6 })
          }
          .width('100%')
          .margin({ top: 16 })

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.availableIds, (funcId: number) => {
              this.AvailableFuncChip(funcId)
            }, (funcId: number) => `available_${funcId}`)
          }
          .width('100%')
          .margin({ top: 0, right: -8 })

          Text($r('app.string.card_settings_capacity_hint'))
            .fontSize(11)
            .fontColor($r('app.color.text_secondary_color'))
            .width('100%')
            .lineHeight(18)
            .margin({ top: 16 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 4, bottom: 24 })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.None)
      .align(Alignment.Top)
      .enableScrollInteraction(this.selectedDragItem === DRAG_NONE)

      Column() {
        Button() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.arrow_clockwise'))
              .fontSize(17)
              .fontColor([Color.White])
            Text($r('app.string.card_settings_refresh_button'))
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
          }
        }
        .width('100%')
        .height(48)
        .backgroundColor($r('app.color.primary_color'))
        .borderRadius(14)
        .shadow({ radius: 10, color: $r('app.color.button_shadow_color'), offsetY: 4 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
        .onClick(() => {
          this.refreshCards();
        })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 10, bottom: 28 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg_color'))
    .linearGradient({ angle: 180, colors: [[$r('app.color.page_bg_top_color'), 0], [$r('app.color.page_bg_color'), 0.45]] })
  }
}
