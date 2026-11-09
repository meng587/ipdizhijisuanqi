import { curves } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { SectionLabel } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { sanitizeDomainText } from '../model/InputSanitizer';
import { WhoisClient } from '../model/WhoisClient';

@Component
export struct WhoisPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State whoisQueryText: string = '';
  @State whoisServerText: string = '';
  @State whoisRunning: boolean = false;
  @State whoisResultText: string = '';
  @State hasResult: boolean = false;
  @State errorText: string = '';
  private whoisClient: WhoisClient = new WhoisClient();
  private whoisCancelled: boolean = false;
  whoisResultScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.services.setCancelHandler(10, (): void => {
      this.cancelWhois();
    });
  }

  aboutToDisappear(): void {
    this.cancelWhois();
  }

  cancelWhois(): void {
    this.whoisCancelled = true;
    this.whoisClient.cancel();
    this.whoisRunning = false;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    this.errorText = message;
  }

  handleQueryChange(text: string): void {
    this.whoisQueryText = text;
  }

  handleServerChange(text: string): void {
    this.whoisServerText = sanitizeDomainText(text);
  }

  copyResult(): void {
    if (this.whoisResultText.length === 0) {
      return;
    }
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, 'whois_all', this.whoisResultText, -1, -1);
  }

  startLookup(): void {
    if (this.whoisRunning) {
      return;
    }
    const query: string = this.whoisQueryText.trim();
    if (query.length === 0) {
      this.setError('请输入要查询的域名、IP 或 ASN');
      return;
    }
    this.errorText = '';
    this.whoisCancelled = false;
    this.whoisRunning = true;
    this.hasResult = false;
    this.whoisClient.lookup(query, this.whoisServerText)
      .then((text: string): void => {
        this.whoisRunning = false;
        if (this.whoisCancelled) {
          return;
        }
        const trimmed: string = text.trim();
        if (trimmed.length === 0) {
          this.setError('查询结果为空，请检查查询对象或更换 Whois 服务器');
          return;
        }
        this.whoisResultText = trimmed;
        this.hasResult = true;
      })
      .catch((error: BusinessError): void => {
        this.whoisRunning = false;
        if (this.whoisCancelled) {
          return;
        }
        this.setError(`查询失败：${error.message}`);
      });
  }

  build() {
    if (this.funcPage === 10) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'Whois 查询',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '查询对象' })
              TextInput({ placeholder: '例如 example.com / 8.8.8.8 / AS4134', text: this.whoisQueryText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor($r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleQueryChange(text);
                })
              SectionLabel({ labelText: 'Whois 服务器（可选）' })
              TextInput({ placeholder: '默认 whois.iana.org，支持自动转介', text: this.whoisServerText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor($r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleServerChange(text);
                })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))

            Button() {
              Row({ space: 8 }) {
                if (this.whoisRunning) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.whoisRunning ? '查询中…' : '开始查询')
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
              }
            }
              .width('100%')
              .height(48)
              .borderRadius(24)
              .linearGradient({ angle: 135, colors: [[$r('app.color.gradient_start_color'), 0], [$r('app.color.gradient_end_color'), 1]] })
              .shadow({ radius: 12, color: $r('app.color.button_shadow_color'), offsetY: 6 })
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
              .margin({ top: 14 })
              .enabled(!this.whoisRunning)
              .onClick(() => {
                this.startLookup();
              })
            ErrorRowArea({ errorText: this.errorText })

            if (this.hasResult) {
              Column() {
                Row() {
                  Text('查询结果')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary_color'))
                  Blank()
                  Row({ space: 4 }) {
                    SymbolGlyph($r('sys.symbol.text_clipboard'))
                      .fontSize(13)
                      .fontColor([$r('app.color.primary_color')])
                    Text('复制全部')
                      .fontSize(13)
                      .fontColor($r('app.color.primary_color'))
                  }
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
                  .onClick(() => {
                    this.copyResult();
                  })
                }
                .width('100%')
                Scroll(this.whoisResultScroller) {
                  Text(this.whoisResultText)
                    .fontSize(12)
                    .fontFamily('monospace')
                    .fontColor($r('app.color.text_primary_color'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                }
                .width('100%')
                .height(420)
                .padding(10)
                .borderRadius(12)
                .backgroundColor('#1C1C1E')
                .scrollBar(BarState.Auto)
                .edgeEffect(EdgeEffect.Spring)
                .align(Alignment.Top)
                .margin({ top: 8 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor($r('app.color.card_bg_color'))
              .border({ width: 1, color: $r('app.color.card_border_color') })
              .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
              .margin({ top: 12 })
              .alignItems(HorizontalAlign.Start)
              .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
            }
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
