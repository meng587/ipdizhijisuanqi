import { appColor } from '../theme/ThemeManager';
import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { EmbeddedActionSheet } from '../ui/components/EmbeddedActionSheet';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { PortScanner, ScanPortResult, COMMON_SCAN_PORTS } from '../model/PortScanner';
import {
  sanitizeHostText,
  sanitizeDigitsText,
  validateHostInput,
  validateCompleteHost,
  validatePortInput
} from '../model/InputSanitizer';

@Component
export struct ScanPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State scanHostText: string = '';
  @State scanMode: number = 0;
  @State scanStartText: string = '1';
  @State scanEndText: string = '1024';
  @State scanRunning: boolean = false;
  @State scanDoneCount: number = 0;
  @State scanTotalCount: number = 0;
  @State scanResults: ScanPortResult[] = [];
  @State scanOpenCount: number = 0;
  @State scanActionVisible: boolean = false;
  @State scanEmbedVisible: boolean = false;
  @State scanActionPort: number = 0;
  @State scanHostError: string = '';
  @State scanPortRangeError: string = '';
  @State errorText: string = '';
  portScanner: PortScanner = new PortScanner();

  onFuncPageChange(): void {
    if (this.funcPage !== 3) {
      this.scanActionVisible = false;
      this.scanEmbedVisible = false;
    }
  }

  openScanAction(port: number): void {
    this.tickHaptic();
    this.scanActionPort = port;
    if (this.panelEmbed) {
      this.scanEmbedVisible = true;
    } else {
      this.scanActionVisible = true;
    }
  }

  closeScanAction(): void {
    this.scanActionVisible = false;
    this.scanEmbedVisible = false;
  }

  aboutToAppear(): void {
    this.services.setCancelHandler(3, (): void => {
      this.portScanner.cancel();
    });
    this.services.openScanWith = (host: string): void => {
      this.tickHaptic();
      this.portScanner.cancel();
      this.scanRunning = false;
      this.scanHostText = host;
      this.scanHostError = '';
      this.scanPortRangeError = '';
      this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, (): void => {
        this.funcPage = 3;
      });
    };
  }

  aboutToDisappear(): void {
    this.portScanner.cancel();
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

  copyRowValue(rowId: string, text: string, tapX: number, tapY: number): void {
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, rowId, text, tapX, tapY);
  }

  handleScanHostChange(text: string): void {
    const cleaned: string = sanitizeHostText(text);
    if (cleaned === this.scanHostText) {
      this.scanHostText = '';
    }
    this.scanHostText = cleaned;
    this.scanHostError = validateHostInput(cleaned);
  }

  handleScanStartChange(text: string): void {
    this.scanStartText = sanitizeDigitsText(text);
    this.updateScanRangeError();
  }

  handleScanEndChange(text: string): void {
    this.scanEndText = sanitizeDigitsText(text);
    this.updateScanRangeError();
  }

  updateScanRangeError(): void {
    const startText: string = this.scanStartText;
    const endText: string = this.scanEndText;
    let error: string = validatePortInput(startText);
    if (error.length === 0) {
      error = validatePortInput(endText);
    }
    if (error.length === 0 && startText.length > 0 && endText.length > 0) {
      const startPort: number = parseInt(startText, 10);
      const endPort: number = parseInt(endText, 10);
      if (startPort > endPort) {
        error = '起始端口不能大于结束端口';
      } else if (endPort - startPort + 1 > 1024) {
        error = '单次最多扫描 1024 个端口';
      }
    }
    this.scanPortRangeError = error;
  }

  setScanMode(mode: number): void {
    if (this.scanMode === mode) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.35, 0.8) }, (): void => {
      this.scanMode = mode;
    });
  }

  toggleScan(): void {
    if (this.scanRunning) {
      this.portScanner.cancel();
      return;
    }
    const host: string = this.scanHostText.trim();
    const hostError: string = validateCompleteHost(host);
    if (hostError.length > 0) {
      this.scanHostError = hostError;
      return;
    }
    let ports: number[] = [];
    if (this.scanMode === 0) {
      ports = COMMON_SCAN_PORTS.slice(0);
    } else {
      const startPort: number = parseInt(this.scanStartText, 10);
      const endPort: number = parseInt(this.scanEndText, 10);
      if (isNaN(startPort) || isNaN(endPort) || startPort < 1 || endPort > 65535 || startPort > endPort) {
        this.scanPortRangeError = '端口范围无效（1-65535，起始不大于结束）';
        return;
      }
      if (endPort - startPort + 1 > 1024) {
        this.scanPortRangeError = '单次最多扫描 1024 个端口';
        return;
      }
      for (let p: number = startPort; p <= endPort; p++) {
        ports.push(p);
      }
    }
    this.errorText = '';
    this.scanRunning = true;
    this.scanOpenCount = 0;
    this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
      this.scanDoneCount = 0;
      this.scanTotalCount = ports.length;
      this.scanResults = [];
    });
    this.portScanner.scan(host, ports, 800, 24,
      (done: number, total: number): void => {
        this.scanDoneCount = done;
        this.scanTotalCount = total;
      },
      (result: ScanPortResult): void => {
        if (result.open) {
          this.scanOpenCount++;
          this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.9) }, (): void => {
            this.scanResults.push(result);
          });
        }
      }
    ).then((): void => {
      this.scanRunning = false;
    }).catch((error: BusinessError): void => {
      this.scanRunning = false;
      this.setError(`扫描失败：${error.message}`);
    });
  }

  openTelnetFromScan(port: number): void {
    this.portScanner.cancel();
    this.scanRunning = false;
    this.services.openTelnetWith(this.scanHostText.trim(), port.toString(), true);
  }

  openPingFromScan(port: number): void {
    this.portScanner.cancel();
    this.scanRunning = false;
    this.services.openPingWith(this.scanHostText.trim(), port.toString(), true);
  }

  @Builder
  ScanModeChip(chipLabel: string, chipMode: number) {
    Text(chipLabel)
      .fontSize(13)
      .fontWeight(this.scanMode === chipMode ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.scanMode === chipMode ? Color.White : appColor('text_secondary_color'))
      .layoutWeight(1)
      .height(36)
      .textAlign(TextAlign.Center)
      .borderRadius(10)
      .backgroundColor(this.scanMode === chipMode
        ? appColor('primary_color')
        : appColor('input_bg_color'))
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        this.setScanMode(chipMode);
      })
  }

  @Builder
  ScanResultArea() {
    if (this.scanTotalCount > 0) {
      Column() {
        Row() {
          Text(this.scanRunning ? '扫描中…' : '扫描完成')
            .fontSize(13)
            .fontColor(appColor('text_secondary_color'))
          Blank()
          Text(`开放 ${this.scanOpenCount} / 已扫 ${this.scanDoneCount}`)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
        }
        .width('100%')
        Progress({ value: this.scanDoneCount, total: this.scanTotalCount, type: ProgressType.Linear })
          .width('100%')
          .height(6)
          .color(appColor('primary_color'))
          .backgroundColor(appColor('slider_track_color'))
          .margin({ top: 8 })
        ForEach(this.scanResults, (item: ScanPortResult) => {
          Row() {
            Text(item.port.toString())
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
            Text('开放')
              .fontSize(12)
              .fontColor('#34C759')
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
            this.openScanAction(item.port);
          })
          .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
        }, (item: ScanPortResult) => `${item.port}_${item.serviceName}`)
        Text('点击开放端口可选择 Telnet 连接或 Ping 测试')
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
      .bindSheet($$this.scanActionVisible, this.ScanActionSheetBuilder(), {
        detents: [SheetSize.FIT_CONTENT],
        backgroundColor: appColor('page_bg_color'),
        maskColor: '#66000000',
        showClose: false,
        dragBar: true
      })
    }
  }

  @Builder
  ScanActionSheetBuilder() {
    Column({ space: 10 }) {
      Column({ space: 3 }) {
        Text(`端口 ${this.scanActionPort} · 选择操作`)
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
        SymbolGlyph($r('sys.symbol.dot_radiowaves_left_and_right'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('Telnet 连接')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('连接该端口并收发数据')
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
        const port: number = this.scanActionPort;
        this.closeScanAction();
        setTimeout(() => {
          this.openTelnetFromScan(port);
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
          Text('测试该端口的连接延迟')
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
        const port: number = this.scanActionPort;
        this.closeScanAction();
        setTimeout(() => {
          this.openPingFromScan(port);
        }, 250);
      })
      Row({ space: 12 }) {
        SymbolGlyph($r('sys.symbol.text_clipboard'))
          .fontSize(20)
          .fontColor([appColor('primary_color')])
        Column({ space: 2 }) {
          Text('复制 IP 与端口')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor(appColor('primary_color'))
          Text('复制「主机:端口」到剪贴板')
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
        const port: number = this.scanActionPort;
        this.closeScanAction();
        this.copyRowValue(`scanport_${port}`, this.formatHostPort(this.scanHostText.trim(), port), -1, -1);
      })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 24, bottom: 30 })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.funcPage === 3) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '端口扫描',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            SectionLabel({ labelText: '主机地址' })
            TextInput({ placeholder: '例如 192.168.1.1 或 240e::1', text: this.scanHostText })
              .width('100%')
              .height(48)
              .fontSize(15)
              .fontColor(this.scanHostError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
              .placeholderColor(appColor('text_secondary_color'))
              .caretColor(appColor('primary_color'))
              .backgroundColor(appColor('input_bg_color'))
              .borderRadius(12)
              .padding({ left: 14, right: 14 })
              .margin({ top: 6 })
              .onChange((text: string) => {
                this.handleScanHostChange(text);
              })
            InputError({ errorText: this.scanHostError })
            SectionLabel({ labelText: '扫描范围' })
            Row({ space: 8 }) {
              this.ScanModeChip('常用端口', 0)
              this.ScanModeChip('自定义范围', 1)
            }
            .width('100%')
            .margin({ top: 6 })
            if (this.scanMode === 0) {
              Text('扫描 FTP、SSH、Telnet、HTTP、HTTPS、MySQL 等常用端口')
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .width('100%')
                .margin({ top: 10 })
            } else {
              Row({ space: 8 }) {
                TextInput({ placeholder: '起始', text: this.scanStartText })
                  .width('100%')
                  .height(48)
                  .fontSize(15)
                  .fontColor(this.scanPortRangeError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                  .placeholderColor(appColor('text_secondary_color'))
                  .caretColor(appColor('primary_color'))
                  .backgroundColor(appColor('input_bg_color'))
                  .borderRadius(12)
                  .padding({ left: 14, right: 14 })
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    this.handleScanStartChange(text);
                  })
                TextInput({ placeholder: '结束', text: this.scanEndText })
                  .width('100%')
                  .height(48)
                  .fontSize(15)
                  .fontColor(this.scanPortRangeError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                  .placeholderColor(appColor('text_secondary_color'))
                  .caretColor(appColor('primary_color'))
                  .backgroundColor(appColor('input_bg_color'))
                  .borderRadius(12)
                  .padding({ left: 14, right: 14 })
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    this.handleScanEndChange(text);
                  })
              }
              .width('100%')
              .margin({ top: 6 })
              InputError({ errorText: this.scanPortRangeError })
              Text('单次最多扫描 1024 个端口')
                .fontSize(11)
                .fontColor(appColor('text_secondary_color'))
                .width('100%')
                .margin({ top: 10 })
            }
            Button(this.scanRunning ? '停止扫描' : '开始扫描')
              .width('100%')
              .height(48)
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
              .borderRadius(24)
              .linearGradient({
                angle: 135,
                colors: this.scanRunning
                  ? [['#47536B', 0], ['#252C3B', 1]]
                  : [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]]
              })
              .shadow({ radius: 12, color: appColor('button_shadow_color'), offsetY: 6 })
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
              .margin({ top: 14 })
              .onClick(() => {
                this.toggleScan();
              })
            ErrorRowArea({ errorText: this.errorText })
            this.ScanResultArea()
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
          sheetVisible: this.panelEmbed && this.scanEmbedVisible,
          onClose: (): void => {
            this.closeScanAction();
          }
        }) {
          this.ScanActionSheetBuilder()
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
