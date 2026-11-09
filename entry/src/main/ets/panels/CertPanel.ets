import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { ResultCardArea } from '../ui/components/ResultCardArea';
import { DetailOverlayArea } from '../ui/components/DetailOverlayArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { IpSubnetRow } from '../ui/UiTypes';
import { CertInspector, CertificateSummary } from '../model/CertInspector';
import { sanitizeDomainText, sanitizeDigitsText, validatePortInput, validateCompleteDomain } from '../model/InputSanitizer';

@Component
export struct CertPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State hostText: string = '';
  @State portText: string = '443';
  @State hostError: string = '';
  @State portError: string = '';
  @State queryRunning: boolean = false;
  @State errorText: string = '';
  @State resultList: IpSubnetRow[] = [];
  @State shakeOffset: number = 0;
  @State showDetail: boolean = false;
  @State copiedRowId: string = '';
  @State copyBounceTrigger: number = 0;
  private inspector: CertInspector = new CertInspector();
  private cancelled: boolean = false;

  aboutToAppear(): void {
    this.services.setCancelHandler(14, (): void => {
      this.cancelQuery();
    });
    this.services.setBackHandler(14, (): boolean => {
      return this.handleBack();
    });
  }

  aboutToDisappear(): void {
    this.cancelQuery();
  }

  cancelQuery(): void {
    this.cancelled = true;
    this.inspector.cancel();
    this.queryRunning = false;
  }

  handleBack(): boolean {
    if (this.showDetail) {
      this.closeDetail();
      return true;
    }
    return false;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  shakeInputCard(): void {
    this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
      { duration: 90, curve: Curve.EaseOut, event: (): void => { this.shakeOffset = -8; } },
      { duration: 90, curve: Curve.EaseInOut, event: (): void => { this.shakeOffset = 8; } },
      { duration: 90, curve: Curve.EaseInOut, event: (): void => { this.shakeOffset = -5; } },
      { duration: 90, curve: Curve.EaseIn, event: (): void => { this.shakeOffset = 0; } }
    ]);
  }

  handleHostChange(text: string): void {
    this.hostText = sanitizeDomainText(text);
    this.hostError = validateCompleteDomain(this.hostText);
  }

  handlePortChange(text: string): void {
    this.portText = sanitizeDigitsText(text);
    this.portError = validatePortInput(this.portText);
  }

  setError(message: string): void {
    this.errorText = message;
  }

  startQuery(): void {
    if (this.queryRunning) {
      return;
    }
    this.hostError = validateCompleteDomain(this.hostText);
    this.portError = validatePortInput(this.portText);
    if (this.hostError.length > 0) {
      this.shakeInputCard();
      return;
    }
    const portValue: number = parseInt(this.portText.trim().length > 0 ? this.portText : '443', 10);
    if (isNaN(portValue) || portValue <= 0 || portValue > 65535) {
      this.portError = '端口范围 1-65535';
      this.shakeInputCard();
      return;
    }
    this.errorText = '';
    this.cancelled = false;
    this.queryRunning = true;
    this.inspector.inspect(this.hostText.trim(), portValue)
      .then((summary: CertificateSummary): void => {
        this.queryRunning = false;
        if (this.cancelled) {
          return;
        }
        const rows: IpSubnetRow[] = [
          { rowId: 'cert_subject', rowLabel: '主题（Subject）', rowValue: summary.subject },
          { rowId: 'cert_issuer', rowLabel: '签发者（Issuer）', rowValue: summary.issuer },
          { rowId: 'cert_validity', rowLabel: '有效期状态', rowValue: summary.validityText },
          { rowId: 'cert_not_before', rowLabel: '生效时间', rowValue: summary.notBeforeText },
          { rowId: 'cert_not_after', rowLabel: '失效时间', rowValue: summary.notAfterText },
          { rowId: 'cert_version', rowLabel: '证书版本', rowValue: summary.versionText },
          { rowId: 'cert_serial', rowLabel: '序列号', rowValue: summary.serialHex },
          { rowId: 'cert_sig_alg', rowLabel: '签名算法', rowValue: summary.signatureAlg },
          { rowId: 'cert_pub_alg', rowLabel: '公钥算法', rowValue: summary.publicKeyAlg },
          { rowId: 'cert_san', rowLabel: '备用名称（SAN）', rowValue: summary.subjectAltNames },
          { rowId: 'cert_sha256', rowLabel: 'SHA-256 指纹', rowValue: summary.sha256Fingerprint },
          { rowId: 'cert_sha1', rowLabel: 'SHA-1 指纹', rowValue: summary.sha1Fingerprint },
          { rowId: 'cert_size', rowLabel: '证书大小（DER）', rowValue: `${summary.derLength} 字节` }
        ];
        this.resultList = rows;
      })
      .catch((error: Error): void => {
        this.queryRunning = false;
        if (this.cancelled) {
          return;
        }
        this.setError(`查询失败：${error.message}`);
      });
  }

  openDetail(): void {
    if (this.showDetail) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, (): void => {
      this.showDetail = true;
    });
  }

  closeDetail(): void {
    if (!this.showDetail) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, (): void => {
      this.showDetail = false;
    });
  }

  copyRowValue(rowId: string, text: string, tapX: number, tapY: number): void {
    const feedback: CopyFeedback = new CopyFeedback();
    feedback.onCopied = (copiedId: string): void => {
      this.copiedRowId = copiedId;
    };
    feedback.triggerBurst = (burstX: number, burstY: number): void => {
      this.copyBounceTrigger += 1;
      this.services.triggerBurst(burstX, burstY);
    };
    performCopy(this.getUIContext(), feedback, rowId, text, tapX, tapY);
  }

  build() {
    if (this.funcPage === 14) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '证书查询',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '域名或 IP' })
              TextInput({ placeholder: '例如 www.example.com', text: this.hostText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.hostError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleHostChange(text);
                })
              InputError({ errorText: this.hostError })
              SectionLabel({ labelText: '端口' })
              TextInput({ placeholder: '默认 443', text: this.portText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.portError.length > 0 ? $r('app.color.error_text_color') : $r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handlePortChange(text);
                })
              InputError({ errorText: this.portError })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .translate({ x: this.shakeOffset })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))

            Button() {
              Row({ space: 8 }) {
                if (this.queryRunning) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.queryRunning ? '查询中…' : '开始查询')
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
            .enabled(!this.queryRunning)
            .onClick(() => {
              this.startQuery();
            })
            ErrorRowArea({ errorText: this.errorText })

            ResultCardArea({
              resultRows: this.resultList,
              heroVisible: !this.showDetail,
              transitionId: 'certHero',
              copiedRowId: this.copiedRowId,
              copyBounceTrigger: this.copyBounceTrigger,
              onOpenDetail: (): void => { this.openDetail(); },
              onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
            })
          }
          .width('100%')
        }
        DetailOverlayArea({
          overlayVisible: this.showDetail,
          resultRows: this.resultList,
          transitionId: 'certHero',
          copiedRowId: this.copiedRowId,
          copyBounceTrigger: this.copyBounceTrigger,
          onClose: (): void => { this.closeDetail(); },
          onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
        })
      }
      .width('100%')
      .height('100%')
    }
  }
}
