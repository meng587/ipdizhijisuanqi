import { appColor } from '../../theme/ThemeManager';
import { curves } from '@kit.ArkUI';

@Component
export struct ErrorRowArea {
  @Prop errorText: string = '';

  build() {
    if (this.errorText.length > 0) {
      Row() {
        Text(this.errorText)
          .fontSize(13)
          .fontColor(appColor('error_text_color'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      .height(32)
      .alignItems(VerticalAlign.Center)
      .padding({ left: 12, right: 12 })
      .borderRadius(12)
      .backgroundColor(appColor('error_bg_color'))
      .margin({ top: 8 })
      .transition(TransitionEffect.OPACITY.animation({ duration: 200 }))
    }
  }
}
