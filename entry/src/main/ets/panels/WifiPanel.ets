import { appColor } from '../theme/ThemeManager';
import { curves } from '@kit.ArkUI';
import { SectionLabel } from '../ui/components/SectionLabel';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic, successHaptic as doSuccessHaptic } from '../ui/HapticsUtil';
import {
  WifiSnapshot,
  loadWifiSnapshot,
  wifiBandText,
  wifiChannelText,
  wifiSignalLevel,
  wifiSignalLevelText,
  WifiNeighbor,
  scanWifiNeighbors,
  wifiSecurityText
} from '../model/WifiInfo';

const WIFI_FUNC_PAGE: number = 15;
const LAN_FUNC_PAGE: number = 8;

@Component
export struct WifiPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State snapshot: WifiSnapshot = new WifiSnapshot();
  @State loading: boolean = false;
  @State copiedRowId: string = '';
  @State neighbors: WifiNeighbor[] = [];
  @State scanning: boolean = false;
  @State neighborHint: string = '';
  @State bandFilter: number = 0;
  private loadedOnce: boolean = false;

  aboutToAppear(): void {
    this.services.setOpenHandler(WIFI_FUNC_PAGE, (): void => {
      this.refresh();
    });
    if (this.panelEmbed) {
      this.refresh();
    }
  }

  onFuncPageChange(): void {
    if (this.funcPage === WIFI_FUNC_PAGE) {
      this.refresh();
    }
  }

  refresh(): void {
    if (this.loading) {
      return;
    }
    this.loading = true;
    loadWifiSnapshot().then((result: WifiSnapshot): void => {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
        this.snapshot = result;
      });
      this.loading = false;
      if (result.connected) {
        doSuccessHaptic();
      }
      this.loadedOnce = true;
      this.scanNeighbors();
    }).catch((): void => {
      this.loading = false;
      this.loadedOnce = true;
    });
  }

  scanNeighbors(): void {
    if (this.scanning) {
      return;
    }
    this.scanning = true;
    this.neighborHint = '';
    doTickHaptic();
    scanWifiNeighbors(this.snapshot.bssid).then((list: WifiNeighbor[]): void => {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
        this.neighbors = list;
      });
      this.scanning = false;
      if (list.length === 0) {
        this.neighborHint = this.snapshot.wifiActive
          ? '没有扫到热点，稍后再试，或先在系统 WLAN 页面刷新一次'
          : 'WiFi 未开启，无法扫描附近热点';
      } else {
        doSuccessHaptic();
      }
    }).catch((): void => {
      this.scanning = false;
      this.neighborHint = '扫描失败，请稍后重试';
    });
  }

  standardText(): string {
    const parts: string[] = [];
    if (this.snapshot.stdLabel.length > 0) {
      parts.push(this.snapshot.stdLabel);
    }
    if (this.snapshot.stdDetail.length > 0) {
      parts.push(this.snapshot.stdDetail);
    }
    const head: string = parts.join(' · ');
    if (this.snapshot.widthText.length === 0) {
      return head;
    }
    return head.length > 0 ? `${head}\n${this.snapshot.widthText}` : this.snapshot.widthText;
  }

  filteredNeighbors(): WifiNeighbor[] {
    if (this.bandFilter === 0) {
      return this.neighbors;
    }
    const result: WifiNeighbor[] = [];
    for (let i: number = 0; i < this.neighbors.length; i++) {
      const item: WifiNeighbor = this.neighbors[i];
      if (this.bandFilter === 1 && item.frequency > 0 && item.frequency < 2500) {
        result.push(item);
      } else if (this.bandFilter === 2 && item.frequency >= 2500) {
        result.push(item);
      } else if (this.bandFilter === 3 && item.securityType !== 1) {
        result.push(item);
      }
    }
    return result;
  }

  filterLabel(): string {
    const shown: number = this.filteredNeighbors().length;
    if (this.neighbors.length === 0) {
      return '看周围都有哪些 WiFi，点右侧扫描';
    }
    const hidden: number = this.hiddenCount();
    const total: string = hidden > 0
      ? `扫到 ${this.neighbors.length} 个热点（含 ${hidden} 个隐藏）`
      : `扫到 ${this.neighbors.length} 个热点`;
    return this.bandFilter === 0 ? total : `${shown} / ${this.neighbors.length} 个热点`;
  }

  hiddenCount(): number {
    let count: number = 0;
    for (let i: number = 0; i < this.neighbors.length; i++) {
      if (this.neighbors[i].hidden) {
        count++;
      }
    }
    return count;
  }

  neighborTitle(item: WifiNeighbor): string {
    return item.hidden ? '隐藏网络' : item.ssid;
  }

  neighborSubText(item: WifiNeighbor): string {
    const parts: string[] = [];
    const band: string = wifiBandText(item.frequency);
    if (band.length > 0) {
      parts.push(band);
    }
    const channel: string = wifiChannelText(item.frequency);
    if (channel.length > 0) {
      parts.push(channel);
    }
    if (item.widthText.length > 0) {
      parts.push(item.widthText);
    }
    parts.push(wifiSecurityText(item.securityType));
    return parts.join(' · ');
  }

  neighborLevelText(item: WifiNeighbor): string {
    return wifiSignalLevelText(wifiSignalLevel(item.rssi));
  }

  copyValue(rowId: string, text: string): void {
    if (text.length === 0) {
      return;
    }
    doTickHaptic();
    const feedback: CopyFeedback = new CopyFeedback();
    feedback.onCopied = (copiedId: string): void => {
      this.copiedRowId = copiedId;
    };
    feedback.triggerBurst = (): void => {
    };
    performCopy(this.getUIContext(), feedback, rowId, text, -1, -1);
  }

  statusTitle(): string {
    if (this.loading && !this.loadedOnce) {
      return '读取中…';
    }
    if (this.snapshot.connected) {
      return this.snapshot.ssid.length > 0 ? this.snapshot.ssid : '已连接 WiFi';
    }
    if (this.snapshot.wifiActive) {
      return 'WiFi 已开启，未连接';
    }
    return 'WiFi 未连接';
  }

  statusSubText(): string {
    if (this.snapshot.connected) {
      const band: string = wifiBandText(this.snapshot.frequency);
      if (band.length > 0) {
        return `${band} 频段 · ${this.snapshot.linkSpeed > 0 ? this.snapshot.linkSpeed + ' Mbps' : '速率未知'}`;
      }
      return '已连接到无线网络';
    }
    if (this.snapshot.errorText.length > 0) {
      return this.snapshot.errorText;
    }
    return '点击右上角刷新重新读取';
  }

  signalText(): string {
    if (this.snapshot.rssi === 0) {
      return '-';
    }
    return `${this.snapshot.rssi} dBm`;
  }

  levelText(): string {
    if (!this.snapshot.connected) {
      return '';
    }
    return wifiSignalLevelText(wifiSignalLevel(this.snapshot.rssi));
  }

  levelColor(): ResourceColor {
    const level: number = wifiSignalLevel(this.snapshot.rssi);
    if (level >= 3) {
      return appColor('success_text_color');
    }
    if (level === 2) {
      return appColor('primary_color');
    }
    return appColor('error_text_color');
  }

  bandAndChannelText(): string {
    const band: string = wifiBandText(this.snapshot.frequency);
    const channel: string = wifiChannelText(this.snapshot.frequency);
    if (band.length === 0) {
      return '';
    }
    return channel.length > 0 ? `${band} · ${channel}` : band;
  }

  fullReportText(): string {
    let report: string = '';
    report += `WiFi 状态：${this.statusTitle()}\n`;
    if (this.snapshot.bssid.length > 0) {
      report += `接入点 BSSID：${this.snapshot.bssid}\n`;
    }
    if (this.snapshot.rssi !== 0) {
      report += `信号强度：${this.snapshot.rssi} dBm（${this.levelText()}）\n`;
    }
    if (this.snapshot.frequency > 0) {
      report += `频段 / 信道：${this.bandAndChannelText()}\n`;
    }
    if (this.snapshot.linkSpeed > 0) {
      report += `链路速率：${this.snapshot.linkSpeed} Mbps\n`;
    }
    if (this.snapshot.ipv4Text.length > 0) {
      report += `本机 IP：${this.snapshot.ipv4Text}\n`;
      report += `子网掩码：${this.snapshot.maskText}\n`;
    }
    if (this.snapshot.gatewayText.length > 0) {
      report += `默认网关：${this.snapshot.gatewayText}\n`;
    }
    if (this.standardText().length > 0) {
      report += `协议标准：${this.standardText().replace('\n', ' · ')}\n`;
    }
    if (this.snapshot.dnsText.length > 0) {
      report += `DNS：${this.snapshot.dnsText}\n`;
    }
    return report;
  }

  @Builder
  SignalBars() {
    Row({ space: 3 }) {
      ForEach([0, 1, 2, 3], (barIndex: number) => {
        Column()
          .width(5)
          .height(8 + barIndex * 5)
          .borderRadius(2)
          .backgroundColor(wifiSignalLevel(this.snapshot.rssi) > barIndex
            ? this.levelColor()
            : appColor('divider_color'))
      }, (barIndex: number) => `bar_${barIndex}`)
    }
    .alignItems(VerticalAlign.Bottom)
    .height(24)
  }

  @Builder
  InfoRow(rowId: string, rowLabel: string, rowValue: string) {
    Row() {
      Text(rowLabel)
        .fontSize(12)
        .fontColor(appColor('text_secondary_color'))
      Blank()
      Text(rowValue.length > 0 ? rowValue : '-')
        .fontSize(13)
        .fontColor(this.copiedRowId === rowId ? appColor('primary_color') : appColor('text_primary_color'))
        .fontFamily('monospace')
        .textAlign(TextAlign.End)
        .maxLines(4)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .constraintSize({ maxWidth: '66%' })
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      this.copyValue(rowId, rowValue);
    })
  }

  @Builder
  StatusCard() {
    Column() {
      Row({ space: 12 }) {
        Column() {
          SymbolGlyph($r('sys.symbol.wifi'))
            .fontSize(24)
            .fontColor([this.snapshot.connected ? appColor('primary_color') : appColor('text_secondary_color')])
        }
        .width(46)
        .height(46)
        .borderRadius(15)
        .backgroundColor(appColor('primary_soft_color'))
        .justifyContent(FlexAlign.Center)

        Column({ space: 3 }) {
          Text(this.statusTitle())
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('text_primary_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.statusSubText())
            .fontSize(11.5)
            .fontColor(appColor('text_secondary_color'))
            .maxLines(2)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        if (this.snapshot.connected) {
          Column({ space: 4 }) {
            this.SignalBars()
            Text(this.signalText())
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.levelColor())
          }
          .alignItems(HorizontalAlign.End)
        } else if (this.loading) {
          LoadingProgress()
            .width(20)
            .height(20)
            .color(appColor('primary_color'))
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.snapshot.connected) {
        Row() {
          Text(`信号 ${this.levelText()}`)
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
          Blank()
          Text(this.bandAndChannelText())
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
          Blank()
          Text(this.snapshot.linkSpeed > 0 ? `${this.snapshot.linkSpeed} Mbps` : '速率未知')
            .fontSize(11)
            .fontColor(appColor('text_secondary_color'))
        }
        .width('100%')
        .margin({ top: 12 })
        .padding({ top: 10 })
        .border({ width: { top: 1 }, color: appColor('divider_color') })
      }
    }
    .width('100%')
    .padding(14)
    .borderRadius(18)
    .backgroundColor(appColor('card_bg_color'))
    .border({ width: 1, color: appColor('card_border_color') })
    .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
    .margin({ top: 4 })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  FilterChip(chipLabel: string, chipValue: number) {
    Text(chipLabel)
      .fontSize(11.5)
      .fontWeight(this.bandFilter === chipValue ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.bandFilter === chipValue ? '#FFFFFF' : appColor('text_secondary_color'))
      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
      .borderRadius(11)
      .backgroundColor(this.bandFilter === chipValue ? appColor('primary_color') : appColor('input_bg_color'))
      .border({ width: 1, color: this.bandFilter === chipValue ? appColor('primary_color') : appColor('card_border_color') })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        doTickHaptic();
        this.bandFilter = chipValue;
      })
  }

  @Builder
  NeighborBars(item: WifiNeighbor) {
    Row({ space: 2 }) {
      ForEach([0, 1, 2, 3], (barIndex: number) => {
        Column()
          .width(4)
          .height(6 + barIndex * 3.5)
          .borderRadius(1.5)
          .backgroundColor(wifiSignalLevel(item.rssi) > barIndex
            ? (wifiSignalLevel(item.rssi) >= 3 ? appColor('success_text_color')
              : (wifiSignalLevel(item.rssi) === 2 ? appColor('primary_color') : appColor('error_text_color')))
            : appColor('divider_color'))
      }, (barIndex: number) => `nb_${item.bssid}_${barIndex}`)
    }
    .alignItems(VerticalAlign.Bottom)
    .height(18)
  }

  @Builder
  NeighborRow(item: WifiNeighbor) {
    Row() {
      Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text(this.neighborTitle(item))
            .fontSize(13.5)
            .fontStyle(item.hidden ? FontStyle.Italic : FontStyle.Normal)
            .fontWeight(FontWeight.Medium)
            .fontColor(appColor('text_primary_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          if (item.stdLabel.length > 0) {
            Text(item.stdLabel)
              .fontSize(10)
              .fontColor(appColor('text_secondary_color'))
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .borderRadius(6)
              .backgroundColor(appColor('input_bg_color'))
          }
          if (item.connected) {
            Text('已连接')
              .fontSize(10)
              .fontColor(appColor('primary_color'))
              .padding({ left: 6, right: 6, top: 1, bottom: 1 })
              .borderRadius(6)
              .backgroundColor(appColor('primary_soft_color'))
          }
        }
        .width('100%')

        Text(this.neighborSubText(item))
          .fontSize(11)
          .fontColor(appColor('text_secondary_color'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        if (item.hidden && item.bssid.length > 0) {
          Text(item.bssid)
            .fontSize(10)
            .fontColor(appColor('text_secondary_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      this.NeighborBars(item)

      Column({ space: 2 }) {
        Text(`${item.rssi} dBm`)
          .fontSize(12.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(wifiSignalLevel(item.rssi) >= 3 ? appColor('success_text_color')
            : (wifiSignalLevel(item.rssi) === 2 ? appColor('primary_color') : appColor('error_text_color')))
        Text(this.neighborLevelText(item))
          .fontSize(10)
          .fontColor(appColor('text_secondary_color'))
      }
      .alignItems(HorizontalAlign.End)
      .margin({ left: 10 })
    }
    .width('100%')
    .padding({ top: 9, bottom: 9 })
    .border({ width: { bottom: 1 }, color: appColor('divider_color') })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.99 })
    .onClick(() => {
      const name: string = item.hidden ? `隐藏网络 ${item.bssid}` : item.ssid;
      this.copyValue(`wifi_near_${item.bssid}`, `${name}  ${item.rssi} dBm  ${this.neighborSubText(item)}`);
    })
  }

  build() {
    if (this.funcPage === WIFI_FUNC_PAGE) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'WiFi 信息',
          trailingText: this.loading ? '读取中' : '刷新',
          onBack: (): void => {
            this.services.closeFuncPage();
          },
          onTrailing: (): void => {
            doTickHaptic();
            this.refresh();
          }
        }) {
          Column() {
            this.StatusCard()

            if (this.snapshot.connected) {
              SectionLabel({ labelText: '连接信息' })
              Column() {
                this.InfoRow('wifi_ssid', '网络名称 SSID', this.snapshot.ssid)
                this.InfoRow('wifi_bssid', '接入点 BSSID', this.snapshot.bssid)
                this.InfoRow('wifi_rssi', '信号强度', this.snapshot.connected && this.snapshot.rssi !== 0
                  ? `${this.snapshot.rssi} dBm · ${this.levelText()}` : '')
                this.InfoRow('wifi_band', '频段 / 信道', this.bandAndChannelText())
                this.InfoRow('wifi_std', '协议标准', this.standardText())
                this.InfoRow('wifi_speed', '链路速率', this.snapshot.linkSpeed > 0 ? `${this.snapshot.linkSpeed} Mbps` : '')
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .borderRadius(16)
              .backgroundColor(appColor('card_bg_color'))
              .border({ width: 1, color: appColor('card_border_color') })
              .shadow({ radius: 10, color: appColor('card_shadow_color'), offsetY: 3 })
            }

            if (this.snapshot.ipv4Text.length > 0) {
              SectionLabel({ labelText: '本机网络' })
              Column() {
                this.InfoRow('wifi_ip', 'IP 地址', this.snapshot.ipv4Text)
                this.InfoRow('wifi_mask', '子网掩码', this.snapshot.prefixLength >= 0
                  ? `${this.snapshot.maskText}  /${this.snapshot.prefixLength}` : '')
                this.InfoRow('wifi_gateway', '默认网关', this.snapshot.gatewayText)
                this.InfoRow('wifi_dns', 'DNS 服务器', this.snapshot.dnsText)
                this.InfoRow('wifi_iface', '网络接口', this.snapshot.ifaceName)
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .borderRadius(16)
              .backgroundColor(appColor('card_bg_color'))
              .border({ width: 1, color: appColor('card_border_color') })
              .shadow({ radius: 10, color: appColor('card_shadow_color'), offsetY: 3 })
            }

            SectionLabel({ labelText: '附近的 WiFi' })
            Column() {
              Row() {
                Text(this.filterLabel())
                  .fontSize(11.5)
                  .fontColor(appColor('text_secondary_color'))
                  .layoutWeight(1)
                Row({ space: 4 }) {
                  if (this.scanning) {
                    LoadingProgress()
                      .width(14)
                      .height(14)
                      .color(appColor('primary_color'))
                  } else {
                    SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                      .fontSize(13)
                      .fontColor([appColor('primary_color')])
                  }
                  Text(this.scanning ? '扫描中' : '扫描')
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(appColor('primary_color'))
                }
                .padding({ left: 10, right: 10, top: 5, bottom: 5 })
                .borderRadius(14)
                .backgroundColor(appColor('primary_soft_color'))
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
                .onClick(() => {
                  this.scanNeighbors();
                })
              }
              .width('100%')

              if (this.neighborHint.length > 0) {
                Text(this.neighborHint)
                  .fontSize(11)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .lineHeight(16)
                  .margin({ top: 6 })
              }

              if (this.neighbors.length > 0) {
                Row({ space: 6 }) {
                  this.FilterChip('全部', 0)
                  this.FilterChip('2.4G', 1)
                  this.FilterChip('5G/6G', 2)
                  this.FilterChip('加密网', 3)
                }
                .width('100%')
                .margin({ top: 8 })

                Column() {
                  ForEach(this.filteredNeighbors(), (item: WifiNeighbor) => {
                    this.NeighborRow(item)
                  }, (item: WifiNeighbor) => `${item.bssid}_${item.ssid}`)
                }
                .width('100%')
                .margin({ top: 2 })
              }
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 12, bottom: 6 })
            .borderRadius(16)
            .backgroundColor(appColor('card_bg_color'))
            .border({ width: 1, color: appColor('card_border_color') })
            .shadow({ radius: 10, color: appColor('card_shadow_color'), offsetY: 3 })

            Row({ space: 10 }) {
              if (this.snapshot.ipv4Text.length > 0) {
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.wifi_router'))
                    .fontSize(15)
                    .fontColor([appColor('primary_color')])
                  Text('扫描本网段')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(appColor('primary_color'))
                }
                .layoutWeight(1)
                .height(44)
                .borderRadius(22)
                .backgroundColor(appColor('primary_soft_color'))
                .justifyContent(FlexAlign.Center)
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
                .onClick(() => {
                  doTickHaptic();
                  this.services.showFuncPage(LAN_FUNC_PAGE);
                })
              }
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.text_clipboard'))
                  .fontSize(15)
                  .fontColor([appColor('text_primary_color')])
                Text('复制参数')
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(appColor('text_primary_color'))
              }
              .layoutWeight(1)
              .height(44)
              .borderRadius(22)
              .backgroundColor(appColor('input_bg_color'))
              .border({ width: 1, color: appColor('card_border_color') })
              .justifyContent(FlexAlign.Center)
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
              .onClick(() => {
                this.copyValue('wifi_report', this.fullReportText());
              })
            }
            .width('100%')
            .margin({ top: 14 })

            Text('· 信号强度 dBm 越接近 0 越好，低于 -75 dBm 容易出现丢包与卡顿')
              .fontSize(11)
              .fontColor(appColor('text_secondary_color'))
              .width('100%')
              .lineHeight(17)
              .margin({ top: 14 })
            Text('· 频段与信道由路由器下发，5 GHz 速度快、2.4 GHz 穿墙好')
              .fontSize(11)
              .fontColor(appColor('text_secondary_color'))
              .width('100%')
              .lineHeight(17)
              .margin({ top: 4 })
            Text('· 点击任意一行即可复制该项内容')
              .fontSize(11)
              .fontColor(appColor('text_secondary_color'))
              .width('100%')
              .lineHeight(17)
              .margin({ top: 4 })
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}