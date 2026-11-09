import {
  parseIpToBytes,
  ipBytesToInt,
  intToIpText,
  prefixToMaskInt,
  intToBinaryText,
  parseMaskToPrefix,
  getIpCategory,
  getIpUsage
} from '../model/Ipv4Subnet';
import {
  parseIpv6ToBigInt,
  bigIntToFullIpv6,
  bigIntToCompressedIpv6,
  parseIpv6Prefix,
  getIpv6Type
} from '../model/Ipv6Subnet';
import { FuncOrderStore } from '../model/FuncOrderStore';
import {
  sanitizeIpV4Text,
  sanitizeIpV6Text,
  sanitizeDigitsText,
  validateCompleteIp
} from '../model/InputSanitizer';
import { curves, router } from '@kit.ArkUI';
import { pasteboard, BusinessError } from '@kit.BasicServicesKit';

import { bundleManager } from '@kit.AbilityKit';
import { ModeTabItem } from '../ui/components/ModeTabItem';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { CalcButtonArea } from '../ui/components/CalcButtonArea';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { ResultCardArea } from '../ui/components/ResultCardArea';
import { DetailOverlayArea } from '../ui/components/DetailOverlayArea';
import { IpSubnetRow } from '../ui/UiTypes';
import { tickHaptic as doTickHaptic, successHaptic as doSuccessHaptic } from '../ui/HapticsUtil';
import { PanelServices } from '../ui/PanelServices';
import { ConvPanel } from '../panels/ConvPanel';
import { DnsPanel } from '../panels/DnsPanel';
import { IpLookupPanel } from '../panels/IpLookupPanel';
import { TelnetPanel } from '../panels/TelnetPanel';
import { PingPanel } from '../panels/PingPanel';
import { WoLPanel } from '../panels/WoLPanel';
import { SplitPanel } from '../panels/SplitPanel';
import { ScanPanel } from '../panels/ScanPanel';
import { LanPanel } from '../panels/LanPanel';
import { MacLookupPanel } from '../panels/MacLookupPanel';
import { WhoisPanel } from '../panels/WhoisPanel';
import { UdpPanel } from '../panels/UdpPanel';
import { HttpPanel } from '../panels/HttpPanel';
import { UnitConvPanel } from '../panels/UnitConvPanel';
import { CertPanel } from '../panels/CertPanel';

const DEFAULT_FUNC_ORDER: number[] = [0, 1, 2, 8, 6, 3, 4, 5, 7, 9, 10, 11, 12, 13, 14];
const FUNC_ITEM_INTERVAL: number = 86;
const CARD_TARGET_NONE: number = -2;
const CARD_FUNC_PAGE_HOME: number = -1;
const CARD_FUNC_PAGE_MAX: number = 14;

@Entry
@Component
struct Index {
  @State activeMode: number = 0;
  @State ipV4Text: string = '192.168.1.10';
  @State ipV6Text: string = '2001:db8::1';
  @State v4MaskText: string = '24';
  @State v6PrefixText: string = '64';
  @State v4SliderValue: number = 24;
  @State v6SliderValue: number = 64;
  @State v4PreviewText: string = '';
  @State v6PreviewText: string = '';
  @State errorText: string = '';
  @State resultList: IpSubnetRow[] = [];
  @State enterProgress: number = 0;
  @State tabHideOffset: number = 0;
  @State tabBarOpacity: number = 1;
  @State shakeOffset: number = 0;
  @State showDetail: boolean = false;
  @State burstVisible: boolean = false;
  @State burstPointX: number = 0;
  @State burstPointY: number = 0;
  @State copiedRowId: string = '';
  @State copyBounceTrigger: number = 0;
  @State appVersion: string = '';
  @Provide('funcPage') funcPage: number = -1;
  panelServices: PanelServices = new PanelServices();
  @State funcCardOrder: number[] = DEFAULT_FUNC_ORDER.slice(0);
  @State funcLongPressItem: number = -1;
  @State funcDragItem: number = -1;
  @State funcDragOffsetY: number = 0;
  private funcDragRefOffset: number = 0;
  @State v4IpError: string = '';
  @State v4MaskError: string = '';
  @State v6IpError: string = '';
  @State v6PrefixError: string = '';
  @StorageLink('card_target_func') @Watch('onCardTargetFuncChange') cardTargetFunc: number = CARD_TARGET_NONE;

  aboutToAppear(): void {
    this.updateV4Preview(24);
    this.updateV6Preview(64);
    FuncOrderStore.loadOrder(getContext(this)).then((order: number[]) => {
      const merged: number[] = [];
      for (let i: number = 0; i < order.length; i++) {
        const id: number = order[i];
        if (DEFAULT_FUNC_ORDER.indexOf(id) >= 0 && merged.indexOf(id) < 0) {
          merged.push(id);
        }
      }
      for (let i: number = 0; i < DEFAULT_FUNC_ORDER.length; i++) {
        if (merged.indexOf(DEFAULT_FUNC_ORDER[i]) < 0) {
          merged.push(DEFAULT_FUNC_ORDER[i]);
        }
      }
      this.funcCardOrder = merged;
    });
    try {
      const bundleInfo: bundleManager.BundleInfo =
        bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.appVersion = bundleInfo.versionName;
    } catch (error) {
      this.appVersion = '1.0.0';
    }
    setTimeout(() => {
      this.enterProgress = 1;
    }, 100);
    this.panelServices.showFuncPage = (targetPage: number): void => {
      this.openFuncPage(targetPage);
    };
    this.panelServices.closeFuncPage = (): void => {
      this.closeFuncPage();
    };
    this.panelServices.triggerBurst = (tapX: number, tapY: number): void => {
      this.triggerBurstAt(tapX, tapY);
    };
    this.panelServices.handleScrollOffset = (yOffset: number): void => {
      this.handleScrollOffset(yOffset);
    };
    this.panelServices.showTabBar = (): void => {
      this.showTabBar();
    };
    // 卡片冷启动路径：EntryAbility 已在 onCreate 写入目标面板，初值合法时延时等待 UI 就绪后直达
    if (this.cardTargetFunc !== CARD_TARGET_NONE) {
      setTimeout(() => {
        this.consumeCardTarget();
      }, 100);
    }
  }

  onBackPress(): boolean {
    if (this.showDetail) {
      this.closeDetail();
      return true;
    }
    if (this.funcPage >= 0 && this.panelServices.handlePanelBack(this.funcPage)) {
      return true;
    }
    if (this.funcPage >= 0) {
      this.closeFuncPage();
      return true;
    }
    return false;
  }

  updateV4Preview(prefix: number): void {
    this.v4SliderValue = prefix;
    this.v4PreviewText = `/${prefix}  ${intToIpText(prefixToMaskInt(prefix))}`;
  }

  updateV6Preview(prefix: number): void {
    this.v6SliderValue = prefix;
    this.v6PreviewText = `/${prefix}  共 2^${128 - prefix} 个地址`;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  successHaptic(): void {
    doSuccessHaptic();
  }

  copyRowValue(rowId: string, text: string, tapX: number, tapY: number): void {
    const pasteData: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    pasteboard.getSystemPasteboard().setData(pasteData)
      .then(() => {
        this.getUIContext().getPromptAction().showToast({ message: '已复制', duration: 1200, bottom: '45%' });
        this.successHaptic();
        this.copiedRowId = rowId;
        if (tapX >= 0 && tapY >= 0) {
          this.copyBounceTrigger += 1;
          this.burstPointX = tapX;
          this.burstPointY = tapY;
          this.burstVisible = true;
          setTimeout(() => {
            this.burstVisible = false;
          }, 1000);
        }
      })
      .catch((error: BusinessError) => {
        this.getUIContext().getPromptAction().showToast({ message: '复制失败', duration: 1200, bottom: '45%' });
      });
  }

  triggerBurstAt(tapX: number, tapY: number): void {
    this.burstPointX = tapX;
    this.burstPointY = tapY;
    this.burstVisible = true;
    setTimeout(() => {
      this.burstVisible = false;
    }, 1000);
  }

  openDetail(): void {
    if (this.showDetail) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
      this.showDetail = true;
    });
  }

  closeDetail(): void {
    if (!this.showDetail) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
      this.showDetail = false;
    });
  }

  switchMode(targetMode: number): void {
    if (this.activeMode === targetMode) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.35, 0.8) }, () => {
      this.activeMode = targetMode;
    });
    if (targetMode !== 3) {
      this.doCalculate();
    }
  }

  handleScrollOffset(yOffset: number): void {
    if (yOffset > 2) {
      this.hideTabBar();
    } else if (yOffset < -2) {
      this.showTabBar();
    }
  }

  hideTabBar(): void {
    if (this.tabHideOffset === 0) {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, () => {
        this.tabHideOffset = 96;
        this.tabBarOpacity = 0;
      });
    }
  }

  showTabBar(): void {
    if (this.tabHideOffset !== 0) {
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, () => {
        this.tabHideOffset = 0;
        this.tabBarOpacity = 1;
      });
    }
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
      { duration: 90, curve: Curve.EaseOut, event: () => { this.shakeOffset = -8; } },
      { duration: 90, curve: Curve.EaseInOut, event: () => { this.shakeOffset = 8; } },
      { duration: 90, curve: Curve.EaseInOut, event: () => { this.shakeOffset = -5; } },
      { duration: 90, curve: Curve.EaseIn, event: () => { this.shakeOffset = 0; } }
    ]);
  }

  handleIpV4Change(text: string): void {
    const cleaned: string = sanitizeIpV4Text(text);
    if (cleaned === this.ipV4Text) {
      this.ipV4Text = '';
    }
    this.ipV4Text = cleaned;
    this.calculateV4();
  }

  handleV4MaskChange(text: string): void {
    const cleaned: string = sanitizeIpV4Text(text);
    if (cleaned === this.v4MaskText) {
      this.v4MaskText = '';
    }
    this.v4MaskText = cleaned;
    this.calculateV4();
  }

  handleIpV6Change(text: string): void {
    const cleaned: string = sanitizeIpV6Text(text);
    if (cleaned === this.ipV6Text) {
      this.ipV6Text = '';
    }
    this.ipV6Text = cleaned;
    this.calculateV6();
  }

  handleV6PrefixChange(text: string): void {
    const cleaned: string = sanitizeDigitsText(text);
    if (cleaned === this.v6PrefixText) {
      this.v6PrefixText = '';
    }
    this.v6PrefixText = cleaned;
    this.calculateV6();
  }

  getFuncCardTitle(page: number): string {
    if (page === 0) {
      return '进制转换';
    }
    if (page === 1) {
      return '子网划分';
    }
    if (page === 2) {
      return '域名解析';
    }
    if (page === 3) {
      return '端口扫描';
    }
    if (page === 4) {
      return 'Telnet';
    }
    if (page === 5) {
      return 'Ping 测试';
    }
    if (page === 6) {
      return 'WoL 唤醒';
    }
    if (page === 8) {
      return '局域网扫描';
    }
    if (page === 9) {
      return 'MAC 厂商查询';
    }
    if (page === 10) {
      return 'Whois 查询';
    }
    if (page === 11) {
      return 'UDP 测试';
    }
    if (page === 12) {
      return 'HTTP 测试';
    }
    if (page === 13) {
      return '数值转换';
    }
    if (page === 14) {
      return '证书查询';
    }
    return 'IP 查询';
  }

  getFuncCardDesc(page: number): string {
    if (page === 0) {
      return '二进制、八进制、十进制、十六进制及 32/36 进制互转';
    }
    if (page === 1) {
      return '等长划分与按主机数 VLSM 自动规划子网';
    }
    if (page === 2) {
      return '域名 A/AAAA 记录查询，获取 IPv4/IPv6 地址';
    }
    if (page === 3) {
      return '常用端口探测与自定义范围扫描';
    }
    if (page === 4) {
      return 'TCP 直连远程主机端口，收发文本数据';
    }
    if (page === 5) {
      return 'TCP 连接延迟测试，检测网络连通性';
    }
    if (page === 6) {
      return '发送 Wake-on-LAN 魔包，远程唤醒局域网设备';
    }
    if (page === 8) {
      return '并发探测局域网在线设备，联动各网络工具';
    }
    if (page === 9) {
      return '离线 IEEE OUI 数据库查询网卡厂商';
    }
    if (page === 10) {
      return '查询域名 / IP / ASN 的注册信息';
    }
    if (page === 11) {
      return '发送 UDP 报文并等待回包，支持 Hex 与文本';
    }
    if (page === 12) {
      return '发送自定义 HTTP(S) 请求，查看状态码与响应';
    }
    if (page === 13) {
      return '数据容量、带宽速率与文本编码互转';
    }
    if (page === 14) {
      return 'TLS/SSL 证书详情查询，含有效期与指纹';
    }
    return '本机 IP 与公网 IP 归属地查询';
  }

  getFuncCardIcon(page: number): Resource {
    if (page === 0) {
      return $r('sys.symbol.circle_grid_2x2');
    }
    if (page === 1) {
      return $r('sys.symbol.square_grid_2x2');
    }
    if (page === 2) {
      return $r('sys.symbol.at');
    }
    if (page === 3) {
      return $r('sys.symbol.magnifyingglass');
    }
    if (page === 4) {
      return $r('sys.symbol.dot_radiowaves_left_and_right');
    }
    if (page === 5) {
      return $r('sys.symbol.dot_radiowaves');
    }
    if (page === 6) {
      return $r('sys.symbol.power');
    }
    if (page === 8) {
      return $r('sys.symbol.wifi_router');
    }
    if (page === 9) {
      return $r('sys.symbol.barcode_viewfinder');
    }
    if (page === 10) {
      return $r('sys.symbol.info_circle');
    }
    if (page === 11) {
      return $r('sys.symbol.dot_radiowaves_message');
    }
    if (page === 12) {
      return $r('sys.symbol.link');
    }
    if (page === 13) {
      return $r('sys.symbol.ruler');
    }
    if (page === 14) {
      return $r('sys.symbol.lock_shield');
    }
    return $r('sys.symbol.magnifyingglass_circle');
  }

  saveFuncCardOrder(): void {
    FuncOrderStore.saveOrder(getContext(this), this.funcCardOrder.slice(0)).catch((): void => {
    });
  }

  openFuncPage(targetPage: number): void {
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
      this.funcPage = targetPage;
    });
    this.panelServices.notifyOpen(targetPage);
  }

  closeFuncPage(): void {
    if (this.funcPage < 0) {
      return;
    }
    this.tickHaptic();
    this.panelServices.cancelPanelTask(this.funcPage);
    this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
      this.funcPage = -1;
    });
  }

  onCardTargetFuncChange(): void {
    this.consumeCardTarget();
  }

  private consumeCardTarget(): void {
    const target: number = this.cardTargetFunc;
    if (target === CARD_TARGET_NONE) {
      return;
    }
    // 无论目标是否合法，处理后都回写哨兵，防止重复触发
    this.cardTargetFunc = CARD_TARGET_NONE;
    if (target === CARD_FUNC_PAGE_HOME) {
      if (this.showDetail) {
        this.closeDetail();
      }
      this.closeFuncPage();
      return;
    }
    // 越界防护：目标面板不存在时不跳转，防止白屏
    if (target >= 0 && target <= CARD_FUNC_PAGE_MAX) {
      if (this.showDetail) {
        this.closeDetail();
      }
      this.openFuncPage(target);
    }
  }

  aboutToDisappear(): void {
    this.panelServices.cancelAll();
  }

  doCalculate(): void {
    if (this.activeMode === 1) {
      this.calculateV6();
    } else if (this.activeMode === 0) {
      this.calculateV4();
    }
  }

  calculateV4(): void {
    const prevIpError: string = this.v4IpError;
    const prevMaskError: string = this.v4MaskError;
    this.v4IpError = '';
    this.v4MaskError = '';
    if (this.ipV4Text.trim().length === 0 || this.v4MaskText.trim().length === 0) {
      this.errorText = '';
      return;
    }
    const ipBytes: number[] = parseIpToBytes(this.ipV4Text);
    if (ipBytes.length !== 4) {
      const ipError: string = validateCompleteIp(this.ipV4Text);
      this.v4IpError = ipError !== '请输入主机地址' ? ipError : 'IP 地址需为 4 段，如 192.168.1.10';
      if (prevIpError.length === 0) {
        this.shakeInputCard();
      }
      this.errorText = '';
      return;
    }
    const prefix: number = parseMaskToPrefix(this.v4MaskText);
    if (prefix < 0) {
      this.v4MaskError = '子网掩码需为 0-32 或点分十进制，如 24 或 255.255.255.0';
      if (prevMaskError.length === 0) {
        this.shakeInputCard();
      }
      this.errorText = '';
      return;
    }
    this.errorText = '';
    this.updateV4Preview(prefix);
    const ipInt: number = ipBytesToInt(ipBytes);
    const maskInt: number = prefixToMaskInt(prefix);
    const networkInt: number = (ipInt & maskInt) >>> 0;
    const broadcastInt: number = (networkInt | ((~maskInt) >>> 0)) >>> 0;
    const totalAddresses: number = Math.pow(2, 32 - prefix);
    let usableHosts: number = 1;
    let firstHost: number = networkInt;
    let lastHost: number = broadcastInt;
    if (prefix <= 30) {
      usableHosts = totalAddresses - 2;
      firstHost = networkInt + 1;
      lastHost = broadcastInt - 1;
    } else if (prefix === 31) {
      usableHosts = 2;
    }
    const rows: IpSubnetRow[] = [
      { rowId: 'network', rowLabel: '网络地址', rowValue: `${intToIpText(networkInt)}/${prefix}` },
      { rowId: 'mask', rowLabel: '子网掩码', rowValue: intToIpText(maskInt) },
      { rowId: 'wildcard', rowLabel: '反掩码（Wildcard）', rowValue: intToIpText((~maskInt) >>> 0) },
      { rowId: 'broadcast', rowLabel: '广播地址', rowValue: intToIpText(broadcastInt) },
      { rowId: 'range', rowLabel: '可用主机范围', rowValue: `${intToIpText(firstHost)} ~ ${intToIpText(lastHost)}` },
      { rowId: 'usable', rowLabel: '可用主机数', rowValue: usableHosts.toString() },
      { rowId: 'total', rowLabel: '地址总数', rowValue: totalAddresses.toString() },
      { rowId: 'category', rowLabel: '地址类别', rowValue: getIpCategory(ipBytes[0]) },
      { rowId: 'usage', rowLabel: '地址用途', rowValue: getIpUsage(ipBytes) },
      { rowId: 'ipBinary', rowLabel: 'IP 二进制', rowValue: intToBinaryText(ipInt) },
      { rowId: 'maskBinary', rowLabel: '掩码二进制', rowValue: intToBinaryText(maskInt) },
      { rowId: 'wildcardBinary', rowLabel: '反掩码二进制', rowValue: intToBinaryText((~maskInt) >>> 0) }
    ];
    if (prefix === 31) {
      rows.push({ rowId: 'note', rowLabel: '说明', rowValue: 'RFC 3021 点对点链路：2 个地址均可用，无广播地址' });
    } else if (prefix === 32) {
      rows.push({ rowId: 'note', rowLabel: '说明', rowValue: '/32 为主机地址，无网络/广播概念' });
    }
    this.resultList = rows;
  }

  buildIpv6MaskBinary(prefix: number): string {
    let result: string = '';
    for (let i: number = 0; i < 128; i++) {
      result += i < prefix ? '1' : '0';
      if (i % 16 === 15 && i < 127) {
        result += '.';
      }
    }
    return result;
  }

  buildIpv6Binary(value: bigint): string {
    let result: string = '';
    for (let i: number = 0; i < 128; i++) {
      const bit: bigint = (value >> BigInt(127 - i)) & 1n;
      result += bit === 1n ? '1' : '0';
      if (i % 16 === 15 && i < 127) {
        result += '.';
      }
    }
    return result;
  }

  calculateV6(): void {
    const prevIpError: string = this.v6IpError;
    const prevPrefixError: string = this.v6PrefixError;
    this.v6IpError = '';
    this.v6PrefixError = '';
    if (this.ipV6Text.trim().length === 0 || this.v6PrefixText.trim().length === 0) {
      this.errorText = '';
      return;
    }
    const ipValue: bigint | null = parseIpv6ToBigInt(this.ipV6Text);
    if (ipValue === null) {
      this.v6IpError = 'IPv6 地址格式不正确，如 2001:db8::1';
      if (prevIpError.length === 0) {
        this.shakeInputCard();
      }
      this.errorText = '';
      return;
    }
    const prefix: number = parseIpv6Prefix(this.v6PrefixText);
    if (prefix < 0) {
      this.v6PrefixError = '前缀长度需为 0-128，如 64';
      if (prevPrefixError.length === 0) {
        this.shakeInputCard();
      }
      this.errorText = '';
      return;
    }
    this.errorText = '';
    this.updateV6Preview(prefix);
    const shiftBits: bigint = BigInt(128 - prefix);
    const totalAddresses: bigint = 1n << shiftBits;
    const networkValue: bigint = ipValue & ~((1n << shiftBits) - 1n);
    const lastValue: bigint = networkValue + totalAddresses - 1n;
    const totalText: string = totalAddresses > 4294967295n ? `2^${prefix}（${totalAddresses.toString()}）` : totalAddresses.toString();
    const rows: IpSubnetRow[] = [
      { rowId: 'network', rowLabel: '网络地址', rowValue: `${bigIntToCompressedIpv6(networkValue)}/${prefix}` },
      { rowId: 'full', rowLabel: '完整格式', rowValue: bigIntToFullIpv6(networkValue) },
      { rowId: 'first', rowLabel: '起始地址', rowValue: bigIntToCompressedIpv6(networkValue) },
      { rowId: 'last', rowLabel: '结束地址', rowValue: bigIntToCompressedIpv6(lastValue) },
      { rowId: 'total', rowLabel: '地址总数', rowValue: totalText },
      { rowId: 'ipBinary', rowLabel: 'IP 二进制', rowValue: this.buildIpv6Binary(ipValue) },
      { rowId: 'prefixBinary', rowLabel: '前缀二进制', rowValue: this.buildIpv6MaskBinary(prefix) },
      { rowId: 'type', rowLabel: '地址类型', rowValue: getIpv6Type(ipValue) },
      { rowId: 'compressed', rowLabel: '输入压缩格式', rowValue: bigIntToCompressedIpv6(ipValue) }
    ];
    this.resultList = rows;
  }

  @Builder
  FuncCard(cardTitle: string, cardDesc: string, targetPage: number, iconResource: Resource) {
    Row() {
      Column() {
        SymbolGlyph(iconResource)
          .fontSize(22)
          .fontColor([Color.White])
      }
      .width(46)
      .height(46)
      .borderRadius(13)
      .backgroundColor('#33FFFFFF')
      .justifyContent(FlexAlign.Center)

      Column() {
        Text(cardTitle)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(Color.White)
        Text(cardDesc)
          .fontSize(11)
          .fontColor('#E6FFFFFF')
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })

      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(14)
        .fontColor([Color.White])
    }
    .width('100%')
    .padding(14)
    .borderRadius(16)
    .linearGradient({ angle: 135, colors: [[$r('app.color.gradient_start_color'), 0], [$r('app.color.gradient_end_color'), 1]] })
    .shadow({ radius: 12, color: $r('app.color.button_shadow_color'), offsetY: 4 })
    .margin({ top: 12 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
    .onClick(() => {
      this.openFuncPage(targetPage);
    })
    .scale(this.funcLongPressItem === targetPage ? { x: 1.02, y: 1.02 } : { x: 1, y: 1 })
    .translate({ y: this.funcDragItem === targetPage ? this.funcDragOffsetY : 0 })
    .zIndex(this.funcDragItem === targetPage ? 10 : 0)
    .opacity(this.funcDragItem === targetPage ? 0.92 : 1)
    .gesture(
      GestureGroup(GestureMode.Sequence,
        LongPressGesture({ repeat: false })
          .onAction(() => {
            this.tickHaptic();
            this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
              this.funcLongPressItem = targetPage;
            });
          })
          .onActionEnd(() => {
            this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
              this.funcLongPressItem = -1;
            });
            if (this.funcDragItem === targetPage) {
              this.saveFuncCardOrder();
              this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
                this.funcDragItem = -1;
                this.funcDragOffsetY = 0;
              });
            }
          }),
        PanGesture({ fingers: 1, direction: PanDirection.Vertical, distance: 0 })
          .onActionStart(() => {
            this.funcDragItem = targetPage;
            this.funcDragOffsetY = 0;
            this.funcDragRefOffset = 0;
          })
          .onActionUpdate((event: GestureEvent) => {
            this.funcDragOffsetY = event.offsetY - this.funcDragRefOffset;
            const index: number = this.funcCardOrder.indexOf(targetPage);
            if (this.funcDragOffsetY > FUNC_ITEM_INTERVAL / 2 && index >= 0 &&
              index < this.funcCardOrder.length - 1) {
              this.tickHaptic();
              this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 400, 38) }, (): void => {
                this.funcDragOffsetY -= FUNC_ITEM_INTERVAL;
                this.funcDragRefOffset += FUNC_ITEM_INTERVAL;
                const moved: number[] = this.funcCardOrder.splice(index, 1);
                this.funcCardOrder.splice(index + 1, 0, moved[0]);
              });
            } else if (this.funcDragOffsetY < -FUNC_ITEM_INTERVAL / 2 && index > 0) {
              this.tickHaptic();
              this.getUIContext().animateTo({ curve: curves.interpolatingSpring(0, 1, 400, 38) }, (): void => {
                this.funcDragOffsetY += FUNC_ITEM_INTERVAL;
                this.funcDragRefOffset -= FUNC_ITEM_INTERVAL;
                const moved: number[] = this.funcCardOrder.splice(index, 1);
                this.funcCardOrder.splice(index - 1, 0, moved[0]);
              });
            }
          })
          .onActionEnd(() => {
            this.saveFuncCardOrder();
            this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
              this.funcLongPressItem = -1;
              this.funcDragItem = -1;
              this.funcDragOffsetY = 0;
            });
          })
      )
    )
  }

  @Builder
  BurstArea() {
    if (this.burstVisible) {
      Particle({
        particles: [
          {
            emitter: {
              particle: {
                type: ParticleType.POINT,
                config: { radius: 3 },
                count: 36,
                lifetime: 700,
                lifetimeRange: 200
              },
              emitRate: 300,
              position: [this.burstPointX, this.burstPointY],
              shape: ParticleEmitterShape.CIRCLE
            },
            color: {
              range: ['rgb(61, 123, 255)', 'rgb(123, 77, 255)']
            },
            opacity: {
              range: [0.85, 1.0],
              updater: {
                type: ParticleUpdater.CURVE,
                config: [
                  { from: 1.0, to: 0.0, startMillis: 0, endMillis: 750, curve: Curve.EaseOut }
                ]
              }
            },
            scale: {
              range: [0.6, 1.1],
              updater: {
                type: ParticleUpdater.CURVE,
                config: [
                  { from: 1.0, to: 0.3, startMillis: 0, endMillis: 750, curve: Curve.EaseOut }
                ]
              }
            },
            velocity: {
              speed: [40, 130],
              angle: [0, 360]
            }
          }
        ]
      })
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.None)
    }
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Swiper() {
        Scroll() {
          Column() {
            Column() {
              SectionLabel({ labelText: 'IP 地址' })
              TextInput({ placeholder: '例如 192.168.1.10', text: this.ipV4Text })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.v4IpError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleIpV4Change(text);
                })
              InputError({ errorText: this.v4IpError })
              SectionLabel({ labelText: '子网掩码（0-32 或点分十进制）' })
              TextInput({ placeholder: '例如 24 或 255.255.255.0', text: this.v4MaskText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.v4MaskError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleV4MaskChange(text);
                })
              InputError({ errorText: this.v4MaskError })
              Row() {
                Text('拖动滑块快速调整')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary_color'))
                Text(this.v4PreviewText)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.primary_color'))
                  .layoutWeight(1)
                  .textAlign(TextAlign.End)
              }
              .width('100%')
              .margin({ top: 12 })
              Slider({ value: this.v4SliderValue, min: 0, max: 32, step: 1, style: SliderStyle.InSet })
                .width('100%')
                .blockColor($r('app.color.primary_color'))
                .selectedColor($r('app.color.primary_color'))
                .trackColor($r('app.color.slider_track_color'))
                .showSteps(true)
                .showTips(true, `/${this.v4SliderValue}`)
                .trackThickness(8)
                .margin({ top: 2 })
                .onChange((value: number, mode: SliderChangeMode) => {
                  if (value !== this.v4SliderValue) {
                    this.tickHaptic();
                  }
                  this.v4MaskText = value.toString();
                  this.updateV4Preview(value);
                  this.calculateV4();
                })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .translate({ x: this.shakeOffset })

            CalcButtonArea({ onCalcClick: () => { this.doCalculate(); } })
            ErrorRowArea({ errorText: this.errorText })
            ResultCardArea({
              resultRows: this.resultList,
              heroVisible: this.activeMode === 0 && !this.showDetail,
              copiedRowId: this.copiedRowId,
              copyBounceTrigger: this.copyBounceTrigger,
              onOpenDetail: () => { this.openDetail(); },
              onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 48, bottom: 88 })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .align(Alignment.Top)
        .onScroll((xOffset: number, yOffset: number) => {
          this.handleScrollOffset(yOffset);
        })
        .onScrollEdge((side: Edge) => {
          if (side === Edge.Top) {
            this.showTabBar();
          }
        })

        Scroll() {
          Column() {
            Column() {
              SectionLabel({ labelText: 'IPv6 地址' })
              TextInput({ placeholder: '例如 2001:db8::1', text: this.ipV6Text })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.v6IpError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleIpV6Change(text);
                })
              InputError({ errorText: this.v6IpError })
              SectionLabel({ labelText: '前缀长度（0-128）' })
              TextInput({ placeholder: '例如 64', text: this.v6PrefixText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.v6PrefixError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleV6PrefixChange(text);
                })
              InputError({ errorText: this.v6PrefixError })
              Row() {
                Text('拖动滑块快速调整')
                  .fontSize(12)
                  .fontColor($r('app.color.text_secondary_color'))
                Text(this.v6PreviewText)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.primary_color'))
                  .layoutWeight(1)
                  .textAlign(TextAlign.End)
              }
              .width('100%')
              .margin({ top: 12 })
              Slider({ value: this.v6SliderValue, min: 0, max: 128, step: 1, style: SliderStyle.InSet })
                .width('100%')
                .blockColor($r('app.color.primary_color'))
                .selectedColor($r('app.color.primary_color'))
                .trackColor($r('app.color.slider_track_color'))
                .showSteps(true)
                .showTips(true, `/${this.v6SliderValue}`)
                .trackThickness(8)
                .margin({ top: 2 })
                .onChange((value: number, mode: SliderChangeMode) => {
                  if (value !== this.v6SliderValue) {
                    this.tickHaptic();
                  }
                  this.v6PrefixText = value.toString();
                  this.updateV6Preview(value);
                  this.calculateV6();
                })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .translate({ x: this.shakeOffset })

            CalcButtonArea({ onCalcClick: () => { this.doCalculate(); } })
            ErrorRowArea({ errorText: this.errorText })
            ResultCardArea({
              resultRows: this.resultList,
              heroVisible: this.activeMode === 1 && !this.showDetail,
              copiedRowId: this.copiedRowId,
              copyBounceTrigger: this.copyBounceTrigger,
              onOpenDetail: () => { this.openDetail(); },
              onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
            })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 48, bottom: 88 })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .align(Alignment.Top)
        .onScroll((xOffset: number, yOffset: number) => {
          this.handleScrollOffset(yOffset);
        })
        .onScrollEdge((side: Edge) => {
          if (side === Edge.Top) {
            this.showTabBar();
          }
        })

        Scroll() {
          Column() {
            Row() {
              Column() {
                SectionLabel({ labelText: '功能列表' })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Column() {
                SymbolGlyph($r('sys.symbol.gearshape'))
                  .fontSize(18)
                  .fontColor([$r('app.color.text_secondary_color')])
              }
              .width(34)
              .height(34)
              .borderRadius(17)
              .justifyContent(FlexAlign.Center)
              .backgroundColor($r('app.color.card_bg_color'))
              .border({ width: 1, color: $r('app.color.card_border_color') })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
              .margin({ top: 4 })
              .onClick(() => {
                router.pushUrl({ url: 'pages/CardSettings' }).catch((): void => {
                });
              })
            }
            .width('100%')
            Text('长按卡片可拖动调整顺序')
              .fontSize(11)
              .fontColor($r('app.color.text_secondary_color'))
              .width('100%')
              .margin({ top: 8 })
            ForEach(this.funcCardOrder, (page: number) => {
              this.FuncCard(this.getFuncCardTitle(page), this.getFuncCardDesc(page), page, this.getFuncCardIcon(page))
            }, (page: number) => `func_card_${page}`)
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 48, bottom: 88 })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .align(Alignment.Top)
        .onScroll((xOffset: number, yOffset: number) => {
          this.handleScrollOffset(yOffset);
        })
        .onScrollEdge((side: Edge) => {
          if (side === Edge.Top) {
            this.showTabBar();
          }
        })
        .enableScrollInteraction(this.funcDragItem < 0)

        Scroll() {
          Column() {
            Column() {
              Image($r('app.media.foreground'))
                .width(72)
                .height(72)
                .borderRadius(18)
                .margin({ top: 8 })
                .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
              Text('IP 地址计算器')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary_color'))
                .margin({ top: 14 })
              Text(`版本 ${this.appVersion}`)
                .fontSize(12)
                .fontColor($r('app.color.text_secondary_color'))
                .margin({ top: 4 })
              Divider()
                .color($r('app.color.divider_color'))
                .margin({ top: 18, bottom: 18 })
              Text('IP 地址计算器是一款网络工具，计算与转换在本地完成，网络测试功能需联网使用。\n\n· IPv4 子网计算：网络/广播地址、子网掩码与反掩码、可用主机范围、地址类别与二进制\n· IPv6 子网计算：压缩/完整格式、IP 与前缀二进制、地址类型\n· 子网划分：等长划分与按主机数 VLSM 自动规划，逐个子网列出范围与可用数\n· 进制转换：2/8/10/16/32/36 进制互转\n· 端口扫描 / Telnet / TCP Ping：连通性与延迟测试\n· WoL 唤醒：发送 Wake-on-LAN 魔包远程唤醒局域网设备\n· 局域网扫描：并发探测局域网在线设备，联动端口扫描 / Telnet / Ping / WoL\n· IP 查询：多数据源归属地比对\n· 域名解析：A / AAAA 记录查询\n· HTTP 测试：发送自定义 HTTP(S) 请求，查看状态码、响应头与响应体\n· UDP 测试：向目标主机发送 UDP 报文并等待回包\n· 数值转换：数据容量、带宽速率与文本编码（Hex / Unicode / Base64 / URL）互转\n· 证书查询：TLS/SSL 证书详情查询，含主题、签发者、有效期、SAN 与 SHA 指纹\n· Whois 查询：查询域名 / IP / ASN 注册信息，支持自动转介\n· MAC 厂商查询：离线 IEEE OUI 数据库（5 万+ 条）查询网卡厂商\n· 结果一键复制、操作体感反馈')
                .fontSize(13)
                .fontColor($r('app.color.text_secondary_color'))
                .lineHeight(22)
                .width('100%')
            }
            .width('100%')
            .padding(20)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .alignItems(HorizontalAlign.Center)

            Column() {
              Text('打赏支持')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.text_primary_color'))
                .width('100%')
              Text('如果本应用对您有帮助，欢迎请作者喝杯咖啡')
                .fontSize(12)
                .fontColor($r('app.color.text_secondary_color'))
                .width('100%')
                .margin({ top: 4 })
              Row({ space: 16 }) {
                Column({ space: 8 }) {
                  Image($r('app.media.qr_wechat'))
                    .width(124)
                    .height(124)
                    .borderRadius(12)
                    .border({ width: 1, color: $r('app.color.card_border_color') })
                    .backgroundColor($r('app.color.input_bg_color'))
                    .padding(6)
                  Text('微信打赏')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                }
                Column({ space: 8 }) {
                  Image($r('app.media.qr_alipay'))
                    .width(124)
                    .height(124)
                    .borderRadius(12)
                    .border({ width: 1, color: $r('app.color.card_border_color') })
                    .backgroundColor($r('app.color.input_bg_color'))
                    .padding(6)
                  Text('支付宝打赏')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                }
              }
              .margin({ top: 16 })
            }
            .width('100%')
            .padding(20)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .alignItems(HorizontalAlign.Center)
            .margin({ top: 12 })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 48, bottom: 88 })
        }
        .width('100%')
        .height('100%')
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.None)
        .align(Alignment.Top)
        .onScroll((xOffset: number, yOffset: number) => {
          this.handleScrollOffset(yOffset);
        })
        .onScrollEdge((side: Edge) => {
          if (side === Edge.Top) {
            this.showTabBar();
          }
        })
      }
      .width('100%')
      .height('100%')
      .loop(false)
      .indicator(false)
      .index(this.activeMode)
      .curve(Curve.Friction)
      .duration(240)
      .onChange((index: number) => {
        this.switchMode(index);
      })
      .translate({ y: (1 - this.enterProgress) * 36 })
      .opacity(this.enterProgress)
      .animation({ curve: curves.springMotion(0.42, 0.85) })

      Column() {
        Stack({ alignContent: Alignment.Start }) {
          Row()
            .width(78)
            .height(40)
            .borderRadius(20)
            .linearGradient({ angle: 135, colors: [[$r('app.color.gradient_start_color'), 0], [$r('app.color.gradient_end_color'), 1]] })
            .shadow({ radius: 8, color: $r('app.color.button_shadow_color'), offsetY: 4 })
            .translate({ x: this.activeMode * 78 })
            .animation({ curve: curves.springMotion(0.35, 0.8) })
          Row() {
            ModeTabItem({
              itemLabel: 'IPv4',
              itemSelected: this.activeMode === 0,
              onItemClick: () => {
                this.switchMode(0);
              }
            })
            ModeTabItem({
              itemLabel: 'IPv6',
              itemSelected: this.activeMode === 1,
              onItemClick: () => {
                this.switchMode(1);
              }
            })
            ModeTabItem({
              itemLabel: '功能',
              itemSelected: this.activeMode === 2,
              onItemClick: () => {
                this.switchMode(2);
              }
            })
            ModeTabItem({
              itemLabel: '关于',
              itemSelected: this.activeMode === 3,
              onItemClick: () => {
                this.switchMode(3);
              }
            })
          }
        }
        .width(312)
        .height(40)
      }
      .width(320)
      .height(48)
      .padding(4)
      .borderRadius(24)
      .backgroundEffect({ radius: 30, saturation: 1.4, brightness: 1.0, color: $r('app.color.frosted_tint_color'), adaptiveColor: AdaptiveColor.DEFAULT })
      .border({ width: 1, color: $r('app.color.card_border_color') })
      .shadow({ radius: 16, color: $r('app.color.card_shadow_color'), offsetY: -6 })
      .margin({ bottom: 32 })
      .translate({ y: this.tabHideOffset + (1 - this.enterProgress) * 36 })
      .opacity(this.tabBarOpacity * this.enterProgress)
      .animation({ delay: 150, curve: curves.springMotion(0.42, 0.85) })

      if (this.tabHideOffset !== 0) {
        Column() {
          SymbolGlyph($r('sys.symbol.chevron_down'))
            .fontSize(16)
            .fontColor([$r('app.color.text_secondary_color')])
        }
        .width(32)
        .height(32)
        .borderRadius(16)
        .backgroundColor($r('app.color.card_bg_color'))
        .border({ width: 1, color: $r('app.color.card_border_color') })
        .shadow({ radius: 8, color: $r('app.color.card_shadow_color'), offsetY: -4 })
        .justifyContent(FlexAlign.Center)
        .margin({ bottom: 32 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
        .onClick(() => {
          this.showTabBar();
        })
        .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
      }

      ConvPanel({ services: this.panelServices })
      DnsPanel({ services: this.panelServices })
      IpLookupPanel({ services: this.panelServices })
      SplitPanel({ services: this.panelServices })
      ScanPanel({ services: this.panelServices })
      LanPanel({ services: this.panelServices })
      TelnetPanel({ services: this.panelServices })
      PingPanel({ services: this.panelServices })
      WoLPanel({ services: this.panelServices })
      MacLookupPanel({ services: this.panelServices })
      WhoisPanel({ services: this.panelServices })
      UdpPanel({ services: this.panelServices })
      HttpPanel({ services: this.panelServices })
      UnitConvPanel({ services: this.panelServices })
      CertPanel({ services: this.panelServices })
      DetailOverlayArea({
        overlayVisible: this.showDetail,
        resultRows: this.resultList,
        transitionId: 'resultHero',
        copiedRowId: this.copiedRowId,
        copyBounceTrigger: this.copyBounceTrigger,
        onClose: () => { this.closeDetail(); },
        onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
      })
      this.BurstArea()
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.page_bg_color'))
    .linearGradient({ angle: 180, colors: [[$r('app.color.page_bg_top_color'), 0], [$r('app.color.page_bg_color'), 0.45]] })
  }
}
