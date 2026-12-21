import { appColor } from '../theme/ThemeManager';
import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { EmbeddedActionSheet } from '../ui/components/EmbeddedActionSheet';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic, successHaptic as doSuccessHaptic } from '../ui/HapticsUtil';
import { DnsResult, resolveDomain } from '../model/DnsResolver';
import { sanitizeDomainText, validateDomainInput, validateCompleteDomain } from '../model/InputSanitizer';

interface DnsAddrListOptions {
  listTitle: string;
  addrList: string[];
}

@Component
export struct DnsPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State dnsHostText: string = '';
  @State dnsHostError: string = '';
  @State dnsResolving: boolean = false;
  @State dnsIpv4List: string[] = [];
  @State dnsIpv6List: string[] = [];
  @State dnsActionAddress: string = '';
  @State dnsActionVisible: boolean = false;
  @State dnsEmbedVisible: boolean = false;
  @State errorText: string = '';
  @State shakeOffset: number = 0;
  @State copiedRowId: string = '';

  onFuncPageChange(): void {
    if (this.funcPage !== 2) {
      this.dnsActionVisible = false;
      this.dnsEmbedVisible = false;
    }
  }

  openDnsAction(address: string): void {
    doTickHaptic();
    this.dnsActionAddress = address;
    if (this.panelEmbed) {
      this.dnsEmbedVisible = true;
    } else {
      this.dnsActionVisible = true;
    }
  }

  closeDnsAction(): void {
    this.dnsActionVisible = false;
    this.dnsEmbedVisible = false;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  successHaptic(): void {
    doSuccessHaptic();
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

  handleDnsHostChange(text: string): void {
    const cleaned: string = sanitizeDomainText(text);
    if (cleaned === this.dnsHostText) {
      this.dnsHostText = '';
    }
    this.dnsHostText = cleaned;
    this.dnsHostError = validateDomainInput(cleaned);
  }

  startDnsResolve(): void {
    if (this.dnsResolving) {
      return;
    }
    let host: string = this.dnsHostText.trim();
    if (host.endsWith('.')) {
      host = host.substring(0, host.length - 1);
    }
    const domainError: string = validateCompleteDomain(host);
    if (domainError.length > 0) {
      this.dnsHostError = domainError;
      return;
    }
    this.errorText = '';
    this.dnsIpv4List = [];
    this.dnsIpv6List = [];
    this.dnsResolving = true;
    resolveDomain(host).then((result: DnsResult): void => {
      this.dnsResolving = false;
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
        this.dnsIpv4List = result.ipv4List;
        this.dnsIpv6List = result.ipv6List;
      });
      if (result.ipv4List.length === 0 && result.ipv6List.length === 0) {
        this.setError('解析失败：未获取到任何 IP 地址');
      } else {
        this.successHaptic();
      }
    }).catch((error: BusinessError): void => {
      this.dnsResolving = false;
      this.setError(`解析失败：${error.message}`);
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

  openScanFromDns(address: string): void {
    this.services.openScanWith(address);
  }

  openTelnetFromDns(address: string): void {
    this.services.openTelnetWith(address, '', false);
  }

  openPingFromDns(address: string): void {
    this.services.openPingWith(address, '', false);
  }

  @Builder
  DnsAddrList(options: DnsAddrListOptions) {
    Column() {
      Text(options.listTitle)
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_secondary_color'))
        .width('100%')
        .margin({ top: 6 })
      ForEach(options.addrList, (addr: string) => {
        Row() {
          Text(addr)
            .fontSize(13)
            .fontColor(appColor('text_primary_color'))
            .fontFamily('monospace')
            .layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_right'))
            .fontSize(12)
            .fontColor([appColor('text_secondary_color')])
        }
        .width('100%')
        .padding({ top: 8, bottom: 8, left: 12, right: 12 })
        .borderRadius(10)
        .backgroundColor(appColor('input_bg_color'))
        .margin({ top: 6 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
        .onClick(() => {
          this.openDnsAction(addr);
        })
        .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
      }, (addr: string) => addr)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  DnsActionSheetBuilder() {
    Column({ space: 10 }) {
      Column({ space: 3 }) {
        Text(`${this.dnsActionAddress} · 选择操作`)
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(appColor('text_primary_color'))
        Text('选择要跳转的功能或复制连接信息')
          .fontSize(12)
          .fontColor(appColor('text_secondary_color'))
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .margin({ bottom: 2 })
      Row({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.magnifyingglass'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('端口扫描')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('扫描该主机的常用端口')
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(12)
          .fontColor([appColor('text_secondary_color')])
      }
      .width('100%')
      .height(62)
      .borderRadius(16)
      .backgroundColor(appColor('card_bg_color'))
      .border({ width: 1, color: appColor('card_border_color') })
      .shadow({ radius: 8, color: appColor('card_shadow_color'), offsetY: 2 })
      .padding({ left: 14, right: 14 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
      .onClick(() => {
        const address: string = this.dnsActionAddress;
        this.closeDnsAction();
        setTimeout(() => {
          this.openScanFromDns(address);
        }, 250);
      })
      Row({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.dot_radiowaves_left_and_right'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('Telnet 连接')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('连接该主机指定端口收发数据')
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(12)
          .fontColor([appColor('text_secondary_color')])
      }
      .width('100%')
      .height(62)
      .borderRadius(16)
      .backgroundColor(appColor('card_bg_color'))
      .border({ width: 1, color: appColor('card_border_color') })
      .shadow({ radius: 8, color: appColor('card_shadow_color'), offsetY: 2 })
      .padding({ left: 14, right: 14 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
      .onClick(() => {
        const address: string = this.dnsActionAddress;
        this.closeDnsAction();
        setTimeout(() => {
          this.openTelnetFromDns(address);
        }, 250);
      })
      Row({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.dot_radiowaves'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('Ping 延迟测试')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('测试该主机指定端口的连接延迟')
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(12)
          .fontColor([appColor('text_secondary_color')])
      }
      .width('100%')
      .height(62)
      .borderRadius(16)
      .backgroundColor(appColor('card_bg_color'))
      .border({ width: 1, color: appColor('card_border_color') })
      .shadow({ radius: 8, color: appColor('card_shadow_color'), offsetY: 2 })
      .padding({ left: 14, right: 14 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
      .onClick(() => {
        const address: string = this.dnsActionAddress;
        this.closeDnsAction();
        setTimeout(() => {
          this.openPingFromDns(address);
        }, 250);
      })
      Row({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.text_clipboard'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('复制 IP 地址')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('复制该地址到剪贴板')
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.chevron_right'))
          .fontSize(12)
          .fontColor([appColor('text_secondary_color')])
      }
      .width('100%')
      .height(62)
      .borderRadius(16)
      .backgroundColor(appColor('card_bg_color'))
      .border({ width: 1, color: appColor('card_border_color') })
      .shadow({ radius: 8, color: appColor('card_shadow_color'), offsetY: 2 })
      .padding({ left: 14, right: 14 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
      .onClick(() => {
        const address: string = this.dnsActionAddress;
        this.closeDnsAction();
        this.copyRowValue(`dns_${address}`, address, -1, -1);
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 24, bottom: 30 })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.funcPage === 2) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '域名解析',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            SectionLabel({ labelText: '域名' })
            TextInput({ placeholder: '例如 www.example.com', text: this.dnsHostText })
              .width('100%')
              .height(48)
              .fontSize(15)
              .fontColor(this.dnsHostError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
              .placeholderColor(appColor('text_secondary_color'))
              .caretColor(appColor('primary_color'))
              .backgroundColor(appColor('input_bg_color'))
              .borderRadius(12)
              .padding({ left: 14, right: 14 })
              .margin({ top: 6 })
              .onChange((text: string) => {
                this.handleDnsHostChange(text);
              })
            InputError({ errorText: this.dnsHostError })
            Button() {
              Row({ space: 8 }) {
                if (this.dnsResolving) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.dnsResolving ? '解析中…' : '解析')
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
              }
            }
              .width('100%')
              .height(48)
              .borderRadius(24)
              .linearGradient({ angle: 135, colors: [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]] })
              .shadow({ radius: 12, color: appColor('button_shadow_color'), offsetY: 6 })
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
              .margin({ top: 14 })
              .enabled(!this.dnsResolving)
              .onClick(() => {
                this.startDnsResolve();
              })
            ErrorRowArea({ errorText: this.errorText })
            if (this.dnsIpv4List.length > 0 || this.dnsIpv6List.length > 0) {
              Column() {
                Row() {
                  Text(this.dnsResolving ? '解析中…' : '解析结果')
                    .fontSize(13)
                    .fontColor(appColor('text_secondary_color'))
                  Blank()
                  Text(`IPv4 ${this.dnsIpv4List.length} 条 · IPv6 ${this.dnsIpv6List.length} 条`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(appColor('primary_color'))
                }
                .width('100%')
                if (this.dnsIpv4List.length > 0) {
                  this.DnsAddrList({ listTitle: 'A 记录（IPv4）', addrList: this.dnsIpv4List })
                }
                if (this.dnsIpv6List.length > 0) {
                  this.DnsAddrList({ listTitle: 'AAAA 记录（IPv6）', addrList: this.dnsIpv6List })
                }
                Text('点击解析出的 IP 地址可选择 端口扫描 / Telnet / Ping')
                  .fontSize(11)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .margin({ top: 10 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor(appColor('card_bg_color'))
              .border({ width: 1, color: appColor('card_border_color') })
              .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
              .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
              .margin({ top: 12 })
              .bindSheet($$this.dnsActionVisible, this.DnsActionSheetBuilder(), {
                detents: [SheetSize.FIT_CONTENT],
                backgroundColor: appColor('page_bg_color'),
                maskColor: '#66000000',
                showClose: false,
                dragBar: true
              })
            }
            Column() {
              Text('说明')
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(appColor('text_primary_color'))
                .width('100%')
              Text('· 通过系统默认网络（含 VPN）的 DNS 服务器解析域名')
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .width('100%')
                .lineHeight(17)
                .margin({ top: 8 })
              Text('· 同时返回 A（IPv4）与 AAAA（IPv6）记录，网站常有多条解析结果')
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .width('100%')
                .lineHeight(17)
                .margin({ top: 4 })
              Text('· 域名不存在、DNS 被劫持或网络异常时解析会失败')
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .width('100%')
                .lineHeight(17)
                .margin({ top: 4 })
              Text('· 点击解析出的 IP 地址（IPv4 / IPv6）可直接发起 端口扫描 / Telnet / Ping')
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .width('100%')
                .lineHeight(17)
                .margin({ top: 4 })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor(appColor('input_bg_color'))
            .margin({ top: 12 })
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
        }

        EmbeddedActionSheet({
          sheetVisible: this.panelEmbed && this.dnsEmbedVisible,
          onClose: (): void => {
            this.closeDnsAction();
          }
        }) {
          this.DnsActionSheetBuilder()
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
