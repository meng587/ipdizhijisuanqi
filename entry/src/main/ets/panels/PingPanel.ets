import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { TcpPinger, PingResultItem } from '../model/TcpPing';
import {
  sanitizeHostText,
  sanitizeDigitsText,
  validateHostInput,
  validateCompleteHost,
  validatePortInput,
  validateCountInput
} from '../model/InputSanitizer';

@Component
export struct PingPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State pingHostText: string = '';
  @State pingPortText: string = '80';
  @State pingCountText: string = '4';
  @State pingRunning: boolean = false;
  @State pingItems: PingResultItem[] = [];
  @State pingDoneCount: number = 0;
  @State pingTotalCount: number = 0;
  @State pingOkCount: number = 0;
  @State pingAvgMs: number = 0;
  pingTotalMs: number = 0;
  @State pingHostError: string = '';
  @State pingPortError: string = '';
  @State pingCountError: string = '';
  @State errorText: string = '';
  tcpPinger: TcpPinger = new TcpPinger();

  aboutToAppear(): void {
    this.services.setCancelHandler(5, (): void => {
      this.tcpPinger.cancel();
    });
    this.services.openPingWith = (host: string, port: string, autoStart: boolean): void => {
      this.tickHaptic();
      this.tcpPinger.cancel();
      this.pingRunning = false;
      this.pingHostText = host;
      if (port.length > 0) {
        this.pingPortText = port;
      }
      this.pingHostError = '';
      this.pingPortError = '';
      this.pingCountError = '';
      this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
        this.funcPage = 5;
      });
      if (autoStart) {
        this.togglePing();
      }
    };
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    this.errorText = message;
  }

  formatHostPort(host: string, port: number): string {
    if (host.indexOf(':') >= 0) {
      return `[${host}]:${port}`;
    }
    return `${host}:${port}`;
  }

  copyPingResult(): void {
    const host: string = this.pingHostText.trim();
    const port: number = parseInt(this.pingPortText, 10);
    let text: string = `Ping ${this.formatHostPort(host, port)} x${this.pingCountText}\n`;
    for (let i: number = 0; i < this.pingItems.length; i++) {
      const item: PingResultItem = this.pingItems[i];
      text += `#${item.seq} ${item.latencyMs >= 0 ? `${item.latencyMs} ms` : '超时'}\n`;
    }
    const lossPercent: number = Math.round((this.pingDoneCount - this.pingOkCount) * 100 / this.pingDoneCount);
    text += `平均 ${this.pingAvgMs} ms，丢包率 ${lossPercent}%`;
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, 'ping_result', text, -1, -1);
  }

  openTelnetFromPing(): void {
    this.tcpPinger.cancel();
    this.pingRunning = false;
    this.services.openTelnetWith(this.pingHostText.trim(), this.pingPortText, true);
  }

  handlePingHostChange(text: string): void {
    const cleaned: string = sanitizeHostText(text);
    if (cleaned === this.pingHostText) {
      this.pingHostText = '';
    }
    this.pingHostText = cleaned;
    this.pingHostError = validateHostInput(cleaned);
  }

  handlePingPortChange(text: string): void {
    this.pingPortText = sanitizeDigitsText(text);
    this.pingPortError = validatePortInput(this.pingPortText);
  }

  handlePingCountChange(text: string): void {
    this.pingCountText = sanitizeDigitsText(text);
    this.pingCountError = validateCountInput(this.pingCountText, 10);
  }

  togglePing(): void {
    if (this.pingRunning) {
      this.tcpPinger.cancel();
      return;
    }
    const host: string = this.pingHostText.trim();
    const hostError: string = validateCompleteHost(host);
    if (hostError.length > 0) {
      this.pingHostError = hostError;
      return;
    }
    const port: number = parseInt(this.pingPortText, 10);
    if (isNaN(port) || port < 1 || port > 65535) {
      this.pingPortError = '端口范围 1-65535';
      return;
    }
    const count: number = parseInt(this.pingCountText, 10);
    if (isNaN(count) || count < 1 || count > 10) {
      this.pingCountError = '测试次数范围 1-10';
      return;
    }
    this.errorText = '';
    this.pingRunning = true;
    this.pingItems = [];
    this.pingDoneCount = 0;
    this.pingTotalCount = count;
    this.pingOkCount = 0;
    this.pingAvgMs = 0;
    this.pingTotalMs = 0;
    this.tcpPinger.ping(host, port, count, 2000,
      (item: PingResultItem): void => {
        this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
          this.pingItems.push(item);
        });
        this.pingDoneCount = item.seq;
        if (item.latencyMs >= 0) {
          this.pingOkCount++;
          this.pingTotalMs += item.latencyMs;
          this.pingAvgMs = Math.round(this.pingTotalMs / this.pingOkCount);
        }
      }
    ).then((): void => {
      this.pingRunning = false;
    }).catch((error: BusinessError): void => {
      this.pingRunning = false;
      this.setError(`测试失败：${error.message}`);
    });
  }

  build() {
    if (this.funcPage === 5) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'Ping 测试',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '主机地址' })
              TextInput({ placeholder: '例如 192.168.1.1 或 240e::1', text: this.pingHostText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.pingHostError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handlePingHostChange(text);
                })
              InputError({ errorText: this.pingHostError })
              Row({ space: 8 }) {
                Column() {
                  SectionLabel({ labelText: '端口' })
                  TextInput({ placeholder: '例如 80', text: this.pingPortText })
                    .width('100%')
                    .height(48)
                    .fontSize(15)
                    .fontColor(this.pingPortError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                    .placeholderColor($r('app.color.text_secondary_color'))
                    .caretColor($r('app.color.primary_color'))
                    .backgroundColor($r('app.color.input_bg_color'))
                    .borderRadius(12)
                    .padding({ left: 14, right: 14 })
                    .margin({ top: 6 })
                    .onChange((text: string) => {
                      this.handlePingPortChange(text);
                    })
                  InputError({ errorText: this.pingPortError })
                }
                .layoutWeight(1)
                Column() {
                  SectionLabel({ labelText: '次数（1-10）' })
                  TextInput({ placeholder: '例如 4', text: this.pingCountText })
                    .width('100%')
                    .height(48)
                    .fontSize(15)
                    .fontColor(this.pingCountError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                    .placeholderColor($r('app.color.text_secondary_color'))
                    .caretColor($r('app.color.primary_color'))
                    .backgroundColor($r('app.color.input_bg_color'))
                    .borderRadius(12)
                    .padding({ left: 14, right: 14 })
                    .margin({ top: 6 })
                    .onChange((text: string) => {
                      this.handlePingCountChange(text);
                    })
                  InputError({ errorText: this.pingCountError })
                }
                .layoutWeight(1)
              }
              .width('100%')
              .margin({ top: 2 })
              Button(this.pingRunning ? '停止测试' : '开始测试')
                .width('100%')
                .height(48)
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor(Color.White)
                .borderRadius(24)
                .linearGradient({
                  angle: 135,
                  colors: this.pingRunning
                    ? [['#47536B', 0], ['#252C3B', 1]]
                    : [[$r('app.color.gradient_start_color'), 0], [$r('app.color.gradient_end_color'), 1]]
                })
                .shadow({ radius: 12, color: $r('app.color.button_shadow_color'), offsetY: 6 })
                .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
                .margin({ top: 14 })
                .onClick(() => {
                  this.togglePing();
                })
              ErrorRowArea({ errorText: this.errorText })
              if (this.pingItems.length > 0) {
                Column() {
                  Row() {
                    Text(this.pingRunning ? '测试中…' : '测试完成')
                      .fontSize(13)
                      .fontColor($r('app.color.text_secondary_color'))
                    Blank()
                    Text(`成功 ${this.pingOkCount}/${this.pingTotalCount}`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor($r('app.color.primary_color'))
                  }
                  .width('100%')
                  ForEach(this.pingItems, (item: PingResultItem) => {
                    Row() {
                      Text(`#${item.seq}`)
                        .fontSize(12)
                        .fontColor($r('app.color.text_secondary_color'))
                        .fontFamily('monospace')
                        .width(36)
                      Text(item.latencyMs >= 0 ? `${item.latencyMs} ms` : '超时')
                        .fontSize(13)
                        .fontColor(item.latencyMs >= 0 ? '#34C759' : $r('app.color.error_text_color'))
                        .fontFamily('monospace')
                        .layoutWeight(1)
                      if (item.latencyMs >= 0 && this.pingAvgMs > 0) {
                        Text(item.latencyMs <= this.pingAvgMs ? '正常' : '偏慢')
                          .fontSize(11)
                          .fontColor($r('app.color.text_secondary_color'))
                      }
                    }
                    .width('100%')
                    .padding({ top: 6, bottom: 6 })
                    .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
                  }, (item: PingResultItem) => `${item.seq}_${item.latencyMs}`)
                  Row() {
                    Text(`平均延迟 ${this.pingAvgMs} ms`)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary_color'))
                    Blank()
                    Text(`丢包率 ${Math.round((this.pingDoneCount - this.pingOkCount) * 100 / this.pingDoneCount)}%`)
                      .fontSize(12)
                      .fontColor($r('app.color.text_secondary_color'))
                  }
                  .width('100%')
                  .margin({ top: 8 })
                  if (!this.pingRunning && this.pingOkCount > 0) {
                    Row({ space: 8 }) {
                      SymbolGlyph($r('sys.symbol.dot_radiowaves_left_and_right'))
                        .fontSize(15)
                        .fontColor([$r('app.color.primary_color')])
                      Text('用 Telnet 连接该主机')
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.primary_color'))
                    }
                    .width('100%')
                    .height(40)
                    .justifyContent(FlexAlign.Center)
                    .borderRadius(12)
                    .backgroundColor($r('app.color.input_bg_color'))
                    .margin({ top: 12 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                    .onClick(() => {
                      this.openTelnetFromPing();
                    })
                  }
                  if (!this.pingRunning && this.pingItems.length > 0) {
                    Row({ space: 8 }) {
                      SymbolGlyph($r('sys.symbol.text_clipboard'))
                        .fontSize(15)
                        .fontColor([$r('app.color.primary_color')])
                      Text('复制测试结果')
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor($r('app.color.primary_color'))
                    }
                    .width('100%')
                    .height(40)
                    .justifyContent(FlexAlign.Center)
                    .borderRadius(12)
                    .backgroundColor($r('app.color.input_bg_color'))
                    .margin({ top: 8 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                    .onClick(() => {
                      this.copyPingResult();
                    })
                  }
                }
                .width('100%')
                .padding(12)
                .borderRadius(16)
                .backgroundColor($r('app.color.card_bg_color'))
                .border({ width: 1, color: $r('app.color.card_border_color') })
                .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
                .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
                .margin({ top: 12 })
                .alignItems(HorizontalAlign.Start)
              }
              Column() {
                Text('说明')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary_color'))
                  .width('100%')
                Text('· 测试与目标主机指定端口建立 TCP 连接（三次握手）的往返时间，用于判断网络连通性与延迟')
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 8 })
                Text('· 系统未向三方应用开放 ICMP ping，传统 ping 无法实现，此为替代方案')
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 延迟参考：<50ms 优，50-150ms 良，150-300ms 一般，>300ms 较差')
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 超时可能原因：目标离线、端口未开放或被防火墙拦截')
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 每次结果后的「正常 / 偏慢」以本次平均延迟为基准判断')
                  .fontSize(11)
                  .fontColor($r('app.color.text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor($r('app.color.input_bg_color'))
              .margin({ top: 12 })
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
