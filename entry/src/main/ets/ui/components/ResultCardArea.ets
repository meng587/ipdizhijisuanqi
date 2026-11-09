import { curves } from '@kit.ArkUI';
import { IpSubnetRow } from '../UiTypes';

@Component
export struct ResultCardArea {
  @Prop resultRows: IpSubnetRow[] = [];
  @Prop heroVisible: boolean = false;
  @Prop copiedRowId: string = '';
  @Prop copyBounceTrigger: number = 0;
  transitionId: string = 'resultHero';
  onOpenDetail: () => void = () => {};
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

  build() {
    if (this.resultRows.length > 0) {
      Column() {
        ForEach(this.resultRows, (row: IpSubnetRow, index: number) => {
          if (index === 0) {
            if (this.heroVisible) {
              Column() {
                Text(row.rowLabel)
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary_color'))
                  .width('100%')
                Row({ space: 6 }) {
                  if (row.rowValue.length > 28) {
                    Marquee({ start: true, step: 2, loop: -1, src: row.rowValue })
                      .layoutWeight(1)
                      .fontSize(20)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.primary_color'))
                      .fontFamily('monospace')
                      .allowScale(false)
                  } else {
                    Text(row.rowValue)
                      .fontSize(20)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.primary_color'))
                      .fontFamily('monospace')
                      .layoutWeight(1)
                  }
                  SymbolGlyph($r('sys.symbol.chevron_right'))
                    .fontSize(16)
                    .fontColor([$r('app.color.text_secondary_color')])
                }
                .width('100%')
                .margin({ top: 2 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(12)
              .linearGradient({ angle: 135, colors: [[$r('app.color.primary_soft_color'), 0], [$r('app.color.primary_soft_end_color'), 1]] })
              .alignItems(HorizontalAlign.Start)
              .margin({ bottom: 8 })
              .geometryTransition(this.transitionId)
              .transition(TransitionEffect.OPACITY)
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
              .onClick(() => {
                this.onOpenDetail();
              })
            }
          } else {
            Column() {
              Divider()
                .color($r('app.color.divider_color'))
              Row() {
                Column() {
                  Text(row.rowLabel)
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                    .width('100%')
                    .margin({ top: 10 })
                  if (row.rowValue.length > 28) {
                    Marquee({ start: true, step: 2, loop: -1, src: row.rowValue })
                      .width('100%')
                      .fontColor($r('app.color.text_primary_color'))
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontFamily('monospace')
                      .allowScale(false)
                      .margin({ top: 2 })
                  } else {
                    Text(row.rowValue)
                      .fontSize(14)
                      .fontWeight(FontWeight.Medium)
                      .fontColor($r('app.color.text_primary_color'))
                      .fontFamily('monospace')
                      .width('100%')
                      .margin({ top: 2 })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                SymbolGlyph($r('sys.symbol.text_clipboard'))
                  .fontSize(15)
                  .fontColor([this.getCopyIconColor(row.rowId)])
                  .symbolEffect(this.copyBounceEffect, this.getCopyTrigger(row.rowId))
                  .margin({ left: 8, top: 14 })
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
              .onClick((event: ClickEvent) => {
                this.onCopyRow(row.rowId, row.rowValue, event.windowX, event.windowY);
              })
            }
            .width('100%')
            .padding({ bottom: 10 })
            .alignItems(HorizontalAlign.Start)
          }
        }, (row: IpSubnetRow) => `${row.rowId}_${row.rowValue}`)
      }
      .width('100%')
      .padding(12)
      .borderRadius(16)
      .backgroundColor($r('app.color.card_bg_color'))
      .border({ width: 1, color: $r('app.color.card_border_color') })
      .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
      .margin({ top: 12 })
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 20 })).animation({ duration: 320, curve: Curve.FastOutSlowIn }))
    }
  }
}
