import { appColor } from '../../theme/ThemeManager';
import { inputMethod } from '@kit.IMEKit';

@Builder
function EmbeddedSheetEmpty() {
}

@Component
export struct EmbeddedActionSheet {
  @Prop @Watch('onSheetVisibleChange') sheetVisible: boolean = false;
  @Prop sheetTitle: string = '';
  @Prop sheetWidth: number = 520;
  onClose: () => void = () => {};
  @BuilderParam contentBuilder: () => void = EmbeddedSheetEmpty;

  aboutToAppear(): void {
    if (this.sheetVisible) {
      this.hideKeyboard();
    }
  }

  onSheetVisibleChange(): void {
    if (this.sheetVisible) {
      this.hideKeyboard();
    }
  }

  hideKeyboard(): void {
    try {
      this.getUIContext().getFocusController().clearFocus();
      inputMethod.getController().stopInputSession().then((): void => {
      }).catch((): void => {
      });
    } catch (error) {
    }
  }

  @Builder
  SheetTitleBar() {
    Text(this.sheetTitle)
      .fontSize(18)
      .fontWeight(FontWeight.Bold)
      .fontColor(appColor('text_primary_color'))
      .width('100%')
      .padding({ left: 20, right: 20, top: 20, bottom: 4 })
  }

  build() {
    if (this.sheetVisible) {
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#66000000')
          .onClick(() => {
            this.onClose();
          })
        Column() {
          if (this.sheetTitle.length > 0) {
            this.SheetTitleBar()
          }
          Scroll() {
            Column() {
              this.contentBuilder()
            }
            .width('100%')
          }
          .width('100%')
          .flexShrink(1)
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.None)
          .align(Alignment.Top)
        }
        .width(this.sheetWidth)
        .constraintSize({ maxHeight: '88%' })
        .borderRadius(24)
        .backgroundColor(appColor('page_bg_color'))
        .border({ width: 1, color: appColor('card_border_color') })
        .shadow({ radius: 24, color: appColor('card_shadow_color'), offsetY: 8 })
        .clip(true)
        .onClick(() => {
        })
      }
      .width('100%')
      .height('100%')
      .transition(TransitionEffect.OPACITY.animation({ duration: 160 }))
    }
  }
}