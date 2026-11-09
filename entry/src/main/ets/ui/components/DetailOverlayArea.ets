import { curves } from '@kit.ArkUI';
import { IpSubnetRow } from '../UiTypes';

@Component
export struct DetailOverlayArea {
  @Prop overlayVisible: boolean = false;
  @Prop resultRows: IpSubnetRow[] = [];
  @Prop copiedRowId: string = '';
  @Prop copyBounceTrigger: number = 0;
  transitionId: string = 'resultHero';
  onClose: () => void = () => {};
  onCopyRow: (rowId: string, text: string, tapX: number, tapY: number) => void = () => {};
  private copyBounceEffect: BounceSymbolEffect = new BounceSymbolEffect(EffectScope.WHOLE, EffectDirection.UP);

  private getCopyTrigger(rowId: string): number {
    if (this.copiedRowId === rowId) {
      return this.copyBounceTrigger;
    }
    return 0;
  }

  private getCopyIconColor(rowId: string): ResourceColor {
    if (this.copiedRowId === rowId) {
      return $r('app.color.primary_color');
    }
    return $r('app.color.text_secondary_color');
  }

  private getHeroLabel(): string {
    if (this.resultRows.length > 0) {
      return this.resultRows[0].rowLabel;
    }
    return '';
  }

  private getHeroValue(): string {
    if (this.resultRows.length > 0) {
      return this.resultRows[0].rowValue;
    }
    return '';
  }

  build() {
    if (this.overlayVisible) {
      Column() {
        Row() {
          Column() {
            Text(this.getHeroLabel())
              .fontSize(12)
              .fontColor($r('app.color.text_secondary_color'))
              .width('100%')
            if (this.getHeroValue().length > 28) {
              Marquee({ start: true, step: 2, loop: -1, src: this.getHeroValue() })
                .width('100%')
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.primary_color'))
                .fontFamily('monospace')
                .allowScale(false)
                .margin({ top: 2 })
            } else {
              Text(this.getHeroValue())
                .fontSize(24)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.primary_color'))
                .fontFamily('monospace')
                .width('100%')
                .margin({ top: 2 })
            }
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Column() {
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(18)
              .fontColor([$r('app.color.text_secondary_color')])
          }
          .width(36)
          .height(36)
          .borderRadius(18)
          .backgroundColor($r('app.color.input_bg_color'))
          .justifyContent(FlexAlign.Center)
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
          .onClick(() => {
            this.onClose();
          })
        }
        .width('100%')
        .padding(12)
        .borderRadius(12)
        .linearGradient({ angle: 135, colors: [[$r('app.color.primary_soft_color'), 0], [$r('app.color.primary_soft_end_color'), 1]] })
        .alignItems(VerticalAlign.Top)
        .geometryTransition(this.transitionId)
        .transition(TransitionEffect.OPACITY)

        Scroll() {
          Column() {
            ForEach(this.resultRows, (row: IpSubnetRow, index: number) => {
              if (index !== 0) {
                Column() {
                  Divider()
                    .color($r('app.color.divider_color'))
                  Row() {
                    Column() {
                      Text(row.rowLabel)
                        .fontSize(13)
                        .fontColor($r('app.color.text_secondary_color'))
                        .width('100%')
                        .margin({ top: 12 })
                      if (row.rowValue.length > 28) {
                        Marquee({ start: true, step: 2, loop: -1, src: row.rowValue })
                          .width('100%')
                          .fontColor($r('app.color.text_primary_color'))
                          .fontSize(16)
                          .fontWeight(FontWeight.Medium)
                          .fontFamily('monospace')
                          .allowScale(false)
                          .margin({ top: 3 })
                      } else {
                        Text(row.rowValue)
                          .fontSize(16)
                          .fontWeight(FontWeight.Medium)
                          .fontColor($r('app.color.text_primary_color'))
                          .fontFamily('monospace')
                          .width('100%')
                          .margin({ top: 3 })
                      }
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)
                    SymbolGlyph($r('sys.symbol.text_clipboard'))
                      .fontSize(16)
                      .fontColor([this.getCopyIconColor(row.rowId)])
                      .symbolEffect(this.copyBounceEffect, this.getCopyTrigger(row.rowId))
                      .margin({ left: 8, top: 16 })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Top)
                  .onClick((event: ClickEvent) => {
                    this.onCopyRow(row.rowId, row.rowValue, event.windowX, event.windowY);
                  })
                }
                .width('100%')
                .padding({ bottom: 12 })
                .alignItems(HorizontalAlign.Start)
              }
            }, (row: IpSubnetRow) => `${row.rowId}_${row.rowValue}`)
            Text('点击任意行可复制到剪贴板')
              .fontSize(11)
              .fontColor($r('app.color.text_secondary_color'))
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 18 })
          }
          .width('100%')
          .padding(12)
          .borderRadius(16)
          .backgroundColor($r('app.color.card_bg_color'))
          .border({ width: 1, color: $r('app.color.card_border_color') })
          .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
          .margin({ top: 12 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .align(Alignment.Center)
        .transition(TransitionEffect.OPACITY.animation({ delay: 80, duration: 260, curve: Curve.Friction }))
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16, top: 48, bottom: 32 })
      .backgroundColor($r('app.color.page_bg_color'))
      .linearGradient({ angle: 180, colors: [[$r('app.color.page_bg_top_color'), 0], [$r('app.color.page_bg_color'), 0.45]] })
      .transition(TransitionEffect.asymmetric(
        TransitionEffect.OPACITY.animation({ duration: 1 }),
        TransitionEffect.OPACITY.animation({ duration: 350, curve: Curve.Friction })
      ))
    }
  }
}
