import { appColor } from '../theme/ThemeManager';
import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { IpSourceResult, IpDisplayResult, lookupAllSources, buildDisplayResults, getLocalIpAddress, fetchSelfIpv4 } from '../model/IpLookup';
import { IpInsightReport, IpInsightType, IpNativeKind, IpAdviceLevel, IpSceneAdvice, buildIpInsight, buildSceneAdvice } from '../model/IpInsight';
import { StunServerProbeResult, StunMultiProbeResult, probeStunAllServers } from '../model/StunProbe';
import { DnsLeakResult, probeDnsLeak, commonGeoPrefixTokens } from '../model/DnsLeakProbe';
import { RiskSourceResult, fetchAllRiskSources } from '../model/IpRiskScore';
import { sanitizeIpV4Text, validateIpInput, validateCompleteIp } from '../model/InputSanitizer';

@Component
export struct IpLookupPanel {
  @Consume('funcPage') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State ipTab: number = 0;
  @State ipSourceExpanded: boolean = false;
  @State ipLookupText: string = '';
  @State ipLooking: boolean = false;
  @State localIpText: string = '';
  @State ipDisplayResults: IpDisplayResult[] = [];
  @State ipInsight: IpInsightReport | null = null;
  @State sceneAdvices: IpSceneAdvice[] = [];
  @State insightLoading: boolean = false;
  @State ipLookupError: string = '';
  @State stunChecking: boolean = false;
  @State stunMulti: StunMultiProbeResult | null = null;
  @State httpExitIp: string = '';
  @State stunVerdict: string = '';
  @State stunVerdictLevel: number = 0;
  @State dnsLeak: DnsLeakResult | null = null;
  @State dnsChecking: boolean = false;
  @State riskSources: RiskSourceResult[] = [];
  @State riskChecking: boolean = false;
  @State errorText: string = '';
  @State shakeOffset: number = 0;
  @State copiedRowId: string = '';

  aboutToAppear(): void {
    this.services.setOpenHandler(7, (): void => {
      this.refreshLocalIp();
    });
    if (this.panelEmbed) {
      this.refreshLocalIp();
    }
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
    this.ipInsight = null;
    this.sceneAdvices = [];
    this.insightLoading = true;
    this.riskSources = [];
    this.riskChecking = true;
    buildIpInsight(ip).then((report: IpInsightReport): void => {
      this.insightLoading = false;
      this.ipInsight = report;
      this.sceneAdvices = report.scenes;
      this.fetchRiskFor(report.queryIp);
    }).catch((): void => {
      this.insightLoading = false;
      this.ipInsight = null;
      this.sceneAdvices = [];
      if (ip.length > 0) {
        this.fetchRiskFor(ip);
      } else {
        fetchSelfIpv4().then((selfIp: string): void => {
          this.fetchRiskFor(selfIp);
        }).catch((): void => {
          this.riskChecking = false;
        });
      }
    });
    this.startStunCheck();
    this.dnsLeak = null;
    this.dnsChecking = true;
    probeDnsLeak().then((result: DnsLeakResult): void => {
      this.dnsChecking = false;
      this.dnsLeak = result;
    }).catch((): void => {
      this.dnsChecking = false;
      this.dnsLeak = null;
    });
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

  nativeBadgeText(nativeKind: IpNativeKind): string {
    if (nativeKind === IpNativeKind.NATIVE) {
      return '原生 IP';
    }
    if (nativeKind === IpNativeKind.NON_NATIVE) {
      return '非原生 IP';
    }
    return '原生性未知';
  }

  nativeBadgeColor(nativeKind: IpNativeKind): ResourceColor {
    if (nativeKind === IpNativeKind.NATIVE) {
      return appColor('success_text_color');
    }
    if (nativeKind === IpNativeKind.NON_NATIVE) {
      return appColor('warn_text_color');
    }
    return appColor('text_secondary_color');
  }

  nativeBadgeBg(nativeKind: IpNativeKind): ResourceColor {
    if (nativeKind === IpNativeKind.NATIVE) {
      return appColor('success_soft_color');
    }
    if (nativeKind === IpNativeKind.NON_NATIVE) {
      return appColor('warn_soft_color');
    }
    return appColor('neutral_soft_color');
  }

  ipTypeBadgeColor(ipType: IpInsightType): ResourceColor {
    if (ipType === IpInsightType.DATACENTER) {
      return appColor('warn_text_color');
    }
    if (ipType === IpInsightType.MOBILE) {
      return appColor('primary_color');
    }
    if (ipType === IpInsightType.RESIDENTIAL) {
      return appColor('success_text_color');
    }
    return appColor('text_secondary_color');
  }

  ipTypeBadgeBg(ipType: IpInsightType): ResourceColor {
    if (ipType === IpInsightType.DATACENTER) {
      return appColor('warn_soft_color');
    }
    if (ipType === IpInsightType.MOBILE) {
      return appColor('primary_soft_color');
    }
    if (ipType === IpInsightType.RESIDENTIAL) {
      return appColor('success_soft_color');
    }
    return appColor('neutral_soft_color');
  }

  adviceTextColor(level: IpAdviceLevel): ResourceColor {
    if (level === IpAdviceLevel.RECOMMENDED) {
      return appColor('success_text_color');
    }
    if (level === IpAdviceLevel.NOT_RECOMMENDED) {
      return appColor('error_text_color');
    }
    return appColor('warn_text_color');
  }

  @Builder
  InfoLine(lineLabel: string, lineValue: string) {
    Row() {
      Text(lineLabel)
        .fontSize(12)
        .fontColor(appColor('text_secondary_color'))
      Blank()
      Text(lineValue.length > 0 ? lineValue : '-')
        .fontSize(13)
        .fontColor(appColor('text_primary_color'))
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

  stunVerdictColor(): ResourceColor {
    if (this.stunVerdictLevel === 2) {
      return appColor('success_text_color');
    }
    if (this.stunVerdictLevel === 1) {
      return appColor('warn_text_color');
    }
    return appColor('error_text_color');
  }

  startStunCheck(): void {
    if (this.stunChecking) {
      return;
    }
    this.stunChecking = true;
    this.stunMulti = null;
    this.httpExitIp = '';
    this.stunVerdict = '';
    this.stunVerdictLevel = 0;
    probeStunAllServers().then((multi: StunMultiProbeResult): Promise<string> => {
      this.stunMulti = multi;
      return fetchSelfIpv4();
    }).then((httpIp: string): void => {
      this.stunChecking = false;
      this.httpExitIp = httpIp.length > 0 ? httpIp : '未获取到';
      const multi: StunMultiProbeResult | null = this.stunMulti;
      if (multi === null) {
        this.stunVerdict = 'STUN 探测失败，无法完成出口比对';
        this.stunVerdictLevel = 0;
        return;
      }
      if (multi.okCount === 0) {
        this.stunVerdict = '所有 STUN 服务器均探测失败，UDP 3478 可能被拦截';
        this.stunVerdictLevel = 0;
        return;
      }
      if (httpIp.length === 0) {
        this.stunVerdict = 'HTTP 出口未获取到，无法完成出口比对';
        this.stunVerdictLevel = 0;
        return;
      }
      const exits: string[] = multi.distinctIps;
      if (exits.length > 1) {
        this.stunVerdict = `检测到 ${exits.length} 个不同 UDP 出口：不同 STUN 服务器返回不同出口 IP，可能存在按目的地分流或多重 NAT`;
        this.stunVerdictLevel = 1;
        return;
      }
      if (exits[0] === httpIp) {
        this.stunVerdict = '未检测到泄露：所有 STUN 服务器出口一致，且与 HTTP 出口一致';
        this.stunVerdictLevel = 2;
      } else {
        this.stunVerdict = '检测到出口不一致：UDP 与 HTTP 走不同出口，可能存在代理分流或多重 NAT';
        this.stunVerdictLevel = 1;
      }
    }).catch((error: BusinessError): void => {
      this.stunChecking = false;
      this.stunVerdict = `检测失败：${error.message}`;
      this.stunVerdictLevel = 0;
    });
  }

  fetchRiskFor(targetIp: string): void {
    if (targetIp.length === 0 || targetIp === '—') {
      this.riskChecking = false;
      return;
    }
    fetchAllRiskSources(targetIp).then((sources: RiskSourceResult[]): void => {
      this.riskChecking = false;
      this.riskSources = sources;
      this.rebuildScenes();
    }).catch((): void => {
      this.riskChecking = false;
      this.riskSources = [];
    });
  }

  rebuildScenes(): void {
    const report: IpInsightReport | null = this.ipInsight;
    if (report === null) {
      return;
    }
    let abuseScore: number = -1;
    let sum: number = 0;
    let count: number = 0;
    for (let i: number = 0; i < this.riskSources.length; i++) {
      const src: RiskSourceResult = this.riskSources[i];
      if (src.errorText.length === 0 && src.riskScore >= 0) {
        sum += src.riskScore;
        count++;
        if (src.sourceName === 'AbuseIPDB') {
          abuseScore = src.riskScore;
        }
      }
    }
    const externalRisk: number = count > 0 ? Math.round(sum / count) : -1;
    this.sceneAdvices = buildSceneAdvice(report.ipType, report.proxyTagged,
      report.nativeKind, report.geoCountryCode, abuseScore, externalRisk);
  }

  finalRiskScore(): number {
    const report: IpInsightReport | null = this.ipInsight;
    if (report === null) {
      return -1;
    }
    let total: number = report.riskScore;
    let count: number = 1;
    for (let i: number = 0; i < this.riskSources.length; i++) {
      const src: RiskSourceResult = this.riskSources[i];
      if (src.errorText.length === 0 && src.riskScore >= 0) {
        total += src.riskScore;
        count++;
      }
    }
    return Math.round(total / count);
  }

  riskSourceValueText(src: RiskSourceResult): string {
    if (src.riskScore >= 0) {
      const detail: string = src.detailText.length > 0 ? `（${src.detailText}）` : '';
      return `${src.riskScore} / 100${detail}`;
    }
    if (!src.configured) {
      return '未配置 key';
    }
    if (src.errorText.toLowerCase().includes('insufficient credits')) {
      return '本月额度用尽，月初自动重置';
    }
    return '不可用';
  }

  riskScoreColor(score: number): ResourceColor {
    if (score >= 0 && score <= 24) {
      return appColor('success_text_color');
    }
    if (score >= 60) {
      return appColor('error_text_color');
    }
    return appColor('warn_text_color');
  }

  riskScoreLabel(score: number): string {
    if (score >= 0 && score <= 24) {
      return '低风险';
    }
    if (score >= 60) {
      return '高风险';
    }
    return '中风险';
  }

  dnsVerdictLevelOf(): number {
    const r: DnsLeakResult | null = this.dnsLeak;
    if (r === null || r.errorText.length > 0) {
      return 0;
    }
    if (r.dnsGeo.length === 0 || r.clientGeo.length === 0) {
      return 1;
    }
    const common: number = commonGeoPrefixTokens(r.dnsGeo, r.clientGeo);
    if (common === 0) {
      return 1;
    }
    if (r.ednsIp.length > 0 && r.ednsGeo.length > 0
      && commonGeoPrefixTokens(r.ednsGeo, r.clientGeo) === 0) {
      return 1;
    }
    return 2;
  }

  dnsVerdictColorOf(): ResourceColor {
    const level: number = this.dnsVerdictLevelOf();
    if (level === 2) {
      return appColor('success_text_color');
    }
    if (level === 1) {
      return appColor('warn_text_color');
    }
    return appColor('error_text_color');
  }

  dnsVerdictTextOf(): string {
    const r: DnsLeakResult | null = this.dnsLeak;
    if (r === null) {
      return '';
    }
    if (r.errorText.length > 0) {
      return r.errorText;
    }
    if (r.dnsGeo.length === 0 || r.clientGeo.length === 0) {
      return '已获取出口 IP，但归属信息不足，无法判断地区一致性';
    }
    const common: number = commonGeoPrefixTokens(r.dnsGeo, r.clientGeo);
    const ednsMismatch: boolean = r.ednsIp.length > 0 && r.ednsGeo.length > 0
      && commonGeoPrefixTokens(r.ednsGeo, r.clientGeo) === 0;
    if (common === 0) {
      return 'DNS 解析出口与 HTTP 出口不在同一地区：若正在使用 VPN，说明 DNS 请求绕过了隧道（DNS 泄露）；否则多为公共 DNS 或分流规则所致';
    }
    if (ednsMismatch) {
      return 'DNS 与 HTTP 出口同地区，但 EDNS 携带的子网归属不同，可能暴露真实位置';
    }
    return 'DNS 解析出口与 HTTP 出口同地区，未发现 DNS 泄露迹象';
  }

  flagUrlOf(code: string): string {
    return `https://flagcdn.com/w160/${code.toLowerCase()}.png`;
  }

  @Builder
  CountryInfoLine(lineLabel: string, lineValue: string, flagCode: string) {
    Row() {
      Text(lineLabel)
        .fontSize(12)
        .fontColor(appColor('text_secondary_color'))
      Blank()
      Row({ space: 6 }) {
        if (flagCode.length === 2) {
          Image(this.flagUrlOf(flagCode))
            .width(20)
            .height(14)
            .borderRadius(2)
            .objectFit(ImageFit.Cover)
            .draggable(false)
        }
        Text(lineValue.length > 0 ? lineValue : '-')
          .fontSize(13)
          .fontColor(appColor('text_primary_color'))
          .fontFamily('monospace')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '55%' })
      }
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      if (lineValue.length > 0) {
        this.copyRowValue(`country_${lineLabel}`, lineValue, -1, -1);
      }
    })
  }

  @Builder
  InsightBadge(badgeText: string, badgeTextColor: ResourceColor, badgeBgColor: ResourceColor) {
    Text(badgeText)
      .fontSize(11)
      .fontWeight(FontWeight.Medium)
      .fontColor(badgeTextColor)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
      .borderRadius(9)
      .backgroundColor(badgeBgColor)
  }

  @Builder
  SceneAdviceRow(scene: IpSceneAdvice) {
    Row() {
      Text(scene.sceneName)
        .fontSize(12)
        .fontColor(appColor('text_secondary_color'))
      Blank()
      Text(scene.adviceText)
        .fontSize(12)
        .fontColor(this.adviceTextColor(scene.adviceLevel))
    }
    .width('100%')
    .padding({ top: 6, bottom: 6 })
  }

  firstDisplay(): IpDisplayResult | null {
    for (let i: number = 0; i < this.ipDisplayResults.length; i++) {
      if (this.ipDisplayResults[i].info !== null) {
        return this.ipDisplayResults[i];
      }
    }
    return null;
  }

  heroCity(): string {
    const item: IpDisplayResult | null = this.firstDisplay();
    if (item !== null && item.info !== null) {
      const region: string = item.info.region;
      const city: string = item.info.city;
      if (region.length > 0 && city.length > 0 && region !== city) {
        return `${region} · ${city}`;
      }
      if (city.length > 0) {
        return city;
      }
      if (region.length > 0) {
        return region;
      }
      if (item.info.country.length > 0) {
        return item.info.country;
      }
      return item.info.query;
    }
    return this.ipInsight !== null ? this.ipInsight.queryIp : '—';
  }

  heroIsp(): string {
    const item: IpDisplayResult | null = this.firstDisplay();
    const isp: string = item !== null ? item.ispText : '';
    const asText: string = this.ipInsight !== null ? this.ipInsight.asText : '';
    if (isp.length > 0 && asText.length > 0) {
      return `${isp} · ${asText}`;
    }
    if (isp.length > 0) {
      return isp;
    }
    return asText;
  }

  sourceShortName(name: string): string {
    const upper: string = name.toUpperCase();
    if (upper.indexOf('ABUSE') >= 0) {
      return 'AB';
    }
    if (upper.indexOf('IPQS') >= 0 || upper.indexOf('IPQUALITY') >= 0) {
      return 'IQ';
    }
    if (upper.indexOf('PROXY') >= 0) {
      return 'PX';
    }
    return name.substring(0, 2).toUpperCase();
  }

  sourceIconBg(idx: number): string {
    const palette: string[] = ['#1AEF4444', '#1A3D6BFF', '#1A0EA5A5'];
    return palette[idx % palette.length];
  }

  sourceIconColor(idx: number): string {
    const palette: string[] = ['#DC3545', '#3D6BFF', '#0B8A8A'];
    return palette[idx % palette.length];
  }

  riskSourceDesc(src: RiskSourceResult): string {
    if (src.errorText.length > 0) {
      return src.errorText;
    }
    return src.detailText.length > 0 ? src.detailText : '暂无描述';
  }

  riskMeterWidth(score: number): string {
    if (score <= 0) {
      return '4%';
    }
    const clamped: number = Math.min(100, score);
    return `${clamped}%`;
  }

  adviceBg(level: number): string {
    if (level === 2) {
      return appColor('success_soft_color');
    }
    if (level === 0) {
      return appColor('danger_soft_color');
    }
    return appColor('warn_soft_color');
  }

  @Builder
  ConclusionHero() {
    Column() {
      Row() {
        Column() {
          Flex({ wrap: FlexWrap.Wrap }) {
            if (this.ipInsight !== null) {
              this.InsightBadge(this.ipInsight.ipTypeText,
                this.ipTypeBadgeColor(this.ipInsight.ipType),
                this.ipTypeBadgeBg(this.ipInsight.ipType))
              this.InsightBadge(this.nativeBadgeText(this.ipInsight.nativeKind),
                this.nativeBadgeColor(this.ipInsight.nativeKind),
                this.nativeBadgeBg(this.ipInsight.nativeKind))
              if (this.ipInsight.proxyTagged) {
                this.InsightBadge('代理 / VPN', appColor('error_text_color'), appColor('danger_soft_color'))
              }
            }
          }
          .width('100%')
          Text(this.heroCity())
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('text_primary_color'))
            .width('100%')
            .margin({ top: 8 })
          Text(this.heroIsp())
            .fontSize(12)
            .fontColor(appColor('text_secondary_color'))
            .width('100%')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: 5 })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Stack() {
          Progress({ value: this.finalRiskScore() < 0 ? 0 : this.finalRiskScore(), total: 100, type: ProgressType.Ring })
            .width(74)
            .height(74)
            .color(this.riskScoreColor(this.finalRiskScore()))
            .backgroundColor(appColor('slider_track_color'))
            .style({ strokeWidth: 7 })
          Column() {
            Text(this.finalRiskScore() >= 0 ? `${this.finalRiskScore()}` : '…')
              .fontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.riskScoreColor(this.finalRiskScore()))
            Text(this.finalRiskScore() >= 0 ? this.riskScoreLabel(this.finalRiskScore()) : '检测中')
              .fontSize(9)
              .fontColor(appColor('text_secondary_color'))
          }
        }
        .margin({ left: 12 })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .padding(16)
    .borderRadius(18)
    .backgroundColor(appColor('card_bg_color'))
    .border({ width: 1, color: appColor('card_border_color') })
    .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
    .margin({ top: 12 })
  }

  @Builder
  RiskSourceRow(src: RiskSourceResult, idx: number) {
    Row() {
      Text(this.sourceShortName(src.sourceName))
        .fontSize(11)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.sourceIconColor(idx))
        .width(34)
        .height(34)
        .textAlign(TextAlign.Center)
        .borderRadius(10)
        .backgroundColor(this.sourceIconBg(idx))
      Column() {
        Text(src.sourceName)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(appColor('text_primary_color'))
        Text(this.riskSourceDesc(src))
          .fontSize(11)
          .fontColor(appColor('text_secondary_color'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .margin({ top: 2 })
        Stack({ alignContent: Alignment.Start }) {
          Row()
            .width('100%')
            .height(4)
            .borderRadius(2)
            .backgroundColor(appColor('slider_track_color'))
          Row()
            .width(src.riskScore < 0 ? '4%' : this.riskMeterWidth(src.riskScore))
            .height(4)
            .borderRadius(2)
            .backgroundColor(this.riskScoreColor(src.riskScore))
        }
        .width('100%')
        .height(4)
        .margin({ top: 6 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 10 })
      Text(src.riskScore >= 0 ? src.riskScore.toString() : '—')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.riskScoreColor(src.riskScore))
        .margin({ left: 8 })
    }
    .width('100%')
    .padding({ top: 7, bottom: 7 })
    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
    .onClick(() => {
      const value: string = src.riskScore >= 0 ? src.riskScore.toString() : this.riskSourceValueText(src);
      this.copyRowValue(`risk_${src.sourceName}`, value, -1, -1);
    })
  }

  @Builder
  SceneAdviceChip(scene: IpSceneAdvice) {
    Column() {
      Text(scene.sceneName)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.adviceTextColor(scene.adviceLevel))
      Text(scene.adviceText)
        .fontSize(10)
        .fontColor(this.adviceTextColor(scene.adviceLevel))
        .margin({ top: 2 })
    }
    .padding({ left: 10, right: 10, top: 7, bottom: 7 })
    .borderRadius(12)
    .backgroundColor(this.adviceBg(scene.adviceLevel))
    .margin({ right: 8, bottom: 8 })
  }

  @Builder
  IpTabBar() {
    Column() {
      Row() {
        ForEach(['概览', '风控分', '泄露检测'], (title: string, idx: number) => {
          Column() {
            Text(title)
              .fontSize(13)
              .fontWeight(this.ipTab === idx ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.ipTab === idx ? appColor('primary_color') : appColor('text_secondary_color'))
            Row()
              .width(20)
              .height(3)
              .borderRadius(2)
              .backgroundColor(this.ipTab === idx ? appColor('primary_color') : '#00000000')
              .margin({ top: 6 })
          }
          .layoutWeight(1)
          .onClick(() => {
            this.ipTab = idx;
          })
        }, (title: string, idx: number) => `${title}_${idx}`)
      }
      .width('100%')
      Row()
        .width('100%')
        .height(1)
        .backgroundColor(appColor('divider_color'))
    }
    .width('100%')
    .margin({ bottom: 8 })
  }

  build() {
    if (this.funcPage === 7) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'IP 查询',
          trailingText: '复制报告',
          onBack: (): void => {
            this.services.closeFuncPage();
          },
          onTrailing: (): void => {
            let report: string = '';
            for (let i: number = 0; i < this.ipDisplayResults.length; i++) {
              const item: IpDisplayResult = this.ipDisplayResults[i];
              if (item.info !== null) {
                report += `${item.info.query} ${item.info.country} ${item.info.region} ${item.info.city} ${item.ispText}\n`;
              }
            }
            if (report.length > 0) {
              this.copyRowValue('lookup_report', report, -1, -1);
            }
          }
        }) {
          Column() {
            Row({ space: 8 }) {
              TextInput({ placeholder: '输入 IP 地址，如 8.8.8.8', text: this.ipLookupText })
                .layoutWeight(1)
                .height(46)
                .fontSize(14)
                .fontColor(this.ipLookupError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                .placeholderColor(appColor('text_secondary_color'))
                .caretColor(appColor('primary_color'))
                .backgroundColor(appColor('card_bg_color'))
                .border({ width: 1, color: appColor('card_border_color') })
                .borderRadius(14)
                .padding({ left: 14, right: 14 })
                .onChange((text: string) => {
                  this.handleIpLookupChange(text);
                })
              Button() {
                if (this.ipLooking) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                } else {
                  SymbolGlyph($r('sys.symbol.magnifyingglass'))
                    .fontSize(18)
                    .fontColor([Color.White])
                }
              }
                .width(46)
                .height(46)
                .borderRadius(14)
                .linearGradient({ angle: 135, colors: [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]] })
                .shadow({ radius: 8, color: appColor('button_shadow_color'), offsetY: 4 })
                .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
                .enabled(!this.ipLooking)
                .onClick(() => {
                  this.startIpLookup();
                })
            }
            .width('100%')
            .margin({ top: 4 })
            InputError({ errorText: this.ipLookupError })
            Row({ space: 6 }) {
              Text(`本机内网 IP  ${this.localIpText.length > 0 ? this.localIpText : '获取中…'}`)
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.arrow_clockwise'))
                .fontSize(14)
                .fontColor([appColor('text_secondary_color')])
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
                .onClick(() => {
                  this.tickHaptic();
                  this.localIpText = '';
                  this.refreshLocalIp();
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .margin({ top: 8 })
            ErrorRowArea({ errorText: this.errorText })
            if (this.ipDisplayResults.length > 0 || this.ipInsight !== null) {
              this.ConclusionHero()
            }
            if (this.ipDisplayResults.length > 0) {
              ForEach(this.ipDisplayResults, (item: IpDisplayResult) => {
                Column() {
                  Text(item.title)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(appColor('primary_color'))
                    .width('100%')
                    .margin({ bottom: item.subtitle.length > 0 ? 2 : 4 })
                  if (item.subtitle.length > 0) {
                    Text(item.subtitle)
                      .fontSize(11)
                      .fontColor(appColor('text_secondary_color'))
                      .width('100%')
                      .margin({ bottom: 4 })
                  }
                  if (item.info !== null) {
                    this.InfoLine('IP 地址', item.info.query)
                    this.CountryInfoLine('国家 / 地区', item.info.country, item.info.countryCode)
                    this.InfoLine('省份', item.info.region)
                    this.InfoLine('城市', item.info.city)
                    this.InfoLine('运营商', item.ispText)
                    this.InfoLine('时区', item.timezoneText)
                  } else {
                    Text(`查询失败：${item.detailText}`)
                      .fontSize(12)
                      .fontColor(appColor('error_text_color'))
                      .width('100%')
                  }
                }
                .width('100%')
                .padding(12)
                .borderRadius(16)
                .backgroundColor(appColor('card_bg_color'))
                .border({ width: 1, color: appColor('card_border_color') })
                .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
                .margin({ top: 12 })
                .alignItems(HorizontalAlign.Start)
              }, (item: IpDisplayResult, index: number) => `${index}_${item.title}`)
            }
            if (this.insightLoading || this.stunChecking || this.dnsChecking || this.riskChecking) {
              Row({ space: 6 }) {
                LoadingProgress()
                  .width(14)
                  .height(14)
                  .color(appColor('primary_color'))
                Text('正在解读 IP 质量并检测出口泄露…')
                  .fontSize(12)
                  .fontColor(appColor('text_secondary_color'))
              }
              .width('100%')
              .margin({ top: 12 })
            }
            if (this.ipInsight !== null || this.stunMulti !== null || this.stunVerdict.length > 0
              || this.dnsLeak !== null) {
              Column() {
                if (this.ipInsight !== null) {
                  this.IpTabBar()
                }
                if (this.ipInsight !== null && this.ipTab === 0) {
                  Flex({ wrap: FlexWrap.Wrap }) {
                    this.InsightBadge(this.ipInsight.ipTypeText,
                      this.ipTypeBadgeColor(this.ipInsight.ipType),
                      this.ipTypeBadgeBg(this.ipInsight.ipType))
                    this.InsightBadge(this.nativeBadgeText(this.ipInsight.nativeKind),
                      this.nativeBadgeColor(this.ipInsight.nativeKind),
                      this.nativeBadgeBg(this.ipInsight.nativeKind))
                    if (this.ipInsight.proxyTagged) {
                      this.InsightBadge('代理 / VPN',
                        appColor('error_text_color'),
                        appColor('danger_soft_color'))
                    }
                  }
                  .width('100%')
                  this.InfoLine('ASN', this.ipInsight.asText)
                  this.InfoLine('IP 范围', this.ipInsight.ipRangeText)
                  this.InfoLine('IP 注册地', this.ipInsight.registeredCountry.length > 0
                    ? this.ipInsight.registeredCountry : '—')
                  this.InfoLine('反向解析', this.ipInsight.reverseDns)
                  Text(this.ipInsight.ipTypeDesc)
                    .fontSize(12)
                    .fontColor(appColor('text_secondary_color'))
                    .width('100%')
                    .margin({ top: 6 })
                  Text(this.ipInsight.nativeDesc)
                    .fontSize(12)
                    .fontColor(appColor('text_secondary_color'))
                    .width('100%')
                    .margin({ top: 4 })
                  Text(this.ipInsight.riskSummary)
                    .fontSize(12)
                    .fontColor(appColor('text_secondary_color'))
                    .width('100%')
                    .margin({ top: 4 })
                }
                if (this.ipInsight !== null && this.ipTab === 1) {
                  Row() {
                    Text('综合风控分')
                      .fontSize(12)
                      .fontColor(appColor('text_secondary_color'))
                    Blank()
                    Text(this.finalRiskScore() >= 0 ? this.finalRiskScore().toString() : '…')
                      .fontSize(24)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.riskScoreColor(this.finalRiskScore()))
                    Text(` / 100 ${this.riskScoreLabel(this.finalRiskScore())}`)
                      .fontSize(12)
                      .fontColor(this.riskScoreColor(this.finalRiskScore()))
                  }
                  .width('100%')
                  .padding({ top: 2, bottom: 4 })
                  if (this.riskSources.length > 0) {
                    ForEach(this.riskSources, (src: RiskSourceResult, idx: number) => {
                      this.RiskSourceRow(src, idx)
                    }, (src: RiskSourceResult, idx: number) => `${src.sourceName}_${src.riskScore}_${src.detailText}_${src.errorText}_${idx}`)
                  }
                  Divider()
                    .color(appColor('divider_color'))
                    .margin({ top: 8, bottom: 6 })
                  Text('场景建议')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(appColor('text_primary_color'))
                    .width('100%')
                    .margin({ bottom: 2 })
                  Flex({ wrap: FlexWrap.Wrap }) {
                    ForEach(this.sceneAdvices, (scene: IpSceneAdvice) => {
                      this.SceneAdviceChip(scene)
                    }, (scene: IpSceneAdvice) => `${scene.sceneName}_${scene.adviceLevel}_${scene.adviceText}`)
                  }
                  .width('100%')
                  .margin({ top: 4 })
                }
                if (this.ipInsight === null || this.ipTab === 2) {
                  if (this.stunMulti !== null || this.httpExitIp.length > 0 || this.stunVerdict.length > 0) {
                    Text('出口比对（UDP / HTTP，原理同浏览器 WebRTC 泄露检测）')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(appColor('text_primary_color'))
                      .width('100%')
                      .margin({ bottom: 2 })
                    if (this.stunMulti !== null) {
                      ForEach(this.stunMulti.servers, (server: StunServerProbeResult) => {
                        this.InfoLine(server.host, server.stunIp.length > 0 ? server.stunIp : '探测失败')
                      }, (server: StunServerProbeResult) => `${server.host}_${server.stunIp}_${server.errorText}`)
                    }
                    if (this.httpExitIp.length > 0) {
                      this.InfoLine('HTTP 出口', this.httpExitIp)
                    }
                    if (this.stunVerdict.length > 0) {
                      Text(this.stunVerdict)
                        .fontSize(12)
                        .fontColor(this.stunVerdictColor())
                        .width('100%')
                        .margin({ top: 6 })
                    }
                  }
                  if (this.dnsLeak !== null) {
                    Divider()
                      .color(appColor('divider_color'))
                      .margin({ top: 10, bottom: 6 })
                    Text('DNS 泄露检测（解析出口归属比对，原理同 dnsleaktest.com）')
                      .fontSize(12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(appColor('text_primary_color'))
                      .width('100%')
                      .margin({ bottom: 2 })
                    if (this.dnsLeak.errorText.length > 0) {
                      Text(this.dnsLeak.errorText)
                        .fontSize(12)
                        .fontColor(appColor('error_text_color'))
                        .width('100%')
                        .margin({ top: 6 })
                    } else {
                      this.InfoLine('DNS 解析出口', this.dnsLeak.dnsIp)
                      this.InfoLine('解析出口归属', this.dnsLeak.dnsGeo)
                      if (this.dnsLeak.ednsIp.length > 0) {
                        this.InfoLine('EDNS 子网', this.dnsLeak.ednsIp)
                      }
                      this.InfoLine('HTTP 出口归属', this.dnsLeak.clientGeo)
                      Text(this.dnsVerdictTextOf())
                        .fontSize(12)
                        .fontColor(this.dnsVerdictColorOf())
                        .width('100%')
                        .margin({ top: 6 })
                    }
                  }
                  if (this.ipInsight !== null && this.stunMulti === null && this.httpExitIp.length === 0
                    && this.stunVerdict.length === 0 && this.dnsLeak === null) {
                    Text('泄露检测结果尚未返回或不可用')
                      .fontSize(12)
                      .fontColor(appColor('text_secondary_color'))
                      .width('100%')
                      .margin({ top: 6 })
                  }
                }
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor(appColor('card_bg_color'))
              .border({ width: 1, color: appColor('card_border_color') })
              .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
              .margin({ top: 12 })
              .alignItems(HorizontalAlign.Start)
            }
            Column({ space: 8 }) {
              Row({ space: 8 }) {
                Text('数据说明')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(appColor('primary_color'))
                Text('归属与风控信息仅供参考')
                  .fontSize(11)
                  .fontColor(appColor('text_secondary_color'))
                  .layoutWeight(1)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.ipSourceExpanded ? '收起' : '查看来源')
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(appColor('primary_color'))
                SymbolGlyph(this.ipSourceExpanded ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
                  .fontSize(10)
                  .fontColor([appColor('primary_color')])
              }
              .width('100%')
              .height(28)
              .onClick(() => {
                this.ipSourceExpanded = !this.ipSourceExpanded;
              })
              if (this.ipSourceExpanded) {
                Text('归属数据来自 太平洋 whois / 百度 / ip-api.com / ipinfo.io；解读与检测数据来自 ip-api.com / stat.ripe.net / edns.ip-api.com / proxycheck.io / AbuseIPDB / IPQualityScore / STUN 服务器（cloudflare / bilibili / miwifi / qq），仅供参考')
                  .fontSize(11)
                  .lineHeight(17)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
              }
            }
            .width('100%')
            .margin({ top: 6 })
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
