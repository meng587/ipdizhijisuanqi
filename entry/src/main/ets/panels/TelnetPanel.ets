import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { TelnetClient } from '../model/TelnetClient';
import {
  sanitizeHostText,
  sanitizeDigitsText,
  validateHostInput,
  validateCompleteHost,
  validatePortInput
} from '../model/InputSanitizer';

@Component
export struct TelnetPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State telnetHostText: string = '';
  @State telnetPortText: string = '23';
  @State telnetConnected: boolean = false;
  @State telnetConnecting: boolean = false;
  @State telnetLogText: string = '';
  @State telnetSendText: string = '';
  @State telnetHostError: string = '';
  @State telnetPortError: string = '';
  @State errorText: string = '';
  telnetClient: TelnetClient = new TelnetClient();
  telnetScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.services.setCancelHandler(4, (): void => {
      this.disconnectTelnet();
    });
    this.services.openTelnetWith = (host: string, port: string, autoConnect: boolean): void => {
      this.tickHaptic();
      this.disconnectTelnet();
      this.telnetHostText = host;
      if (port.length > 0) {
        this.telnetPortText = port;
      }
      this.telnetHostError = '';
      this.telnetPortError = '';
      this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
        this.funcPage = 4;
      });
      if (autoConnect) {
        this.toggleTelnetConnection();
      }
    };
  }

  aboutToDisappear(): void {
    this.telnetClient.disconnect();
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    this.errorText = message;
  }

  appendTelnetLog(text: string): void {
    let merged: string = this.telnetLogText + text;
    if (merged.length > 16384) {
      merged = merged.substring(merged.length - 16384);
    }
    this.telnetLogText = merged;
    setTimeout(() => {
      this.telnetScroller.scrollEdge(Edge.Bottom);
    }, 80);
  }

  handleTelnetHostChange(text: string): void {
    const cleaned: string = sanitizeHostText(text);
    if (cleaned === this.telnetHostText) {
      this.telnetHostText = '';
    }
    this.telnetHostText = cleaned;
    this.telnetHostError = validateHostInput(cleaned);
  }

  handleTelnetPortChange(text: string): void {
    this.telnetPortText = sanitizeDigitsText(text);
    this.telnetPortError = validatePortInput(this.telnetPortText);
  }

  handleTelnetSendChange(text: string): void {
    this.telnetSendText = text;
  }

  toggleTelnetConnection(): void {
    if (this.telnetConnected || this.telnetConnecting) {
      this.disconnectTelnet();
      return;
    }
    const host: string = this.telnetHostText.trim();
    const hostError: string = validateCompleteHost(host);
    if (hostError.length > 0) {
      this.telnetHostError = hostError;
      return;
    }
    const port: number = parseInt(this.telnetPortText, 10);
    if (isNaN(port) || port < 1 || port > 65535) {
      this.telnetPortError = '端口范围 1-65535';
      return;
    }
    this.errorText = '';
    this.telnetConnecting = true;
    this.appendTelnetLog(`[正在连接 ${host}:${port}…]\n`);
    this.telnetClient.setCallbacks(
      (text: string): void => {
        this.appendTelnetLog(text);
      },
      (reason: string): void => {
        this.telnetConnected = false;
        this.telnetConnecting = false;
        this.appendTelnetLog(`\n[${reason}]\n`);
      }
    );
    this.telnetClient.connect(host, port, 5000).then((): void => {
      this.telnetConnecting = false;
      this.telnetConnected = true;
      this.appendTelnetLog(`[已连接 ${host}:${port}]\n`);
    }).catch((error: BusinessError): void => {
      this.telnetConnecting = false;
      this.setError(`连接失败：${error.message}`);
      this.appendTelnetLog(`[连接失败：${error.message}]\n`);
    });
  }

  disconnectTelnet(): void {
    if (this.telnetConnected) {
      this.appendTelnetLog('[已断开]\n');
    }
    this.telnetClient.disconnect();
    this.telnetConnected = false;
    this.telnetConnecting = false;
  }

  sendTelnetCommand(): void {
    const text: string = this.telnetSendText;
    if (text.length === 0) {
      return;
    }
    if (!this.telnetConnected) {
      this.setError('请先建立连接');
      return;
    }
    this.setError('');
    this.telnetClient.send(`${text}\n`).then((): void => {
      this.appendTelnetLog(`> ${text}\n`);
      this.telnetSendText = '';
    }).catch((error: BusinessError): void => {
      this.setError(`发送失败：${error.message}`);
    });
  }

  openPingFromTelnet(): void {
    this.services.openPingWith(this.telnetHostText.trim(), this.telnetPortText, true);
  }

  build() {
    if (this.funcPage === 4) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'Telnet',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '主机地址' })
              TextInput({ placeholder: '例如 192.168.1.1 或 240e::1', text: this.telnetHostText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.telnetHostError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleTelnetHostChange(text);
                })
              InputError({ errorText: this.telnetHostError })
              SectionLabel({ labelText: '端口（1-65535）' })
              TextInput({ placeholder: '例如 23', text: this.telnetPortText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.telnetPortError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleTelnetPortChange(text);
                })
              InputError({ errorText: this.telnetPortError })
              Button() {
                Row({ space: 8 }) {
                  if (this.telnetConnecting) {
                    LoadingProgress()
                      .width(18)
                      .height(18)
                      .color(Color.White)
                  }
                  Text(this.telnetConnected ? '断开连接' : (this.telnetConnecting ? '连接中…' : '连接'))
                    .fontSize(16)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Color.White)
                }
              }
                .width('100%')
                .height(48)
                .borderRadius(24)
                .linearGradient({
                  angle: 135,
                  colors: this.telnetConnected
                    ? [['#47536B', 0], ['#252C3B', 1]]
                    : [[$r('app.color.gradient_start_color'), 0], [$r('app.color.gradient_end_color'), 1]]
                })
                .shadow({ radius: 12, color: $r('app.color.button_shadow_color'), offsetY: 6 })
                .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
                .margin({ top: 14 })
                .enabled(!this.telnetConnecting)
                .onClick(() => {
                  this.toggleTelnetConnection();
                })
              ErrorRowArea({ errorText: this.errorText })
              Column() {
                Scroll(this.telnetScroller) {
                  Text(this.telnetLogText.length > 0 ? this.telnetLogText : '连接后此处显示交互数据')
                    .fontSize(12)
                    .fontFamily('monospace')
                    .fontColor(this.telnetLogText.length > 0 ? '#7EE787' : '#7A7A7E')
                    .width('100%')
                    .textAlign(TextAlign.Start)
                }
                .width('100%')
                .layoutWeight(1)
                .scrollBar(BarState.Auto)
                .edgeEffect(EdgeEffect.Spring)
                .align(Alignment.Top)
              }
              .width('100%')
              .height(260)
              .padding(12)
              .borderRadius(12)
              .backgroundColor('#1C1C1E')
              .margin({ top: 14 })
              if (this.telnetConnected) {
                Row({ space: 8 }) {
                  TextInput({ placeholder: '输入要发送的内容', text: this.telnetSendText })
                    .layoutWeight(1)
                    .height(48)
                    .fontSize(15)
                    .fontColor($r('app.color.text_primary_color'))
                    .placeholderColor($r('app.color.text_secondary_color'))
                    .caretColor($r('app.color.primary_color'))
                    .backgroundColor($r('app.color.input_bg_color'))
                    .borderRadius(12)
                    .padding({ left: 14, right: 14 })
                    .onChange((text: string) => {
                      this.handleTelnetSendChange(text);
                    })
                    .onSubmit(() => {
                      this.sendTelnetCommand();
                    })
                  Button('发送')
                    .width(72)
                    .height(48)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Color.White)
                    .borderRadius(24)
                    .backgroundColor($r('app.color.primary_color'))
                    .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
                    .onClick(() => {
                      this.sendTelnetCommand();
                    })
                }
                .width('100%')
                .margin({ top: 12 })
              }
              Text('仅支持 IP 直连，数据以 UTF-8 文本显示')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary_color'))
                .width('100%')
                .margin({ top: 10 })
              Row({ space: 8 }) {
                SymbolGlyph($r('sys.symbol.dot_radiowaves'))
                  .fontSize(15)
                  .fontColor([$r('app.color.primary_color')])
                Text('Ping 检测连通性')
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
                this.openPingFromTelnet();
              })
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
