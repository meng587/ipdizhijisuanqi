import { appColor } from '../../theme/ThemeManager';
@Builder
export function PanelHeaderBackIcon() {
  SymbolGlyph($r('sys.symbol.chevron_left'))
    .fontSize(18)
    .fontColor([appColor('text_primary_color')])
}

@Component
export struct PanelHeader {
  @Prop headerTitle: string = '';
  @Prop showBack: boolean = true;
  onBack: () => void = () => {};

  build() {
    Row() {
      if (this.showBack) {
        Column() {
          PanelHeaderBackIcon()
        }
        .width(36)
        .height(36)
        .borderRadius(18)
        .backgroundColor(appColor('input_bg_color'))
        .justifyContent(FlexAlign.Center)
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
        .onClick(() => {
          this.onBack();
        })
      }

      Text(this.headerTitle)
        .fontSize(this.showBack ? 17 : 20)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_primary_color'))
        .margin({ left: this.showBack ? 12 : 0 })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}

@Builder
function PanelEmptyContent() {
}

@Component
export struct PanelScaffold {
  @Consume('panelEmbed') panelEmbed: boolean;
  @Prop scaffoldTitle: string = '';
  @Prop trailingText: string = '';
  onBack: () => void = () => {};
  onTrailing: () => void = () => {};
  @BuilderParam contentBuilder: () => void = PanelEmptyContent;

  build() {
    Column() {
      Row() {
        PanelHeader({ headerTitle: this.scaffoldTitle, showBack: !this.panelEmbed, onBack: () => { this.onBack(); } })
          .layoutWeight(1)
        if (this.trailingText.length > 0) {
          Text(this.trailingText)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(appColor('primary_color'))
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .borderRadius(10)
            .backgroundColor(appColor('primary_soft_color'))
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.94 })
            .onClick(() => {
              this.onTrailing();
            })
        }
      }
      .width('100%')
      .constraintSize({ maxWidth: this.panelEmbed ? 9999 : 760 })
      .alignItems(VerticalAlign.Center)
      Scroll() {
        Column() {
          this.contentBuilder()
        }
        .width('100%')
        .padding({ bottom: this.panelEmbed ? 20 : 32 })
      }
      .width('100%')
      .constraintSize({ maxWidth: this.panelEmbed ? 9999 : 760 })
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
      .margin({ top: this.panelEmbed ? 14 : 12 })
    }
    .width('100%')
    .height('100%')
    .padding(this.panelEmbed ? { left: 20, right: 20, top: 20, bottom: 0 } : { left: 16, right: 16, top: 48 })
    .backgroundColor(this.panelEmbed ? Color.Transparent : appColor('page_bg_color'))
    .linearGradient(this.panelEmbed ? { angle: 180, colors: [[Color.Transparent, 0], [Color.Transparent, 1]] } : { angle: 180, colors: [[appColor('page_bg_top_color'), 0], [appColor('page_bg_color'), 0.45]] })
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.animation({ duration: 1 }),
      TransitionEffect.OPACITY.animation({ duration: 350, curve: Curve.Friction })
    ))
  }
}
