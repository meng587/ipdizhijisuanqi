import { appColor } from '../theme/ThemeManager';
import { curves } from '@kit.ArkUI';
import {
  STORAGE_UNIT_LIST,
  RATE_UNIT_LIST,
  DataUnitItem,
  parseDecimalValue,
  formatConvNumber,
  sanitizeDecimalText,
  utf8BytesOf,
  bytesToHexPairs,
  bytesToDecimalList,
  codePointsText,
  base64OfText,
  urlEncodedOf
} from '../model/UnitConvert';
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
export struct UnitConvPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State subMode: number = 0;
  subModeList: number[] = [0, 1, 2];
  @State storageValueText: string = '1';
  @State storageUnitIndex: number = 6;
  @State rateValueText: string = '100';
  @State rateUnitIndex: number = 2;
  @State encodeText: string = 'Hello 网络';
  @State unitSheetVisible: boolean = false;
  @State unitEmbedVisible: boolean = false;
  @State inputError: string = '';
  @State errorText: string = '';
  @State resultList: IpSubnetRow[] = [];
  @State shakeOffset: number = 0;
  @State showDetail: boolean = false;
  @State copiedRowId: string = '';
  @State copyBounceTrigger: number = 0;

  aboutToAppear(): void {
    this.services.setOpenHandler(13, (): void => {
      this.recalculate();
    });
    this.services.setBackHandler(13, (): boolean => {
      return this.handleBack();
    });
    this.recalculate();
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

  getSubModeLabel(mode: number): string {
    if (mode === 0) {
      return '数据容量';
    }
    if (mode === 1) {
      return '带宽速率';
    }
    return '文本编码';
  }

  getSubModeDesc(mode: number): string {
    if (mode === 0) {
      return 'bit / B / KB 与 KiB 系列互转（1000 与 1024 双进制）';
    }
    if (mode === 1) {
      return 'bps / Kbps / Mbps / Gbps / Tbps 与字节速率换算';
    }
    return '文本转 Hex / 十进制 / Unicode / Base64 / URL 编码';
  }

  setSubMode(mode: number): void {
    if (this.subMode === mode) {
      return;
    }
    this.tickHaptic();
    this.getUIContext().animateTo({ curve: curves.springMotion(0.35, 0.8) }, (): void => {
      this.subMode = mode;
    });
    this.recalculate();
  }

  getSubModeChipBg(mode: number): ResourceColor {
    if (this.subMode === mode) {
      return appColor('primary_color');
    }
    return appColor('input_bg_color');
  }

  getSubModeChipTextColor(mode: number): ResourceColor {
    if (this.subMode === mode) {
      return Color.White;
    }
    return appColor('text_secondary_color');
  }

  getStorageUnitLabel(): string {
    const item: DataUnitItem = STORAGE_UNIT_LIST[this.storageUnitIndex];
    return item.unitLabel;
  }

  getRateUnitLabel(): string {
    const item: DataUnitItem = RATE_UNIT_LIST[this.rateUnitIndex];
    return item.unitLabel;
  }

  handleStorageValueChange(text: string): void {
    this.storageValueText = sanitizeDecimalText(text);
    this.recalculate();
  }

  handleRateValueChange(text: string): void {
    this.rateValueText = sanitizeDecimalText(text);
    this.recalculate();
  }

  handleEncodeTextChange(text: string): void {
    this.encodeText = text;
    this.recalculate();
  }

  recalculate(): void {
    if (this.subMode === 0) {
      this.calculateStorage();
    } else if (this.subMode === 1) {
      this.calculateRate();
    } else {
      this.calculateEncode();
    }
  }

  calculateStorage(): void {
    const prevError: string = this.inputError;
    this.inputError = '';
    if (this.storageValueText.trim().length === 0) {
      this.resultList = [];
      this.errorText = '';
      return;
    }
    const value: number | null = parseDecimalValue(this.storageValueText);
    if (value === null) {
      this.inputError = '请输入有效数值';
      if (prevError.length === 0) {
        this.shakeInputCard();
      }
      this.resultList = [];
      return;
    }
    const sourceUnit: DataUnitItem = STORAGE_UNIT_LIST[this.storageUnitIndex];
    const totalBits: number = value * sourceUnit.bitsPerUnit;
    const rows: IpSubnetRow[] = [];
    for (let i: number = 0; i < STORAGE_UNIT_LIST.length; i++) {
      const unit: DataUnitItem = STORAGE_UNIT_LIST[i];
      rows.push({
        rowId: `store_${unit.unitId}`,
        rowLabel: unit.unitLabel,
        rowValue: formatConvNumber(totalBits / unit.bitsPerUnit)
      });
    }
    this.resultList = rows;
    this.errorText = '';
  }

  calculateRate(): void {
    const prevError: string = this.inputError;
    this.inputError = '';
    if (this.rateValueText.trim().length === 0) {
      this.resultList = [];
      this.errorText = '';
      return;
    }
    const value: number | null = parseDecimalValue(this.rateValueText);
    if (value === null) {
      this.inputError = '请输入有效数值';
      if (prevError.length === 0) {
        this.shakeInputCard();
      }
      this.resultList = [];
      return;
    }
    const sourceUnit: DataUnitItem = RATE_UNIT_LIST[this.rateUnitIndex];
    const bitsPerSec: number = value * sourceUnit.bitsPerUnit;
    const rows: IpSubnetRow[] = [
      {
        rowId: 'rate_mbps',
        rowLabel: 'Mbps',
        rowValue: formatConvNumber(bitsPerSec / 1000000)
      },
      {
        rowId: 'rate_bps',
        rowLabel: 'bps',
        rowValue: formatConvNumber(bitsPerSec)
      },
      {
        rowId: 'rate_kbps',
        rowLabel: 'Kbps',
        rowValue: formatConvNumber(bitsPerSec / 1000)
      },
      {
        rowId: 'rate_gbps',
        rowLabel: 'Gbps',
        rowValue: formatConvNumber(bitsPerSec / 1000000000)
      },
      {
        rowId: 'rate_tbps',
        rowLabel: 'Tbps',
        rowValue: formatConvNumber(bitsPerSec / 1000000000000)
      },
      {
        rowId: 'rate_byteps',
        rowLabel: 'B/s',
        rowValue: formatConvNumber(bitsPerSec / 8)
      },
      {
        rowId: 'rate_kbyteps',
        rowLabel: 'KB/s',
        rowValue: formatConvNumber(bitsPerSec / 8192)
      },
      {
        rowId: 'rate_mbyteps',
        rowLabel: 'MB/s',
        rowValue: formatConvNumber(bitsPerSec / 8388608)
      },
      {
        rowId: 'rate_gbyteps',
        rowLabel: 'GB/s',
        rowValue: formatConvNumber(bitsPerSec / 8589934592)
      }
    ];
    this.resultList = rows;
    this.errorText = '';
  }

  calculateEncode(): void {
    const text: string = this.encodeText;
    if (text.length === 0) {
      this.resultList = [];
      this.errorText = '';
      return;
    }
    const bytes: Uint8Array = utf8BytesOf(text);
    const rows: IpSubnetRow[] = [
      { rowId: 'enc_hex', rowLabel: 'UTF-8 Hex', rowValue: bytesToHexPairs(bytes) },
      { rowId: 'enc_bytes', rowLabel: 'UTF-8 字节数', rowValue: bytes.byteLength.toString() },
      { rowId: 'enc_chars', rowLabel: '字符数', rowValue: text.length.toString() },
      { rowId: 'enc_dec', rowLabel: 'UTF-8 十进制', rowValue: bytesToDecimalList(bytes) },
      { rowId: 'enc_unicode', rowLabel: 'Unicode 码点', rowValue: codePointsText(text) },
      { rowId: 'enc_base64', rowLabel: 'Base64 编码', rowValue: base64OfText(text) },
      { rowId: 'enc_url', rowLabel: 'URL 编码', rowValue: urlEncodedOf(text) }
    ];
    this.resultList = rows;
    this.errorText = '';
  }

  onFuncPageChange(): void {
    if (this.funcPage !== 13) {
      this.unitSheetVisible = false;
      this.unitEmbedVisible = false;
    }
  }

  openUnitSheet(): void {
    this.tickHaptic();
    if (this.panelEmbed) {
      this.unitEmbedVisible = true;
    } else {
      this.unitSheetVisible = true;
    }
  }

  closeUnitSheet(): void {
    this.unitSheetVisible = false;
    this.unitEmbedVisible = false;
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
  UnitSheetBuilder() {
    Column() {
      if (this.subMode === 0) {
        ForEach(STORAGE_UNIT_LIST, (unit: DataUnitItem, index: number) => {
          Row() {
            if (this.storageUnitIndex === index) {
              Text(unit.unitLabel)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(appColor('primary_color'))
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(16)
                .fontColor([appColor('primary_color')])
            } else {
              Text(unit.unitLabel)
                .fontSize(15)
                .fontColor(appColor('text_primary_color'))
                .layoutWeight(1)
            }
          }
          .width('100%')
          .height(52)
          .borderRadius(12)
          .padding({ left: 16, right: 16 })
          .backgroundColor(this.storageUnitIndex === index ? appColor('primary_soft_color') : Color.Transparent)
          .margin({ top: 6 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
          .onClick(() => {
            this.tickHaptic();
            this.storageUnitIndex = index;
            this.closeUnitSheet();
            this.recalculate();
          })
        }, (unit: DataUnitItem) => unit.unitId)
      } else {
        ForEach(RATE_UNIT_LIST, (unit: DataUnitItem, index: number) => {
          Row() {
            if (this.rateUnitIndex === index) {
              Text(unit.unitLabel)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(appColor('primary_color'))
                .layoutWeight(1)
              SymbolGlyph($r('sys.symbol.checkmark'))
                .fontSize(16)
                .fontColor([appColor('primary_color')])
            } else {
              Text(unit.unitLabel)
                .fontSize(15)
                .fontColor(appColor('text_primary_color'))
                .layoutWeight(1)
            }
          }
          .width('100%')
          .height(52)
          .borderRadius(12)
          .padding({ left: 16, right: 16 })
          .backgroundColor(this.rateUnitIndex === index ? appColor('primary_soft_color') : Color.Transparent)
          .margin({ top: 6 })
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
          .onClick(() => {
            this.tickHaptic();
            this.rateUnitIndex = index;
            this.closeUnitSheet();
            this.recalculate();
          })
        }, (unit: DataUnitItem) => unit.unitId)
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 8, bottom: 40 })
  }

  build() {
    if (this.funcPage === 13) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: '数值转换',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Row({ space: 8 }) {
              ForEach(this.subModeList, (mode: number) => {
                Text(this.getSubModeLabel(mode))
                  .fontSize(13)
                  .fontWeight(this.subMode === mode ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.getSubModeChipTextColor(mode))
                  .height(36)
                  .padding({ left: 14, right: 14 })
                  .borderRadius(18)
                  .backgroundColor(this.getSubModeChipBg(mode))
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
                  .onClick(() => {
                    this.setSubMode(mode);
                  })
              }, (mode: number) => `unit_mode_${mode}`)
            }
            .width('100%')
            .justifyContent(FlexAlign.Center)

            Text(this.getSubModeDesc(this.subMode))
              .fontSize(11)
              .fontColor(appColor('text_secondary_color'))
              .width('100%')
              .textAlign(TextAlign.Center)
              .margin({ top: 8 })

            if (this.subMode === 0 || this.subMode === 1) {
              Column() {
                SectionLabel({ labelText: '输入数值' })
                TextInput({
                  placeholder: '例如 1.5 或 1024',
                  text: this.subMode === 0 ? this.storageValueText : this.rateValueText
                })
                  .width('100%')
                  .height(48)
                  .fontSize(15)
                  .fontColor(this.inputError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
                  .placeholderColor(appColor('text_secondary_color'))
                  .caretColor(appColor('primary_color'))
                  .backgroundColor(appColor('input_bg_color'))
                  .borderRadius(12)
                  .padding({ left: 14, right: 14 })
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    if (this.subMode === 0) {
                      this.handleStorageValueChange(text);
                    } else {
                      this.handleRateValueChange(text);
                    }
                  })
                InputError({ errorText: this.inputError })
                SectionLabel({ labelText: '选择单位' })
                Row() {
                  Text(this.subMode === 0 ? this.getStorageUnitLabel() : this.getRateUnitLabel())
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
                  this.openUnitSheet();
                })
                .bindSheet($$this.unitSheetVisible, this.UnitSheetBuilder(), {
                  title: { title: '选择单位' },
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
              .margin({ top: 12 })
              .translate({ x: this.shakeOffset })
              .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
            } else {
              Column() {
                SectionLabel({ labelText: '输入文本' })
                TextArea({ placeholder: '输入任意文本，如 Hello 或 你好', text: this.encodeText })
                  .width('100%')
                  .height(88)
                  .fontSize(15)
                  .fontColor(appColor('text_primary_color'))
                  .placeholderColor(appColor('text_secondary_color'))
                  .caretColor(appColor('primary_color'))
                  .backgroundColor(appColor('input_bg_color'))
                  .borderRadius(12)
                  .padding(12)
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    this.handleEncodeTextChange(text);
                  })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor(appColor('card_bg_color'))
              .border({ width: 1, color: appColor('card_border_color') })
              .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
              .margin({ top: 12 })
              .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
            }

            CalcButtonArea({ onCalcClick: (): void => { this.recalculate(); } })
            ErrorRowArea({ errorText: this.errorText })
            ResultCardArea({
              resultRows: this.resultList,
              heroVisible: !this.showDetail,
              transitionId: 'unitHero',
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
          transitionId: 'unitHero',
          copiedRowId: this.copiedRowId,
          copyBounceTrigger: this.copyBounceTrigger,
          onClose: (): void => { this.closeDetail(); },
          onCopyRow: (rowId: string, text: string, tapX: number, tapY: number): void => { this.copyRowValue(rowId, text, tapX, tapY); }
        })

        EmbeddedActionSheet({
          sheetVisible: this.panelEmbed && this.unitEmbedVisible,
          sheetTitle: '选择单位',
          sheetWidth: 480,
          onClose: (): void => {
            this.closeUnitSheet();
          }
        }) {
          this.UnitSheetBuilder()
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
