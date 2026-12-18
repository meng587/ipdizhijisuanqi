import { appColor } from '../../theme/ThemeManager';
import { SectionLabelOptions, InputErrorOptions } from '../UiTypes';

@Builder
export function SectionLabel(options: SectionLabelOptions) {
  Row({ space: 6 }) {
    Column()
      .width(4)
      .height(14)
      .borderRadius(2)
      .backgroundColor(appColor('primary_color'))
    Text(options.labelText)
      .fontSize(13)
      .fontWeight(FontWeight.Medium)
      .fontColor(appColor('text_secondary_color'))
  }
  .width('100%')
  .margin({ top: 10 })
}

@Builder
export function InputError(options: InputErrorOptions) {
  if (options.errorText.length > 0) {
    Text(options.errorText)
      .fontSize(11)
      .fontColor(appColor('error_text_color'))
      .width('100%')
      .margin({ top: 4 })
  }
}
