import { curves } from '@kit.ArkUI';

@Component
export struct CalcButtonArea {
  onCalcClick: () => void = () => {};

  build() {
    Button('计算')
      .width('100%')
      .height(48)
      .fontSize(16)
      .fontWeight(FontWeight.Medium)
      .fontColor(Color.White)
      .borderRadius(24)
      .linearGradient({ angle: 135, colors: [[$r('app.color.gradient_start_color'), 0], [$r('app.color.gradient_end_color'), 1]] })
      .shadow({ radius: 12, color: $r('app.color.button_shadow_color'), offsetY: 6 })
      .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
      .margin({ top: 14 })
      .onClick(() => {
        this.onCalcClick();
      })
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
  }
}
