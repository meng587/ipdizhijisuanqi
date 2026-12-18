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
  onBack: () => void = () => {};

  build() {
    Row() {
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

      Text(this.headerTitle)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_primary_color'))
        .margin({ left: 12 })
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
  @Prop scaffoldTitle: string = '';
  @Prop trailingText: string = '';
  onBack: () => void = () => {};
  onTrailing: () => void = () => {};
  @BuilderParam contentBuilder: () => void = PanelEmptyContent;

  build() {
    Column() {
      Row() {
        PanelHeader({ headerTitle: this.scaffoldTitle, onBack: () => { this.onBack(); } })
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
      .alignItems(VerticalAlign.Center)
      Scroll() {
        Column() {
          this.contentBuilder()
        }
        .width('100%')
        .padding({ bottom: 32 })
      }
      .width('100%')
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.Top)
      .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 48 })
    .backgroundColor(appColor('page_bg_color'))
    .linearGradient({ angle: 180, colors: [[appColor('page_bg_top_color'), 0], [appColor('page_bg_color'), 0.45]] })
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.animation({ duration: 1 }),
      TransitionEffect.OPACITY.animation({ duration: 350, curve: Curve.Friction })
    ))
  }
}
