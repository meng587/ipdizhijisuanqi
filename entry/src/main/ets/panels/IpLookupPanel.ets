import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { IpSourceResult, IpDisplayResult, lookupAllSources, buildDisplayResults, getLocalIpAddress } from '../model/IpLookup';
import { sanitizeIpV4Text, validateIpInput, validateCompleteIp } from '../model/InputSanitizer';

@Component
export struct IpLookupPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State ipLookupText: string = '';
  @State ipLooking: boolean = false;
  @State localIpText: string = '';
  @State ipDisplayResults: IpDisplayResult[] = [];
  @State ipLookupError: string = '';
  @State errorText: string = '';
  @State shakeOffset: number = 0;
  @State copiedRowId: string = '';

  aboutToAppear(): void {
    this.services.setOpenHandler(7, (): void => {
      this.refreshLocalIp();
    });
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    if (this.errorText.length === 0) {
      this.errorText = message;
      this.shakeInputCard();
    } else {
      this.errorText = message;
    }
  }

  shakeInputCard(): void {
    this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
      { duration: 90, curve: Curve.EaseOut, event: (): void => { this.shakeOffset = -8; } },
      { duration: 90, curve: Curve.EaseInOut, event: (): void => { this.shakeOffset = 8; } },
      { duration: 90, curve: Curve.EaseInOut, event: (): void => { this.shakeOffset = -5; } },
      { duration: 90, curve: Curve.EaseIn, event: (): void => { this.shakeOffset = 0; } }
    ]);
  }

  handleIpLookupChange(text: string): void {
    const cleaned: string = sanitizeIpV4Text(text);
    if (cleaned === this.ipLookupText) {
      this.ipLookupText = '';
    }
    this.ipLookupText = cleaned;
    this.ipLookupError = validateIpInput(cleaned);
  }

  refreshLocalIp(): void {
    getLocalIpAddress().then((ip: string): void => {
      this.localIpText = ip.length > 0 ? ip : '未获取到';
    }).catch((): void => {
      this.localIpText = '未获取到';
    });
  }

  startIpLookup(): void {
    if (this.ipLooking) {
      return;
    }
    const ip: string = this.ipLookupText.trim();
    if (ip.length > 0) {
      const ipError: string = validateCompleteIp(ip);
      if (ipError.length > 0 && ipError !== '请输入主机地址') {
        this.ipLookupError = ipError;
        return;
      }
    }
    this.errorText = '';
    this.ipDisplayResults = [];
    this.ipLooking = true;
    lookupAllSources(ip).then((results: IpSourceResult[]): void => {
      this.ipLooking = false;
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
        this.ipDisplayResults = buildDisplayResults(results);
      });
      let hasSuccess: boolean = false;
      for (let i: number = 0; i < results.length; i++) {
        if (results[i].info !== null) {
          hasSuccess = true;
          break;
        }
      }
      if (!hasSuccess) {
        this.setError('查询失败：所有数据源均未返回结果，请检查网络后重试');
      }
    }).catch((error: BusinessError): void => {
      this.ipLooking = false;
      this.setError(`查询失败：${error.message}`);
    });
  }

  copyRowValue(rowId: string, text: string, tapX: number, tapY: number): void {
    const feedback: CopyFeedback = new CopyFeedback();
    feedback.onCopied = (copiedId: string): void => {
      this.copiedRowId = copiedId;
    };
    feedback.triggerBurst = (burstX: number, burstY: number): void => {
      this.services.triggerBurst(burstX, burstY);
    };
    performCopy(this.getUIContext(), feedback, rowId, text, tapX, tapY);
  }

  @Builder
  InfoLine(lineLabel: string, lineValue: string) {
    Row() {
      Text(lineLabel)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary_color'))
      Blank()
      Text(lineValue.length > 0 ? lineValue : '-')
        .fontSize(13)
        .fontColor($r('app.color.text_primary_color'))
        .fontFamily('monospace')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: '60%' })
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      if (lineValue.length > 0) {
        this.copyRowValue(`info_${lineLabel}`, lineValue, -1, -1);
      }
    })
  }

  build() {
    if (this.funcPage === 7) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'IP 查询',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            SectionLabel({ labelText: '本机内网 IP' })
            Row() {
              Text(this.localIpText.length > 0 ? this.localIpText : '获取中…')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.primary_color'))
                .fontFamily('monospace')
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                .fontSize(16)
                .fontColor([$r('app.color.text_secondary_color')])
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                .onClick(() => {
                  this.tickHaptic();
                  this.localIpText = '';
                  this.refreshLocalIp();
                })
            }
            .width('100%')
            .height(48)
            .borderRadius(12)
            .backgroundColor($r('app.color.input_bg_color'))
            .padding({ left: 14, right: 14 })
            .margin({ top: 6 })
            SectionLabel({ labelText: '查询 IP 归属（留空查公网出口）' })
            TextInput({ placeholder: '例如 8.8.8.8', text: this.ipLookupText })
              .width('100%')
              .height(48)
              .fontSize(15)
              .fontColor(this.ipLookupError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
              .placeholderColor($r('app.color.text_secondary_color'))
              .caretColor($r('app.color.primary_color'))
              .backgroundColor($r('app.color.input_bg_color'))
              .borderRadius(12)
              .padding({ left: 14, right: 14 })
              .margin({ top: 6 })
              .onChange((text: string) => {
                this.handleIpLookupChange(text);
              })
            InputError({ errorText: this.ipLookupError })
            Button() {
              Row({ space: 8 }) {
                if (this.ipLooking) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.ipLooking ? '查询中…' : '查询')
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
              .enabled(!this.ipLooking)
              .onClick(() => {
                this.startIpLookup();
              })
            ErrorRowArea({ errorText: this.errorText })
            if (this.ipDisplayResults.length > 0) {
              ForEach(this.ipDisplayResults, (item: IpDisplayResult) => {
                Column() {
                  Text(item.title)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.primary_color'))
                    .width('100%')
                    .margin({ bottom: item.subtitle.length > 0 ? 2 : 4 })
                  if (item.subtitle.length > 0) {
                    Text(item.subtitle)
                      .fontSize(11)
                      .fontColor($r('app.color.text_secondary_color'))
                      .width('100%')
                      .margin({ bottom: 4 })
                  }
                  if (item.info !== null) {
                    this.InfoLine('IP 地址', item.info.query)
                    this.InfoLine('国家 / 地区', item.info.country)
                    this.InfoLine('省份', item.info.region)
                    this.InfoLine('城市', item.info.city)
                    this.InfoLine('运营商', item.ispText)
                    this.InfoLine('时区', item.timezoneText)
                  } else {
                    Text(`查询失败：${item.detailText}`)
                      .fontSize(12)
                      .fontColor($r('app.color.error_text_color'))
                      .width('100%')
                  }
                }
                .width('100%')
                .padding(12)
                .borderRadius(16)
                .backgroundColor($r('app.color.card_bg_color'))
                .border({ width: 1, color: $r('app.color.card_border_color') })
                .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
                .margin({ top: 12 })
                .alignItems(HorizontalAlign.Start)
              }, (item: IpDisplayResult, index: number) => `${index}_${item.title}`)
            }
            Text('归属数据来自 太平洋 whois / 百度 / ip-api.com / ipinfo.io，仅供参考')
              .fontSize(11)
              .fontColor($r('app.color.text_secondary_color'))
              .width('100%')
              .margin({ top: 10 })
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
