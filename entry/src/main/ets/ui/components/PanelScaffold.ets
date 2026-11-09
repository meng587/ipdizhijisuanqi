@Builder
export function PanelHeaderBackIcon() {
  SymbolGlyph($r('sys.symbol.chevron_left'))
    .fontSize(18)
    .fontColor([$r('app.color.text_primary_color')])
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
      .backgroundColor($r('app.color.input_bg_color'))
      .justifyContent(FlexAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
      .onClick(() => {
        this.onBack();
      })

      Text(this.headerTitle)
        .fontSize(17)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.text_primary_color'))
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
  onBack: () => void = () => {};
  @BuilderParam contentBuilder: () => void = PanelEmptyContent;

  build() {
    Column() {
      PanelHeader({ headerTitle: this.scaffoldTitle, onBack: () => { this.onBack(); } })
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
    .backgroundColor($r('app.color.page_bg_color'))
    .linearGradient({ angle: 180, colors: [[$r('app.color.page_bg_top_color'), 0], [$r('app.color.page_bg_color'), 0.45]] })
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.animation({ duration: 1 }),
      TransitionEffect.OPACITY.animation({ duration: 350, curve: Curve.Friction })
    ))
  }
}
