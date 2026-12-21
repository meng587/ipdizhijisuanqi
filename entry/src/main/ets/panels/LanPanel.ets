import { appColor } from '../theme/ThemeManager';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { EmbeddedActionSheet } from '../ui/components/EmbeddedActionSheet';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { LanScanner, LanHostResult, LanSubnetInfo, getLocalSubnet } from '../model/LanScanner';
import { parseIpToBytes, ipBytesToInt, intToIpText, prefixToMaskInt } from '../model/Ipv4Subnet';

@Component
export struct LanPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State lanSubnetText: string = '';
  @State lanDetecting: boolean = false;
  @State lanCidrText: string = '';
  @State lanCidrError: string = '';
  @State lanRunning: boolean = false;
  @State lanDoneCount: number = 0;
  @State lanTotalCount: number = 0;
  @State lanHosts: LanHostResult[] = [];
  @State lanActionVisible: boolean = false;
  @State lanSheetVisible: boolean = false;
  @State lanActionIp: string = '';
  @State lanActionPort: number = 0;
  private lanScanner: LanScanner = new LanScanner();

  onFuncPageChange(): void {
    if (this.funcPage !== 8) {
      this.lanActionVisible = false;
      this.lanSheetVisible = false;
    }
  }

  aboutToAppear(): void {
    this.services.setOpenHandler(8, (): void => {
      if (this.lanCidrText.length === 0) {
        this.refreshLanSubnet();
      }
    });
    this.services.setCancelHandler(8, (): void => {
      this.lanScanner.cancel();
      this.lanRunning = false;
    });
  }

  aboutToDisappear(): void {
    this.lanScanner.cancel();
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  copyRowValue(rowId: string, text: string, tapX: number, tapY: number): void {
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, rowId, text, tapX, tapY);
  }

  refreshLanSubnet(): void {
    if (this.lanDetecting) {
      return;
    }
    this.lanDetecting = true;
    getLocalSubnet().then((info: LanSubnetInfo): void => {
      let prefix: number = info.prefix;
      if (prefix < 24) {
        prefix = 24;
      }
      if (prefix > 30) {
        prefix = 30;
      }
      const bytes: number[] = parseIpToBytes(info.ip);
      if (bytes.length !== 4) {
        this.lanDetecting = false;
        return;
      }
      const networkInt: number = (ipBytesToInt(bytes) & prefixToMaskInt(prefix)) >>> 0;
      this.lanSubnetText = `${intToIpText(networkInt)}/${prefix}`;
      this.lanCidrText = this.lanSubnetText;
      this.lanDetecting = false;
    }).catch((): void => {
      this.lanDetecting = false;
    });
  }

  handleLanCidrChange(text: string): void {
    const cleaned: string = text.replace(/[^0-9./]/g, '');
    if (cleaned === this.lanCidrText) {
      this.lanCidrText = '';
    }
    this.lanCidrText = cleaned;
    this.lanCidrError = '';
  }

  toggleLanScan(): void {
    if (this.lanRunning) {
      this.lanScanner.cancel();
      this.lanRunning = false;
      return;
    }
    const cidr: string = this.lanCidrText.trim();
    const parts: string[] = cidr.split('/');
    if (parts.length !== 2) {
      this.lanCidrError = '请输入 CIDR 网段，如 192.168.1.0/24';
      return;
    }
    const bytes: number[] = parseIpToBytes(parts[0]);
    if (bytes.length !== 4) {
      this.lanCidrError = '网络地址格式不正确';
      return;
    }
    const prefix: number = parseInt(parts[1], 10);
    if (isNaN(prefix) || prefix < 24 || prefix > 30) {
      this.lanCidrError = '前缀长度仅支持 24 - 30';
      return;
    }
    const maskInt: number = prefixToMaskInt(prefix);
    const networkInt: number = (ipBytesToInt(bytes) & maskInt) >>> 0;
    const total: number = Math.pow(2, 32 - prefix) - 2;
    this.lanCidrError = '';
    this.lanDoneCount = 0;
    this.lanRunning = true;
    this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
      this.lanHosts = [];
      this.lanTotalCount = total;
    });
    const startInt: number = networkInt + 1;
    const endInt: number = networkInt + total;
    this.lanScanner.scan(startInt, endInt, 500, 24,
      (doneCount: number, totalCount: number): void => {
        this.lanDoneCount = doneCount;
      },
      (host: LanHostResult): void => {
        this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
          const newList: LanHostResult[] = this.lanHosts.slice(0);
          newList.push(host);
          this.lanHosts = newList;
        });
      }).then((): void => {
        this.lanRunning = false;
      });
  }

  openScanFromLan(ip: string): void {
    this.services.openScanWith(ip);
  }

  openTelnetFromLan(ip: string, port: number): void {
    this.services.openTelnetWith(ip, port.toString(), false);
  }

  openPingFromLan(ip: string, port: number): void {
    this.services.openPingWith(ip, port.toString(), false);
  }

  openAddWolFromLan(ip: string): void {
    this.services.openWolAddWith(ip, '');
  }

  @Builder
  LanActionSheetBuilder() {
    Column({ space: 10 }) {
      Column({ space: 3 }) {
        Text(`${this.lanActionIp} · 选择操作`)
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
          Text('扫描该设备的常用端口')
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
        const ip: string = this.lanActionIp;
        this.lanActionVisible = false;
        this.lanSheetVisible = false;
        setTimeout(() => {
          this.openScanFromLan(ip);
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
          Text('连接该设备端口收发数据')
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
        const ip: string = this.lanActionIp;
        const port: number = this.lanActionPort;
        this.lanActionVisible = false;
        this.lanSheetVisible = false;
        setTimeout(() => {
          this.openTelnetFromLan(ip, port);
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
          Text('测试该设备端口的连接延迟')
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
        const ip: string = this.lanActionIp;
        const port: number = this.lanActionPort;
        this.lanActionVisible = false;
        this.lanSheetVisible = false;
        setTimeout(() => {
          this.openPingFromLan(ip, port);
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
          Text('复制该设备地址到剪贴板')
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
        const ip: string = this.lanActionIp;
        this.lanActionVisible = false;
        this.lanSheetVisible = false;
        this.copyRowValue(`lan_${ip}`, ip, -1, -1);
      })
      Row({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.power'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('添加为 WoL 设备')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('以该设备 IP 预填唤醒设备表单')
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
        const ip: string = this.lanActionIp;
        this.lanActionVisible = false;
        this.lanSheetVisible = false;
        setTimeout(() => {
          this.openAddWolFromLan(ip);
        }, 250);
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 24, bottom: 30 })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.funcPage === 8) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '局域网扫描',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            SectionLabel({ labelText: '本机网段' })
            Row() {
              Text(this.lanDetecting ? '获取中…' : (this.lanSubnetText.length > 0 ? this.lanSubnetText : '未获取，点击右侧刷新'))
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.lanSubnetText.length > 0 ? appColor('primary_color') : appColor('text_secondary_color'))
                .fontFamily('monospace')
                .layoutWeight(1)
              if (this.lanDetecting) {
                LoadingProgress()
                  .width(18)
                  .height(18)
                  .color(appColor('text_secondary_color'))
              } else {
                SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                  .fontSize(16)
                  .fontColor([appColor('primary_color')])
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                  .onClick(() => {
                    this.tickHaptic();
                    this.refreshLanSubnet();
                  })
              }
            }
            .width('100%')
            .height(48)
            .borderRadius(12)
            .backgroundColor(appColor('input_bg_color'))
            .padding({ left: 14, right: 14 })
            .margin({ top: 6 })
            SectionLabel({ labelText: '扫描范围（CIDR）' })
            TextInput({ placeholder: '例如 192.168.1.0/24', text: this.lanCidrText })
              .width('100%')
              .height(48)
              .fontSize(15)
              .fontColor(this.lanCidrError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
              .placeholderColor(appColor('text_secondary_color'))
              .caretColor(appColor('primary_color'))
              .backgroundColor(appColor('input_bg_color'))
              .borderRadius(12)
              .padding({ left: 14, right: 14 })
              .margin({ top: 6 })
              .onChange((text: string) => {
                this.handleLanCidrChange(text);
              })
            InputError({ errorText: this.lanCidrError })
            Button() {
              Row({ space: 8 }) {
                if (this.lanRunning) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.lanRunning ? '停止扫描' : '开始扫描')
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
              .onClick(() => {
                this.toggleLanScan();
              })
            if (this.lanTotalCount > 0) {
              Column() {
                Row() {
                  Text(this.lanRunning ? '扫描中…' : '扫描完成')
                    .fontSize(13)
                    .fontColor(appColor('text_secondary_color'))
                  Blank()
                  Text(`在线 ${this.lanHosts.length} / 已扫 ${this.lanDoneCount}`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(appColor('primary_color'))
                }
                .width('100%')
                Progress({ value: this.lanDoneCount, total: this.lanTotalCount, type: ProgressType.Linear })
                  .width('100%')
                  .height(6)
                  .color(appColor('primary_color'))
                  .backgroundColor(appColor('slider_track_color'))
                  .margin({ top: 8 })
                ForEach(this.lanHosts, (item: LanHostResult) => {
                  Row() {
                    Text(item.ip)
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(appColor('primary_color'))
                      .fontFamily('monospace')
                    if (item.serviceName.length > 0) {
                      Text(item.serviceName)
                        .fontSize(11)
                        .fontColor(appColor('text_secondary_color'))
                        .margin({ left: 8 })
                        .padding({ left: 8, right: 8 })
                        .height(18)
                        .borderRadius(9)
                        .backgroundColor(appColor('card_bg_color'))
                    }
                    Blank()
                    Text(`端口 ${item.openPort}`)
                      .fontSize(12)
                      .fontColor(appColor('text_secondary_color'))
                      .fontFamily('monospace')
                    SymbolGlyph($r('sys.symbol.chevron_right'))
                      .fontSize(12)
                      .fontColor([appColor('text_secondary_color')])
                      .margin({ left: 6 })
                  }
                  .width('100%')
                  .padding({ top: 10, bottom: 10, left: 12, right: 12 })
                  .borderRadius(12)
                  .backgroundColor(appColor('input_bg_color'))
                  .margin({ top: 8 })
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
                  .onClick(() => {
                    this.tickHaptic();
                    this.lanActionIp = item.ip;
                    this.lanActionPort = item.openPort;
                    this.lanActionVisible = true;
                    if (!this.panelEmbed) {
                      this.lanSheetVisible = true;
                    }
                  })
                  .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
                }, (item: LanHostResult, index: number) => `${index}_${item.ip}_${item.openPort}`)
                if (!this.lanRunning && this.lanHosts.length === 0) {
                  Text('未发现在线设备')
                    .fontSize(13)
                    .fontColor(appColor('text_secondary_color'))
                    .width('100%')
                    .textAlign(TextAlign.Center)
                    .margin({ top: 12 })
                }
                Text('点击在线设备可选择 端口扫描 / Telnet / Ping / 复制 IP / 添加为 WoL 设备')
                  .fontSize(11)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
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
              .alignItems(HorizontalAlign.Start)
              .bindSheet($$this.lanSheetVisible, this.LanActionSheetBuilder(), {
                detents: [SheetSize.FIT_CONTENT],
                backgroundColor: appColor('page_bg_color'),
                maskColor: '#66000000',
                showClose: false,
                dragBar: true
              })
            }
            Text('系统未开放 ICMP，通过并发 TCP 探测常用端口（SMB / HTTP / HTTPS / SSH 等）判断设备是否在线；任一端口有响应即判定在线，未开放常用端口的设备无法被发现。仅支持 /24 - /30 网段，需与目标设备处于同一局域网。')
              .fontSize(11)
              .fontColor(appColor('text_secondary_color'))
              .width('100%')
              .margin({ top: 10 })
          }
          .width('100%')
          .padding(12)
          .borderRadius(16)
          .backgroundColor(appColor('card_bg_color'))
          .border({ width: 1, color: appColor('card_border_color') })
          .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
          .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
        }

        EmbeddedActionSheet({
          sheetVisible: this.panelEmbed && this.lanActionVisible,
          onClose: (): void => {
            this.lanActionVisible = false;
            this.lanSheetVisible = false;
          }
        }) {
          this.LanActionSheetBuilder()
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
