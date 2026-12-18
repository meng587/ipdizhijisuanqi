import { appColor } from '../../theme/ThemeManager';
@Component
export struct ModeTabItem {
  @Prop itemLabel: string = '';
  @Prop itemSelected: boolean = false;
  onItemClick: () => void = () => {};

  build() {
    if (this.itemSelected) {
      Row({ space: 5 }) {
        Text(this.itemLabel)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
      }
      .width(80)
      .height(40)
      .justifyContent(FlexAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
      .onClick(() => {
        this.onItemClick();
      })
    } else {
      Row({ space: 5 }) {
        Text(this.itemLabel)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(appColor('text_secondary_color'))
      }
      .width(80)
      .height(40)
      .justifyContent(FlexAlign.Center)
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
      .onClick(() => {
        this.onItemClick();
      })
    }
  }
}
