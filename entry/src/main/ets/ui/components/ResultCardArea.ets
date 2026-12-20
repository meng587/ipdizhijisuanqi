import { appColor } from '../../theme/ThemeManager';
import { curves } from '@kit.ArkUI';
import { IpSubnetRow } from '../UiTypes';

@Component
export struct ResultCardArea {
  @Prop resultRows: IpSubnetRow[] = [];
  @Prop heroVisible: boolean = false;
  @Prop heroOnly: boolean = false;
  @Prop modeLabel: string = 'IPv4';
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
      return appColor('primary_color');
    }
    return appColor('text_secondary_color');
  }

  private getCidrChip(value: string): string {
    const slash: number = value.lastIndexOf('/');
    if (slash >= 0 && slash < value.length - 1) {
      return value.substring(slash);
    }
    return '';
  }

  private getRowValue(rowId: string): string {
    for (let i: number = 0; i < this.resultRows.length; i++) {
      if (this.resultRows[i].rowId === rowId) {
        return this.resultRows[i].rowValue;
      }
    }
    return '';
  }

  private getNetworkPlain(value: string): string {
    const slash: number = value.lastIndexOf('/');
    if (slash > 0) {
      return value.substring(0, slash);
    }
    return value;
  }

  private isIpv6Mode(): boolean {
    return this.modeLabel === 'IPv6';
  }

  private statLabel(index: number): string {
    if (this.isIpv6Mode()) {
      if (index === 0) {
        return '起始地址';
      }
      if (index === 1) {
        return '地址总数';
      }
      return '结束地址';
    }
    if (index === 0) {
      return '网络地址';
    }
    if (index === 1) {
      return '可用主机';
    }
    return '广播地址';
  }


  private statWeight(index: number): number {
    if (!this.isIpv6Mode()) {
      if (index === 0) {
        return 0.95;
      }
      if (index === 1) {
        return 0.7;
      }
      return 1.35;
    }
    if (index === 0) {
      return 0.9;
    }
    if (index === 1) {
      return 0.75;
    }
    return 2.35;
  }

  private statValue(index: number): string {
    if (this.isIpv6Mode()) {
      if (index === 0) {
        const first: string = this.getRowValue('first');
        return first.length > 0 ? first : this.getNetworkPlain(this.resultRows[0].rowValue);
      }
      if (index === 1) {
        const total: string = this.getRowValue('total');
        const cut: number = total.indexOf('（');
        return cut > 0 ? total.substring(0, cut) : total;
      }
      return this.getRowValue('last');
    }
    if (index === 0) {
      return this.getNetworkPlain(this.resultRows[0].rowValue);
    }
    if (index === 1) {
      return this.getRowValue('usable');
    }
    return this.getRowValue('broadcast');
  }

  @Builder
  HeroOnlyCard() {
    Column() {
      Row() {
        Text('子网信息')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#B8FFFFFF')
        Blank()
        Text(`${this.modeLabel} · ${this.getCidrChip(this.resultRows[0].rowValue)}`)
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .padding({ left: 9, right: 9, top: 4, bottom: 4 })
          .borderRadius(10)
          .backgroundColor('#29FFFFFF')
      }
      .width('100%')

      Row() {
        if (this.resultRows[0].rowValue.length > 24) {
          Marquee({ start: true, step: 2, loop: -1, src: this.resultRows[0].rowValue })
            .layoutWeight(1)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .fontFamily('monospace')
            .allowScale(false)
        } else {
          Text(this.resultRows[0].rowValue)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .fontFamily('monospace')
            .layoutWeight(1)
        }
      }
      .width('100%')
      .margin({ top: 8 })

      Row()
        .width('100%')
        .height(1)
        .backgroundColor('#24FFFFFF')
        .margin({ top: 13, bottom: 12 })

      Row() {
        Column() {
          Text(this.statLabel(0))
            .fontSize(11)
            .fontColor('#B8C6F2')
          Text(this.statValue(0))
            .fontSize(this.isIpv6Mode() ? 10.5 : 12.5)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .fontFamily('monospace')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 3 })
        }
        .layoutWeight(this.statWeight(0))
        .alignItems(HorizontalAlign.Start)

        Column() {
          Text(this.statLabel(1))
            .fontSize(11)
            .fontColor('#B8C6F2')
          Text(this.statValue(1))
            .fontSize(12.5)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .fontFamily('monospace')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 3 })
        }
        .layoutWeight(this.statWeight(1))
        .alignItems(HorizontalAlign.Start)

        Column() {
          Text(this.statLabel(2))
            .fontSize(11)
            .fontColor('#B8C6F2')
          Text(this.statValue(2))
            .fontSize(this.isIpv6Mode() ? 10.5 : 11.5)
            .fontWeight(FontWeight.Bold)
            .fontColor('#FFFFFF')
            .fontFamily('monospace')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 3 })
        }
        .layoutWeight(this.statWeight(2))
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')

      if (this.getRowValue('range').length > 0) {
        Row() {
          Text('可用范围')
            .fontSize(11)
            .fontColor('#B8C6F2')
          Blank()
          Text(this.getRowValue('range').replace(' ~ ', ' – '))
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .fontFamily('monospace')
            .maxLines(1)
        }
        .width('100%')
        .padding({ left: 10, right: 10, top: 8, bottom: 8 })
        .borderRadius(10)
        .backgroundColor('#1FFFFFFF')
        .margin({ top: 12 })
      }
    }
    .width('100%')
    .padding(16)
    .borderRadius(20)
    .linearGradient({
      angle: 135,
      colors: [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]]
    })
    .border({ width: 1, color: appColor('hero_border_color') })
    .shadow({ radius: 16, color: appColor('button_shadow_color'), offsetY: 8 })
    .alignItems(HorizontalAlign.Start)
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      this.onCopyRow('network', this.resultRows[0].rowValue, -1, -1);
    })
  }

  build() {
    if (this.resultRows.length > 0) {
      if (this.heroOnly) {
        this.HeroOnlyCard()
      } else {
        Column() {
          ForEach(this.resultRows, (row: IpSubnetRow, index: number) => {
            if (index === 0) {
              if (this.heroVisible) {
                // 深色渐变 Hero 结果卡：网络地址 + CIDR 标签 + 等宽大字
                Column() {
                  Row() {
                    Text(row.rowLabel)
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor('#B8FFFFFF')
                    Blank()
                    if (this.getCidrChip(row.rowValue).length > 0) {
                      Text(`IPv4 · ${this.getCidrChip(row.rowValue)}`)
                        .fontSize(11)
                        .fontWeight(FontWeight.Medium)
                        .fontColor('#FFFFFF')
                        .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                        .borderRadius(10)
                        .backgroundColor('#29FFFFFF')
                    }
                  }
                  .width('100%')

                  Row({ space: 6 }) {
                    if (row.rowValue.length > 24) {
                      Marquee({ start: true, step: 2, loop: -1, src: row.rowValue })
                        .layoutWeight(1)
                        .fontSize(24)
                        .fontWeight(FontWeight.Bold)
                        .fontColor('#FFFFFF')
                        .fontFamily('monospace')
                        .allowScale(false)
                    } else {
                      Text(row.rowValue)
                        .fontSize(24)
                        .fontWeight(FontWeight.Bold)
                        .fontColor('#FFFFFF')
                        .fontFamily('monospace')
                        .layoutWeight(1)
                    }
                    SymbolGlyph($r('sys.symbol.chevron_right'))
                      .fontSize(16)
                      .fontColor(['#CCFFFFFF'])
                  }
                  .width('100%')
                  .margin({ top: 8 })
                }
                .width('100%')
                .padding(18)
                .borderRadius(20)
                .linearGradient({
                  angle: 135,
                  colors: [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]]
                })
                .border({ width: 1, color: appColor('hero_border_color') })
                .shadow({ radius: 16, color: appColor('button_shadow_color'), offsetY: 8 })
                .alignItems(HorizontalAlign.Start)
                .margin({ bottom: 10 })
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
                  .color(appColor('divider_color'))
                Row() {
                  Column() {
                    Text(row.rowLabel)
                      .fontSize(12)
                      .fontColor(appColor('text_secondary_color'))
                      .width('100%')
                      .margin({ top: 10 })
                    if (row.rowValue.length > 28) {
                      Marquee({ start: true, step: 2, loop: -1, src: row.rowValue })
                        .width('100%')
                        .fontColor(appColor('text_primary_color'))
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontFamily('monospace')
                        .allowScale(false)
                        .margin({ top: 2 })
                    } else {
                      Text(row.rowValue)
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(appColor('text_primary_color'))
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
        .padding(14)
        .borderRadius(18)
        .backgroundColor(appColor('card_bg_color'))
        .border({ width: 1, color: appColor('card_border_color') })
        .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
        .margin({ top: 12 })
        .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 20 })).animation({ duration: 320, curve: Curve.FastOutSlowIn }))
      }
    }
  }
}