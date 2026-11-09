import { curves } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { sanitizeDigitsText, sanitizeHexDigitsText, sanitizeHostText,
  validateHostInput, validateCompleteHost, validatePortInput } from '../model/InputSanitizer';
import { UdpTester, UdpResultInfo, buildHexPayload, utf8ToBytes } from '../model/UdpTester';

export class UdpLogItem {
  readonly timeText: string;
  readonly message: string;

  constructor(timeText: string, message: string) {
    this.timeText = timeText;
    this.message = message;
  }
}

@Component
export struct UdpPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State udpHostText: string = '';
  @State udpPortText: string = '';
  @State udpLocalPortText: string = '';
  @State udpEncodingIdx: number = 0;
  @State udpPayloadText: string = '';
  @State udpTimeoutText: string = '3000';
  @State udpRunning: boolean = false;
  @State udpResult: UdpResultInfo | null = null;
  @State udpLogItems: UdpLogItem[] = [];
  @State udpHostError: string = '';
  @State udpPortError: string = '';
  @State udpLocalPortError: string = '';
  @State errorText: string = '';
  private udpTester: UdpTester = new UdpTester();
  private udpCancelled: boolean = false;
  udpLogScroller: Scroller = new Scroller();
  udpEncodingLabels: string[] = ['Hex 编码', 'UTF-8 文本'];

  aboutToAppear(): void {
    this.services.setCancelHandler(11, (): void => {
      this.cancelUdp();
    });
  }

  aboutToDisappear(): void {
    this.cancelUdp();
  }

  cancelUdp(): void {
    this.udpCancelled = true;
    this.udpTester.cancel();
    this.udpRunning = false;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    this.errorText = message;
  }

  nowTimeText(): string {
    const d: Date = new Date();
    const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
    return `${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
  }

  addLog(message: string): void {
    const item: UdpLogItem = new UdpLogItem(this.nowTimeText(), message);
    const newList: UdpLogItem[] = this.udpLogItems.slice(0);
    newList.push(item);
    this.udpLogItems = newList;
  }

  clearLog(): void {
    this.tickHaptic();
    this.udpLogItems = [];
    this.udpResult = null;
  }

  copyText(rowId: string, text: string): void {
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, rowId, text, -1, -1);
  }

  copyUdpHex(): void {
    const result: UdpResultInfo | null = this.udpResult;
    if (result === null) {
      return;
    }
    this.copyText('udp_hex', result.replyHex);
  }

  copyUdpText(): void {
    const result: UdpResultInfo | null = this.udpResult;
    if (result === null) {
      return;
    }
    this.copyText('udp_text', result.replyText);
  }

  handleHostChange(text: string): void {
    this.udpHostText = sanitizeHostText(text);
    this.udpHostError = validateHostInput(this.udpHostText);
  }

  handlePortChange(text: string): void {
    this.udpPortText = sanitizeDigitsText(text);
    this.udpPortError = validatePortInput(this.udpPortText);
  }

  handleLocalPortChange(text: string): void {
    this.udpLocalPortText = sanitizeDigitsText(text);
    this.udpLocalPortError = this.udpLocalPortText.length > 0
      ? validatePortInput(this.udpLocalPortText) : '';
  }

  handlePayloadChange(text: string): void {
    this.udpPayloadText = this.udpEncodingIdx === 0 ? sanitizeHexDigitsText(text) : text;
  }

  setEncoding(idx: number): void {
    if (this.udpEncodingIdx === idx) {
      return;
    }
    this.tickHaptic();
    this.udpEncodingIdx = idx;
    if (idx === 0) {
      this.udpPayloadText = sanitizeHexDigitsText(this.udpPayloadText);
    }
  }

  clearSendErrors(): void {
    this.udpHostError = '';
    this.udpPortError = '';
    this.udpLocalPortError = '';
    this.errorText = '';
  }

  sendUdp(): void {
    if (this.udpRunning) {
      return;
    }
    this.clearSendErrors();
    const host: string = this.udpHostText.trim();
    const hostError: string = validateCompleteHost(host);
    if (hostError.length > 0) {
      this.udpHostError = hostError;
      return;
    }
    let port: number = parseInt(this.udpPortText, 10);
    if (isNaN(port) || port < 1 || port > 65535) {
      this.udpPortError = '端口范围 1-65535';
      return;
    }
    let localPort: number = 0;
    if (this.udpLocalPortText.length > 0) {
      localPort = parseInt(this.udpLocalPortText, 10);
      if (isNaN(localPort) || localPort < 1 || localPort > 65535) {
        this.udpLocalPortError = '本地端口范围 1-65535';
        return;
      }
    }
    let payload: Uint8Array | null = null;
    if (this.udpEncodingIdx === 0) {
      payload = buildHexPayload(this.udpPayloadText);
      if (payload === null) {
        this.setError('Hex 载荷无效：需为偶数个十六进制字符');
        return;
      }
    } else {
      if (this.udpPayloadText.length === 0) {
        this.setError('请输入发送内容');
        return;
      }
      payload = utf8ToBytes(this.udpPayloadText);
    }
    let timeoutMs: number = parseInt(this.udpTimeoutText, 10);
    if (isNaN(timeoutMs) || timeoutMs < 500) {
      timeoutMs = 500;
    }
    if (timeoutMs > 30000) {
      timeoutMs = 30000;
    }
    this.udpCancelled = false;
    this.udpRunning = true;
    this.udpResult = null;
    this.addLog(`→ 已发送 ${payload.length} 字节至 ${host}:${port}`);
    const payloadBytes: Uint8Array = payload;
    this.udpTester.sendAndReceive(host, port, payloadBytes, timeoutMs, localPort)
      .then((result: UdpResultInfo): void => {
        this.udpRunning = false;
        if (this.udpCancelled) {
          return;
        }
        this.udpResult = result;
        this.addLog(`← 收到 ${result.replyLength} 字节 来自 ${result.remoteAddress}:${result.remotePort}（${result.elapsedMs}ms）`);
      })
      .catch((error: BusinessError): void => {
        this.udpRunning = false;
        if (this.udpCancelled) {
          return;
        }
        this.addLog(`✗ ${error.message}`);
        this.setError(error.message);
      });
  }

  @Builder
  EncodingChip(chipLabel: string, chipIdx: number) {
    Text(chipLabel)
      .fontSize(13)
      .fontWeight(this.udpEncodingIdx === chipIdx ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.udpEncodingIdx === chipIdx ? Color.White : $r('app.color.text_secondary_color'))
      .layoutWeight(1)
      .height(34)
      .textAlign(TextAlign.Center)
      .borderRadius(9)
      .backgroundColor(this.udpEncodingIdx === chipIdx
        ? $r('app.color.primary_color')
        : $r('app.color.input_bg_color'))
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        this.setEncoding(chipIdx);
      })
  }

  build() {
    if (this.funcPage === 11) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'UDP 测试',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '目标主机' })
              TextInput({ placeholder: '例如 192.168.1.1 或 240e:e9a:100::35', text: this.udpHostText })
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
                  this.handleHostChange(text);
                })
              InputError({ errorText: this.udpHostError })
              SectionLabel({ labelText: '目标端口' })
              TextInput({ placeholder: '例如 53', text: this.udpPortText })
                .type(InputType.Number)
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
                  this.handlePortChange(text);
                })
              InputError({ errorText: this.udpPortError })
              SectionLabel({ labelText: '本地端口（留空自动分配）' })
              TextInput({ placeholder: '例如 5353', text: this.udpLocalPortText })
                .type(InputType.Number)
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
                  this.handleLocalPortChange(text);
                })
              InputError({ errorText: this.udpLocalPortError })
              SectionLabel({ labelText: '载荷编码' })
              Row({ space: 8 }) {
                this.EncodingChip('Hex 编码', 0)
                this.EncodingChip('UTF-8 文本', 1)
              }
              .width('100%')
              .margin({ top: 6 })
              SectionLabel({ labelText: '发送内容' })
              TextArea({ placeholder: this.udpEncodingIdx === 0 ? '例如 00010203FF' : '例如 hello',
                text: this.udpPayloadText })
                .width('100%')
                .height(72)
                .fontSize(13)
                .fontFamily(this.udpEncodingIdx === 0 ? 'monospace' : 'default')
                .fontColor($r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handlePayloadChange(text);
                })
              SectionLabel({ labelText: '超时（500-30000 毫秒）' })
              TextInput({ placeholder: '例如 3000', text: this.udpTimeoutText })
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
                  this.udpTimeoutText = sanitizeDigitsText(text);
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
                if (this.udpRunning) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.udpRunning ? '等待回包…' : '发送 UDP 报文')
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
              .enabled(!this.udpRunning)
              .onClick(() => {
                this.sendUdp();
              })
            ErrorRowArea({ errorText: this.errorText })

            if (this.udpLogItems.length > 0 || this.udpResult !== null) {
              Column() {
                Row() {
                  Text('收发日志')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary_color'))
                  Blank()
                  Text('清空')
                    .fontSize(13)
                    .fontColor($r('app.color.text_secondary_color'))
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
                    .onClick(() => {
                      this.clearLog();
                    })
                }
                .width('100%')
                if (this.udpLogItems.length > 0) {
                  Scroll(this.udpLogScroller) {
                    Column() {
                      ForEach(this.udpLogItems, (item: UdpLogItem) => {
                        Text(`[${item.timeText}] ${item.message}`)
                          .fontSize(12)
                          .fontFamily('monospace')
                          .fontColor(item.message.startsWith('✗')
                            ? $r('app.color.error_text_color')
                            : $r('app.color.text_secondary_color'))
                          .width('100%')
                          .margin({ top: 4 })
                      }, (item: UdpLogItem, index: number) => `${index}_${item.timeText}_${item.message}`)
                    }
                    .width('100%')
                  }
                  .width('100%')
                  .constraintSize({ maxHeight: 132 })
                  .padding(10)
                  .borderRadius(12)
                  .backgroundColor('#1C1C1E')
                  .scrollBar(BarState.Auto)
                  .edgeEffect(EdgeEffect.Spring)
                  .align(Alignment.Top)
                  .margin({ top: 8 })
                }
                if (this.udpResult !== null) {
                  Row() {
                    Text('回包结果')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.text_primary_color'))
                    Blank()
                    Text(`耗时 ${this.udpResult.elapsedMs} ms`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.primary_color'))
                  }
                  .width('100%')
                  .margin({ top: 10 })
                  Row() {
                    Text('来源')
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary_color'))
                    Text(`${this.udpResult.remoteAddress}:${this.udpResult.remotePort}`)
                      .fontSize(12)
                      .fontFamily('monospace')
                      .fontColor($r('app.color.text_primary_color'))
                      .margin({ left: 8 })
                    Blank()
                    Text(`${this.udpResult.replyLength} 字节`)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary_color'))
                  }
                  .width('100%')
                  .margin({ top: 6 })
                  SectionLabel({ labelText: 'Hex 内容' })
                  Text(this.udpResult.replyHex)
                    .fontSize(12)
                    .fontFamily('monospace')
                    .fontColor($r('app.color.text_primary_color'))
                    .width('100%')
                    .padding(10)
                    .borderRadius(12)
                    .backgroundColor('#1C1C1E')
                    .margin({ top: 6 })
                    .onClick(() => {
                      this.copyUdpHex();
                    })
                  SectionLabel({ labelText: '文本内容' })
                  Text(this.udpResult.replyText.length > 0 ? this.udpResult.replyText : '（无可解码文本）')
                    .fontSize(12)
                    .fontFamily('monospace')
                    .fontColor($r('app.color.text_primary_color'))
                    .width('100%')
                    .padding(10)
                    .borderRadius(12)
                    .backgroundColor('#1C1C1E')
                    .margin({ top: 6 })
                    .onClick(() => {
                      this.copyUdpText();
                    })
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
