import { appColor } from '../theme/ThemeManager';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { CalcButtonArea } from '../ui/components/CalcButtonArea';
import { EffectSlider } from '../ui/components/EffectSlider';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { SplitSubnetInfo, buildFlsmSubnets, buildVlsmSubnets } from '../model/SubnetSplit';
import { parseMaskToPrefix } from '../model/Ipv4Subnet';
import { sanitizeIpV4Text, sanitizeDigitsText } from '../model/InputSanitizer';

@Component
export struct SplitPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State splitNetText: string = '192.168.1.0';
  @State splitOrigMaskText: string = '24';
  @State splitMode: number = 0;
  @State splitNewPrefixText: string = '26';
  @State splitNewPrefixSlider: number = 26;
  @State splitSliderMin: number = 25;
  @State splitRenderLimit: number = 64;
  @State splitPreviewText: string = '';
  @State splitHostsText: string = '100, 50, 20';
  @State splitSubnets: SplitSubnetInfo[] = [];
  @State splitSummary: string = '';
  @State errorText: string = '';
  @State shakeOffset: number = 0;
  @State splitNetError: string = '';
  @State splitOrigMaskError: string = '';
  @State splitNewPrefixError: string = '';
  @State splitHostsError: string = '';

  aboutToAppear(): void {
    this.updateSplitPreview();
    this.services.setOpenHandler(1, (): void => {
      this.calculateSplit();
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

  copyRowValue(rowId: string, text: string, tapX: number, tapY: number): void {
    const feedback: CopyFeedback = new CopyFeedback();
    feedback.triggerBurst = (burstX: number, burstY: number): void => {
      this.services.triggerBurst(burstX, burstY);
    };
    performCopy(this.getUIContext(), feedback, rowId, text, tapX, tapY);
  }

  sanitizeHostsText(raw: string): string {
    let result: string = '';
    for (let i: number = 0; i < raw.length; i++) {
      const ch: string = raw.charAt(i);
      if ((ch >= '0' && ch <= '9') || ch === ',' || ch === '，' || ch === ' ') {
        result += ch;
      }
    }
    return result;
  }

  handleSplitNetChange(text: string): void {
    this.splitNetText = sanitizeIpV4Text(text);
    this.calculateSplit();
  }

  handleSplitOrigMaskChange(text: string): void {
    this.splitOrigMaskText = sanitizeIpV4Text(text);
    this.clampSplitNewPrefix();
    this.calculateSplit();
  }

  handleSplitNewPrefixChange(text: string): void {
    this.splitNewPrefixText = sanitizeDigitsText(text);
    const parsed: number = parseInt(this.splitNewPrefixText, 10);
    if (!isNaN(parsed)) {
      this.splitNewPrefixSlider = Math.min(Math.max(parsed, this.splitSliderMin), 32);
    }
    this.calculateSplit();
  }

  handleSplitHostsChange(text: string): void {
    this.splitHostsText = this.sanitizeHostsText(text);
    this.calculateSplit();
  }

  clampSplitNewPrefix(): void {
    const origPrefix: number = parseMaskToPrefix(this.splitOrigMaskText);
    if (origPrefix < 0 || origPrefix >= 32) {
      return;
    }
    const minPrefix: number = origPrefix + 1;
    const current: number = parseInt(this.splitNewPrefixText, 10);
    if (isNaN(current) || current < minPrefix) {
      this.splitNewPrefixText = minPrefix.toString();
    }
    if (this.splitNewPrefixSlider < minPrefix) {
      this.splitNewPrefixSlider = minPrefix;
    }
  }

  setSplitMode(mode: number): void {
    if (this.splitMode === mode) {
      return;
    }
    this.tickHaptic();
    this.splitMode = mode;
    this.calculateSplit();
  }

  updateSplitPreview(): void {
    const origPrefix: number = parseMaskToPrefix(this.splitOrigMaskText);
    this.splitSliderMin = origPrefix >= 0 ? Math.min(origPrefix + 1, 32) : 1;
    const newPrefix: number = parseInt(this.splitNewPrefixText, 10);
    if (origPrefix < 0 || isNaN(newPrefix) || newPrefix <= origPrefix || newPrefix > 32) {
      this.splitPreviewText = `/${this.splitNewPrefixText}`;
      return;
    }
    const subnetCount: number = Math.pow(2, newPrefix - origPrefix);
    const usable: number = newPrefix <= 30 ? Math.pow(2, 32 - newPrefix) - 2 : (newPrefix === 31 ? 2 : 1);
    this.splitPreviewText = `划分为 ${subnetCount} 个子网，每个可用 ${usable} 台`;
  }

  applySplitFieldError(message: string): void {
    if (message.indexOf('网络地址') === 0) {
      this.splitNetError = message;
    } else if (message.indexOf('原前缀') === 0) {
      this.splitOrigMaskError = message;
    } else if (message.indexOf('新前缀') === 0) {
      this.splitNewPrefixError = message;
    } else if (message.indexOf('主机数') === 0) {
      this.splitHostsError = message;
    }
  }

  calculateSplit(): void {
    this.updateSplitPreview();
    const hadFieldError: boolean = this.splitNetError.length > 0 || this.splitOrigMaskError.length > 0 ||
      this.splitNewPrefixError.length > 0 || this.splitHostsError.length > 0;
    this.splitNetError = '';
    this.splitOrigMaskError = '';
    this.splitNewPrefixError = '';
    this.splitHostsError = '';
    if (this.splitNetText.trim().length === 0 || this.splitOrigMaskText.trim().length === 0) {
      this.errorText = '';
      return;
    }
    if (this.splitMode === 0) {
      const newPrefix: number = parseInt(this.splitNewPrefixText, 10);
      if (isNaN(newPrefix)) {
        this.errorText = '';
        return;
      }
      const result = buildFlsmSubnets(this.splitNetText, this.splitOrigMaskText, newPrefix);
      if (result.errorText.length > 0) {
        this.applySplitFieldError(result.errorText);
        if (this.splitNetError.length > 0 || this.splitOrigMaskError.length > 0 ||
          this.splitNewPrefixError.length > 0) {
          if (!hadFieldError) {
            this.shakeInputCard();
          }
          this.errorText = '';
        } else {
          this.setError(result.errorText);
        }
        return;
      }
      this.errorText = '';
      this.splitSubnets = result.subnets;
      this.splitSummary = result.summaryText;
      this.splitRenderLimit = 64;
    } else {
      if (this.splitHostsText.trim().length === 0) {
        this.errorText = '';
        return;
      }
      const result = buildVlsmSubnets(this.splitNetText, this.splitOrigMaskText, this.splitHostsText);
      if (result.errorText.length > 0) {
        this.applySplitFieldError(result.errorText);
        if (this.splitNetError.length > 0 || this.splitOrigMaskError.length > 0 ||
          this.splitHostsError.length > 0) {
          if (!hadFieldError) {
            this.shakeInputCard();
          }
          this.errorText = '';
        } else {
          this.setError(result.errorText);
        }
        return;
      }
      this.errorText = '';
      this.splitSubnets = result.subnets;
      this.splitSummary = result.summaryText;
      this.splitRenderLimit = 64;
    }
  }

  @Builder
  SplitModeChip(chipLabel: string, chipMode: number) {
    Text(chipLabel)
      .fontSize(13)
      .fontWeight(this.splitMode === chipMode ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.splitMode === chipMode ? appColor('primary_color') : appColor('text_secondary_color'))
      .layoutWeight(1)
      .height(34)
      .textAlign(TextAlign.Center)
      .borderRadius(17)
      .backgroundColor(this.splitMode === chipMode ? appColor('card_bg_color') : '#00000000')
      .shadow(this.splitMode === chipMode
        ? { radius: 6, color: appColor('card_border_color'), offsetY: 1 }
        : { radius: 0, color: '#00000000', offsetY: 0 })
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        this.setSplitMode(chipMode);
      })
  }

  subnetBarColor(index: number): string {
    const palette: string[] = ['#3D6BFF', '#7C5CFF', '#0EA5A5', '#F59E0B', '#EF4444'];
    return palette[index % palette.length];
  }

  subnetTagBg(index: number): string {
    const palette: string[] = ['#143D6BFF', '#147C5CFF', '#140EA5A5', '#14F59E0B', '#14EF4444'];
    return palette[index % palette.length];
  }

  subnetIsSpecial(tag: string): number {
    if (tag.indexOf('/31') === 0) {
      return 3;
    }
    if (tag.indexOf('/32') === 0) {
      return 4;
    }
    return -1;
  }

  subnetTag(subnet: SplitSubnetInfo): string {
    if (subnet.hostsNeeded > 0) {
      return `供 ${subnet.hostsNeeded} 台`;
    }
    if (subnet.cidrText.endsWith('/32')) {
      return '/32 单主机';
    }
    if (subnet.cidrText.endsWith('/31')) {
      return '/31 点对点';
    }
    return `可用 ${subnet.usableCount} 台`;
  }

  @Builder
  SplitResultArea() {
    if (this.splitSubnets.length > 0) {
      Column() {
        Row() {
          Text('划分结果')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('text_primary_color'))
          Blank()
          Text(`${this.splitSubnets.length} 个子网`)
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(appColor('primary_color'))
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(9)
            .backgroundColor(appColor('primary_soft_color'))
        }
        .width('100%')
        .margin({ bottom: 6 })

        Text(this.splitSummary)
          .fontSize(11)
          .fontColor(appColor('text_secondary_color'))
          .width('100%')
          .lineHeight(17)

        ForEach(this.splitSubnets.slice(0, this.splitRenderLimit), (subnet: SplitSubnetInfo, index: number) => {
          Row() {
            Row()
              .width(4)
              .height(36)
              .borderRadius(2)
              .backgroundColor(this.subnetBarColor(index))
            Column() {
              Text(subnet.cidrText)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(appColor('text_primary_color'))
                .fontFamily('monospace')
              Text(subnet.rangeText)
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .fontFamily('monospace')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
            .margin({ left: 10 })

            Text(this.subnetTag(subnet))
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.subnetIsSpecial(this.subnetTag(subnet)) >= 0
                ? this.subnetBarColor(this.subnetIsSpecial(this.subnetTag(subnet)))
                : this.subnetBarColor(index))
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(8)
              .backgroundColor(this.subnetIsSpecial(this.subnetTag(subnet)) >= 0
                ? this.subnetTagBg(this.subnetIsSpecial(this.subnetTag(subnet)))
                : this.subnetTagBg(index))
              .margin({ left: 8 })
          }
          .width('100%')
          .padding({ top: 10, bottom: 10, left: 10, right: 10 })
          .borderRadius(14)
          .backgroundColor(appColor('card_bg_color'))
          .border({ width: 1, color: appColor('card_border_color') })
          .shadow({ radius: 8, color: appColor('card_shadow_color'), offsetY: 2 })
          .margin({ top: 7 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
          .onClick((event: ClickEvent) => {
            this.copyRowValue(`split_${subnet.subnetIndex}`, subnet.cidrText, event.windowX, event.windowY);
          })
        }, (subnet: SplitSubnetInfo, index: number) => `${subnet.subnetIndex}_${subnet.cidrText}_${subnet.hostsNeeded}_${index}`)

        if (this.splitRenderLimit < this.splitSubnets.length) {
          Text(`显示更多（剩余 ${this.splitSubnets.length - this.splitRenderLimit} 个）`)
            .fontSize(13)
            .fontColor(appColor('primary_color'))
            .width('100%')
            .height(40)
            .textAlign(TextAlign.Center)
            .borderRadius(12)
            .backgroundColor(appColor('input_bg_color'))
            .margin({ top: 8 })
            .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
            .onClick(() => {
              this.tickHaptic();
              this.splitRenderLimit += 64;
            })
        }
        Text('点击子网卡可复制 CIDR')
          .fontSize(11)
          .fontColor(appColor('text_secondary_color'))
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 10 })
      }
      .width('100%')
      .margin({ top: 14 })
      .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 20 })).animation({ duration: 320, curve: Curve.FastOutSlowIn }))
    }
  }

  build() {
    if (this.funcPage === 1) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '子网划分',
          trailingText: '复制结果',
          onBack: (): void => {
            this.services.closeFuncPage();
          },
          onTrailing: (): void => {
            if (this.splitSubnets.length > 0) {
              let lines: string = '';
              for (let i: number = 0; i < this.splitSubnets.length; i++) {
                const item: SplitSubnetInfo = this.splitSubnets[i];
                lines += `${item.cidrText}  ${item.rangeText}${i < this.splitSubnets.length - 1 ? '\n' : ''}`;
              }
              this.copyRowValue('split_all', lines, -1, -1);
            }
          }
        }) {
          Column() {
            Row() {
              this.SplitModeChip('等长划分', 0)
              this.SplitModeChip('按主机数', 1)
            }
            .width('100%')
            .padding(3)
            .borderRadius(20)
            .backgroundColor(appColor('input_bg_color'))
            .margin({ top: 4, bottom: 12 })

            Column() {
              SectionLabel({ labelText: '网络地址' })
              TextInput({ placeholder: '例如 192.168.1.0', text: this.splitNetText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.splitNetError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                .placeholderColor(appColor('text_secondary_color'))
                .caretColor(appColor('primary_color'))
                .backgroundColor(appColor('input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleSplitNetChange(text);
                })
              InputError({ errorText: this.splitNetError })
              SectionLabel({ labelText: '原前缀长度（0-32 或掩码）' })
              TextInput({ placeholder: '例如 24 或 255.255.255.0', text: this.splitOrigMaskText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.splitOrigMaskError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                .placeholderColor(appColor('text_secondary_color'))
                .caretColor(appColor('primary_color'))
                .backgroundColor(appColor('input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleSplitOrigMaskChange(text);
                })
              InputError({ errorText: this.splitOrigMaskError })
              if (this.splitMode === 0) {
                SectionLabel({ labelText: '新前缀长度（需大于原前缀）' })
                TextInput({ placeholder: '例如 26', text: this.splitNewPrefixText })
                  .width('100%')
                  .height(48)
                  .fontSize(15)
                  .fontColor(this.splitNewPrefixError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                  .placeholderColor(appColor('text_secondary_color'))
                  .caretColor(appColor('primary_color'))
                  .backgroundColor(appColor('input_bg_color'))
                  .borderRadius(12)
                  .padding({ left: 14, right: 14 })
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    this.handleSplitNewPrefixChange(text);
                  })
                InputError({ errorText: this.splitNewPrefixError })
                Row() {
                  Text('拖动滑块快速调整')
                    .fontSize(12)
                    .fontColor(appColor('text_secondary_color'))
                  Text(this.splitPreviewText)
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(appColor('primary_color'))
                    .layoutWeight(1)
                    .textAlign(TextAlign.End)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%')
                .margin({ top: 12 })
                EffectSlider({
                  value: this.splitNewPrefixSlider,
                  min: this.splitSliderMin,
                  max: 32,
                  step: 1,
                  trackThickness: 8,
                  showSteps: true,
                  tipText: `/${this.splitNewPrefixSlider}`,
                  topMargin: 2,
                  onValueChange: (value: number, mode: SliderChangeMode): void => {
                    if (value !== this.splitNewPrefixSlider) {
                      this.tickHaptic();
                    }
                    this.splitNewPrefixSlider = value;
                    this.splitNewPrefixText = value.toString();
                    this.updateSplitPreview();
                    this.calculateSplit();
                  }
                })
              } else {
                SectionLabel({ labelText: '各子网主机数（逗号分隔，最多 16 组）' })
                TextInput({ placeholder: '例如 100, 50, 20', text: this.splitHostsText })
                  .width('100%')
                  .height(48)
                  .fontSize(15)
                  .fontColor(this.splitHostsError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                  .placeholderColor(appColor('text_secondary_color'))
                  .caretColor(appColor('primary_color'))
                  .backgroundColor(appColor('input_bg_color'))
                  .borderRadius(12)
                  .padding({ left: 14, right: 14 })
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    this.handleSplitHostsChange(text);
                  })
                InputError({ errorText: this.splitHostsError })
                Text('按需求从大到小自动规划（VLSM），每组取恰好容纳的最小子网')
                  .fontSize(11)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .margin({ top: 8 })
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor(appColor('card_bg_color'))
            .border({ width: 1, color: appColor('card_border_color') })
            .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
            .translate({ x: this.shakeOffset })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))

            CalcButtonArea({ buttonText: '开始划分', onCalcClick: (): void => { this.calculateSplit(); } })
            ErrorRowArea({ errorText: this.errorText })
            this.SplitResultArea()
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
