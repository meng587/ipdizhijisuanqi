import { appColor } from '../theme/ThemeManager';
import { parseNumberInBase } from '../model/BaseConvert';
import {
  sanitizeHexDigitsText,
  sanitizeBase32DigitsText,
  sanitizeBase36DigitsText
} from '../model/InputSanitizer';
import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { CalcButtonArea } from '../ui/components/CalcButtonArea';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { ResultCardArea } from '../ui/components/ResultCardArea';
import { DetailOverlayArea } from '../ui/components/DetailOverlayArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { EmbeddedActionSheet } from '../ui/components/EmbeddedActionSheet';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { IpSubnetRow } from '../ui/UiTypes';

@Component
export struct ConvPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State convInputText: string = '255';
  @State convSourceBase: number = 10;
  @State convMenuVisible: boolean = false;
  @State convEmbedVisible: boolean = false;
  convBaseList: number[] = [2, 8, 10, 16, 32, 36];
  @State convInputError: string = '';
  @State errorText: string = '';
  @State resultList: IpSubnetRow[] = [];
  @State shakeOffset: number = 0;
  @State showDetail: boolean = false;
  @State copiedRowId: string = '';
  @State copyBounceTrigger: number = 0;

  aboutToAppear(): void {
    this.services.setOpenHandler(0, (): void => {
      this.calculateConv();
    });
    this.services.setBackHandler(0, (): boolean => {
      return this.handleBack();
    });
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

  setConvBase(base: number): void {
    this.tickHaptic();
    this.convSourceBase = base;
    this.convInputText = this.sanitizeConvInput(this.convInputText);
    this.calculateConv();
  }

  getConvBaseLabel(): string {
    return this.getConvBaseLabelOf(this.convSourceBase);
  }

  sanitizeConvInput(raw: string): string {
    if (this.convSourceBase === 32) {
      return sanitizeBase32DigitsText(raw);
    }
    if (this.convSourceBase === 36) {
      return sanitizeBase36DigitsText(raw);
    }
    return sanitizeHexDigitsText(raw);
  }

  handleConvChange(text: string): void {
    const cleaned: string = this.sanitizeConvInput(text);
    if (cleaned === this.convInputText) {
      this.convInputText = '';
    }
    this.convInputText = cleaned;
    this.calculateConv();
  }

  calculateConv(): void {
    const prevError: string = this.convInputError;
    this.convInputError = '';
    if (this.convInputText.trim().length === 0) {
      this.errorText = '';
      return;
    }
    const parsedValue: bigint | null = parseNumberInBase(this.convInputText, this.convSourceBase);
    if (parsedValue === null) {
      this.convInputError = `数值与所选 ${this.convSourceBase} 进制不匹配`;
      if (prevError.length === 0) {
        this.shakeInputCard();
      }
      this.errorText = '';
      return;
    }
    this.errorText = '';
    const binaryText: string = parsedValue.toString(2);
    const rows: IpSubnetRow[] = [
      { rowId: 'bin', rowLabel: '2 进制', rowValue: binaryText },
      { rowId: 'oct', rowLabel: '8 进制', rowValue: parsedValue.toString(8) },
      { rowId: 'dec', rowLabel: '10 进制', rowValue: parsedValue.toString() },
      { rowId: 'hex', rowLabel: '16 进制', rowValue: parsedValue.toString(16).toUpperCase() },
      { rowId: 'base32', rowLabel: '32 进制', rowValue: parsedValue.toString(32).toUpperCase() },
      { rowId: 'base36', rowLabel: '36 进制', rowValue: parsedValue.toString(36).toUpperCase() },
      { rowId: 'bitlen', rowLabel: '2 进制位数', rowValue: binaryText.length.toString() }
    ];
    this.resultList = rows;
  }

  onFuncPageChange(): void {
    if (this.funcPage !== 0) {
      this.convMenuVisible = false;
      this.convEmbedVisible = false;
    }
  }

  openConvMenu(): void {
    this.tickHaptic();
    if (this.panelEmbed) {
      this.convEmbedVisible = true;
    } else {
      this.convMenuVisible = true;
    }
  }

  closeConvMenu(): void {
    this.convMenuVisible = false;
    this.convEmbedVisible = false;
  }

  getConvBaseLabelOf(base: number): string {
    return `${base} 进制`;
  }

  getConvOptionBg(base: number): ResourceColor {
    if (this.convSourceBase === base) {
      return appColor('primary_soft_color');
    }
    return Color.Transparent;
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

  @Builder
  ConvBaseSheetBuilder() {
    Column() {
      ForEach(this.convBaseList, (base: number) => {
        Row() {
          if (this.convSourceBase === base) {
            Text(this.getConvBaseLabelOf(base))
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(appColor('primary_color'))
              .layoutWeight(1)
            SymbolGlyph($r('sys.symbol.checkmark'))
              .fontSize(16)
              .fontColor([appColor('primary_color')])
          } else {
            Text(this.getConvBaseLabelOf(base))
              .fontSize(15)
              .fontColor(appColor('text_primary_color'))
              .layoutWeight(1)
          }
        }
        .width('100%')
        .height(52)
        .borderRadius(12)
        .padding({ left: 16, right: 16 })
        .backgroundColor(this.getConvOptionBg(base))
        .margin({ top: 6 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
        .onClick(() => {
          this.setConvBase(base);
          this.closeConvMenu();
        })
      }, (base: number) => base.toString())
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 8, bottom: 40 })
  }

  build() {
    if (this.funcPage === 0) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '进制转换',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '输入数值' })
              TextInput({ placeholder: '例如 1010、255 或 ff', text: this.convInputText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor(this.convInputError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                .placeholderColor(appColor('text_secondary_color'))
                .caretColor(appColor('primary_color'))
                .backgroundColor(appColor('input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleConvChange(text);
                })
              InputError({ errorText: this.convInputError })
              SectionLabel({ labelText: '选择进制' })
              Row() {
                Text(this.getConvBaseLabel())
                  .fontSize(15)
                  .fontColor(appColor('text_primary_color'))
                  .layoutWeight(1)
                SymbolGlyph($r('sys.symbol.chevron_down'))
                  .fontSize(14)
                  .fontColor([appColor('text_secondary_color')])
              }
              .width('100%')
              .height(48)
              .borderRadius(12)
              .backgroundColor(appColor('input_bg_color'))
              .padding({ left: 14, right: 14 })
              .margin({ top: 6 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
              .onClick(() => {
                this.openConvMenu();
              })
              .bindSheet($$this.convMenuVisible, this.ConvBaseSheetBuilder(), {
                title: { title: '选择进制' },
                detents: [SheetSize.MEDIUM],
                blurStyle: BlurStyle.Thick,
                showClose: false,
                dragBar: true
              })
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor(appColor('card_bg_color'))
            .border({ width: 1, color: appColor('card_border_color') })
            .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
            .translate({ x: this.shakeOffset })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))

            CalcButtonArea({ onCalcClick: (): void => { this.calculateConv(); } })
            ErrorRowArea({ errorText: this.errorText })
            ResultCardArea({
              resultRows: this.resultList,
              heroVisible: !this.showDetail,
              transitionId: 'convHero',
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
          transitionId: 'convHero',
          copiedRowId: this.copiedRowId,
          copyBounceTrigger: this.copyBounceTrigger,
          onClose: (): void => { this.closeDetail(); },
          onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
        })

        EmbeddedActionSheet({
          sheetVisible: this.panelEmbed && this.convEmbedVisible,
          sheetTitle: '选择进制',
          sheetWidth: 480,
          onClose: (): void => {
            this.closeConvMenu();
          }
        }) {
          this.ConvBaseSheetBuilder()
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
