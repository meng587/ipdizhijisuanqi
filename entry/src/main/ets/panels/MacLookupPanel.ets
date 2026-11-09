import { curves } from '@kit.ArkUI';
import { SectionLabel, InputError } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { parseMacBytes } from '../model/InputSanitizer';
import { MacOuiStore, MacLookupResult } from '../model/MacOuiStore';

@Component
export struct MacLookupPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State macParts: string[] = ['', '', '', '', '', ''];
  private pasteGuardActive: boolean = false;
  private pasteGuardUntil: number = 0;
  @State macError: string = '';
  @State lookupVendor: string = '';
  @State lookupBlockType: string = '';
  @State macColon: string = '';
  @State macDash: string = '';
  @State macDot: string = '';
  @State macBare: string = '';
  @State localAdminText: string = '';
  @State multicastText: string = '';
  @State hasLookupResult: boolean = false;
  @State lookupNotFound: boolean = false;
  @State dbLoading: boolean = true;
  @State errorText: string = '';
  private ouiStore: MacOuiStore = MacOuiStore.getInstance();

  aboutToAppear(): void {
    if (this.ouiStore.isLoaded()) {
      this.dbLoading = false;
      return;
    }
    this.ouiStore.ensureLoaded(getContext(this))
      .then((ok: boolean): void => {
        this.dbLoading = false;
        if (!ok) {
          this.setError('OUI 数据库加载异常');
        }
      })
      .catch((): void => {
        this.dbLoading = false;
        this.setError('OUI 数据库加载异常');
      });
    this.services.openMacLookupWith = (mac: string): void => {
      this.tickHaptic();
      this.setMacPartsFromText(mac);
      this.macError = '';
      this.errorText = '';
      this.hasLookupResult = false;
      this.lookupNotFound = false;
      this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, (): void => {
        this.funcPage = 9;
      });
      if (this.isMacComplete() && !this.dbLoading) {
        this.startLookup(true);
      }
    };
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    this.errorText = message;
  }

  sanitizeHexPair(raw: string): string {
    let result: string = '';
    for (let i: number = 0; i < raw.length && result.length < 2; i++) {
      const ch: string = raw.charAt(i);
      if ('0123456789abcdefABCDEF'.indexOf(ch) >= 0) {
        result += ch.toUpperCase();
      }
    }
    return result;
  }

  getJoinedMacHex(): string {
    let joined: string = '';
    for (let i: number = 0; i < this.macParts.length; i++) {
      joined += this.macParts[i];
    }
    return joined;
  }

  isMacComplete(): boolean {
    for (let i: number = 0; i < this.macParts.length; i++) {
      if (this.macParts[i].length !== 2) {
        return false;
      }
    }
    return true;
  }

  focusMacSegment(segIdx: number): void {
    this.getUIContext().getFocusController().requestFocus(`macSeg${segIdx}`);
  }

  setMacPartsFromText(text: string): void {
    let hex: string = '';
    for (let i: number = 0; i < text.length; i++) {
      const ch: string = text.charAt(i);
      if ('0123456789abcdefABCDEF'.indexOf(ch) >= 0) {
        hex += ch.toUpperCase();
      }
    }
    if (hex.length > 12) {
      hex = hex.substring(0, 12);
    }
    const parts: string[] = ['', '', '', '', '', ''];
    for (let i: number = 0; i < 6; i++) {
      parts[i] = hex.substring(i * 2, i * 2 + 2);
    }
    this.macParts = parts;
  }

  handleMacSegmentChange(segIdx: number, text: string): void {
    if (this.pasteGuardActive) {
      this.pasteGuardActive = false;
      if (Date.now() < this.pasteGuardUntil) {
        return;
      }
    }
    const sanitized: string = this.sanitizeHexPair(text);
    if (sanitized === this.macParts[segIdx]) {
      return;
    }
    this.macParts[segIdx] = sanitized;
    this.macError = '';
    if (sanitized.length === 2) {
      if (segIdx < 5) {
        this.focusMacSegment(segIdx + 1);
      }
      if (this.isMacComplete()) {
        this.startLookup(true);
      }
    }
  }

  handleMacSegmentKey(segIdx: number, event: KeyEvent): void {
    if (event.type === KeyType.Down && event.keyCode === 2049
      && segIdx > 0 && this.macParts[segIdx].length === 0) {
      this.focusMacSegment(segIdx - 1);
    }
  }

  handleMacPaste(segIdx: number, value: string): void {
    let hex: string = '';
    for (let i: number = 0; i < value.length; i++) {
      const ch: string = value.charAt(i);
      if ('0123456789abcdefABCDEF'.indexOf(ch) >= 0) {
        hex += ch.toUpperCase();
      }
    }
    if (hex.length === 0) {
      return;
    }
    if (hex.length > 12) {
      hex = hex.substring(0, 12);
    }
    this.pasteGuardActive = true;
    this.pasteGuardUntil = Date.now() + 150;
    const startIdx: number = hex.length === 12 ? 0 : segIdx;
    let pos: number = 0;
    let lastFilled: number = startIdx;
    for (let i: number = startIdx; i < 6 && pos < hex.length; i++) {
      this.macParts[i] = hex.substring(pos, pos + 2);
      lastFilled = i;
      pos += 2;
    }
    this.macError = '';
    if (this.isMacComplete()) {
      this.startLookup(true);
    } else if (lastFilled < 5) {
      this.focusMacSegment(lastFilled + 1);
    }
  }

  copyText(rowId: string, text: string): void {
    if (text.length === 0) {
      return;
    }
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, rowId, text, -1, -1);
  }

  byteToHex(value: number): string {
    const hex: string = (value & 0xFF).toString(16).toUpperCase();
    return hex.length < 2 ? `0${hex}` : hex;
  }

  startLookup(isAuto: boolean): void {
    if (this.dbLoading) {
      return;
    }
    this.errorText = '';
    if (!this.isMacComplete()) {
      if (!isAuto) {
        this.macError = '请补全 6 组十六进制字符（每组 2 位）';
        this.hasLookupResult = false;
        this.lookupNotFound = false;
      }
      return;
    }
    this.macError = '';
    if (!isAuto) {
      this.tickHaptic();
    }
    const joined: string = this.getJoinedMacHex();
    const bytes: number[] = parseMacBytes(joined);
    const pairs: string[] = [];
    for (let i: number = 0; i < bytes.length; i++) {
      pairs.push(this.byteToHex(bytes[i]));
    }
    this.macColon = `${pairs[0]}:${pairs[1]}:${pairs[2]}:${pairs[3]}:${pairs[4]}:${pairs[5]}`;
    this.macDash = `${pairs[0]}-${pairs[1]}-${pairs[2]}-${pairs[3]}-${pairs[4]}-${pairs[5]}`;
    this.macDot = `${pairs[0]}${pairs[1]}.${pairs[2]}${pairs[3]}.${pairs[4]}${pairs[5]}`;
    this.macBare = pairs.join('');
    const firstByte: number = bytes[0];
    this.localAdminText = (firstByte & 0x02) !== 0
      ? '是（本地管理地址）' : '否（全局唯一，厂商分配）';
    this.multicastText = (firstByte & 0x01) !== 0
      ? '是（组播 / 广播地址）' : '否（单播地址）';
    const result: MacLookupResult | null = this.ouiStore.lookup(joined);
    if (result !== null) {
      this.lookupVendor = result.vendor;
      this.lookupBlockType = result.blockType;
      this.hasLookupResult = true;
      this.lookupNotFound = false;
    } else {
      this.lookupVendor = '';
      this.lookupBlockType = '';
      this.hasLookupResult = false;
      this.lookupNotFound = true;
    }
  }

  @Builder
  CopyRowArea(rowLabel: string, rowValue: string, rowId: string) {
    Row() {
      Text(rowLabel)
        .fontSize(12)
        .fontColor($r('app.color.text_secondary_color'))
        .width(72)
      Text(rowValue)
        .fontSize(13)
        .fontFamily('monospace')
        .fontColor($r('app.color.text_primary_color'))
        .layoutWeight(1)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      SymbolGlyph($r('sys.symbol.text_clipboard'))
        .fontSize(15)
        .fontColor([$r('app.color.text_secondary_color')])
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
        .onClick(() => {
          this.copyText(rowId, rowValue);
        })
    }
    .width('100%')
    .height(36)
    .padding({ left: 10, right: 10 })
    .borderRadius(10)
    .backgroundColor($r('app.color.input_bg_color'))
    .margin({ top: 6 })
  }

  build() {
    if (this.funcPage === 9) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'MAC 厂商查询',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: 'MAC 地址' })
              Row({ space: 4 }) {
                TextInput({ text: this.macParts[0] })
                  .key('macSeg0')
                  .layoutWeight(1)
                  .height(46)
                  .maxLength(2)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontFamily('monospace')
                  .textAlign(TextAlign.Center)
                  .padding(0)
                  .fontColor($r('app.color.text_primary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(10)
                  .onChange((text: string) => {
                    this.handleMacSegmentChange(0, text);
                  })
                  .onKeyEvent((event: KeyEvent) => {
                    this.handleMacSegmentKey(0, event);
                  })
                  .onPaste((value: string) => {
                    this.handleMacPaste(0, value);
                  })
                Text(':')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary_color'))
                TextInput({ text: this.macParts[1] })
                  .key('macSeg1')
                  .layoutWeight(1)
                  .height(46)
                  .maxLength(2)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontFamily('monospace')
                  .textAlign(TextAlign.Center)
                  .padding(0)
                  .fontColor($r('app.color.text_primary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(10)
                  .onChange((text: string) => {
                    this.handleMacSegmentChange(1, text);
                  })
                  .onKeyEvent((event: KeyEvent) => {
                    this.handleMacSegmentKey(1, event);
                  })
                  .onPaste((value: string) => {
                    this.handleMacPaste(1, value);
                  })
                Text(':')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary_color'))
                TextInput({ text: this.macParts[2] })
                  .key('macSeg2')
                  .layoutWeight(1)
                  .height(46)
                  .maxLength(2)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontFamily('monospace')
                  .textAlign(TextAlign.Center)
                  .padding(0)
                  .fontColor($r('app.color.text_primary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(10)
                  .onChange((text: string) => {
                    this.handleMacSegmentChange(2, text);
                  })
                  .onKeyEvent((event: KeyEvent) => {
                    this.handleMacSegmentKey(2, event);
                  })
                  .onPaste((value: string) => {
                    this.handleMacPaste(2, value);
                  })
                Text(':')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary_color'))
                TextInput({ text: this.macParts[3] })
                  .key('macSeg3')
                  .layoutWeight(1)
                  .height(46)
                  .maxLength(2)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontFamily('monospace')
                  .textAlign(TextAlign.Center)
                  .padding(0)
                  .fontColor($r('app.color.text_primary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(10)
                  .onChange((text: string) => {
                    this.handleMacSegmentChange(3, text);
                  })
                  .onKeyEvent((event: KeyEvent) => {
                    this.handleMacSegmentKey(3, event);
                  })
                  .onPaste((value: string) => {
                    this.handleMacPaste(3, value);
                  })
                Text(':')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary_color'))
                TextInput({ text: this.macParts[4] })
                  .key('macSeg4')
                  .layoutWeight(1)
                  .height(46)
                  .maxLength(2)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontFamily('monospace')
                  .textAlign(TextAlign.Center)
                  .padding(0)
                  .fontColor($r('app.color.text_primary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(10)
                  .onChange((text: string) => {
                    this.handleMacSegmentChange(4, text);
                  })
                  .onKeyEvent((event: KeyEvent) => {
                    this.handleMacSegmentKey(4, event);
                  })
                  .onPaste((value: string) => {
                    this.handleMacPaste(4, value);
                  })
                Text(':')
                  .fontSize(14)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_secondary_color'))
                TextInput({ text: this.macParts[5] })
                  .key('macSeg5')
                  .layoutWeight(1)
                  .height(46)
                  .maxLength(2)
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontFamily('monospace')
                  .textAlign(TextAlign.Center)
                  .padding(0)
                  .fontColor($r('app.color.text_primary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(10)
                  .onChange((text: string) => {
                    this.handleMacSegmentChange(5, text);
                  })
                  .onKeyEvent((event: KeyEvent) => {
                    this.handleMacSegmentKey(5, event);
                  })
                  .onPaste((value: string) => {
                    this.handleMacPaste(5, value);
                  })
              }
              .width('100%')
              .margin({ top: 6 })
              Text('粘贴完整 MAC 地址可自动填入全部分组')
                .fontSize(11)
                .fontColor($r('app.color.text_secondary_color'))
                .width('100%')
                .margin({ top: 6 })
              InputError({ errorText: this.macError })
              if (this.isMacComplete()) {
                Row({ space: 8 }) {
                  SymbolGlyph($r('sys.symbol.power'))
                    .fontSize(15)
                    .fontColor([$r('app.color.primary_color')])
                  Text('添加为 WoL 唤醒设备')
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor($r('app.color.primary_color'))
                }
                .width('100%')
                .height(38)
                .justifyContent(FlexAlign.Center)
                .borderRadius(10)
                .backgroundColor($r('app.color.input_bg_color'))
                .margin({ top: 8 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                .onClick(() => {
                  this.services.openWolAddWith('255.255.255.255', this.getJoinedMacHex());
                })
              }
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor($r('app.color.card_bg_color'))
            .border({ width: 1, color: $r('app.color.card_border_color') })
            .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))

            Button() {
              Row({ space: 8 }) {
                if (this.dbLoading) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.dbLoading ? '数据库加载中…' : '查 询')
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
              .enabled(!this.dbLoading)
              .onClick(() => {
                this.startLookup(false);
              })
            ErrorRowArea({ errorText: this.errorText })

            if (this.hasLookupResult) {
              Column() {
                Row() {
                  SymbolGlyph($r('sys.symbol.barcode_viewfinder'))
                    .fontSize(22)
                    .fontColor([$r('app.color.primary_color')])
                  Text('厂商信息')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.text_primary_color'))
                    .margin({ left: 6 })
                  Blank()
                  Text(this.lookupBlockType)
                    .fontSize(11)
                    .fontColor($r('app.color.primary_color'))
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                    .borderRadius(8)
                    .backgroundColor($r('app.color.input_bg_color'))
                }
                .width('100%')
                Text(this.lookupVendor)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor($r('app.color.text_primary_color'))
                  .width('100%')
                  .margin({ top: 10 })
                  .padding({ left: 10, right: 10, top: 10, bottom: 10 })
                  .borderRadius(10)
                  .backgroundColor($r('app.color.input_bg_color'))
                  .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.98 })
                  .onClick(() => {
                    this.copyText('mac_vendor', this.lookupVendor);
                  })
                SectionLabel({ labelText: '常用格式（点击复制）' })
                this.CopyRowArea('冒号格式', this.macColon, 'mac_colon')
                this.CopyRowArea('连字符格式', this.macDash, 'mac_dash')
                this.CopyRowArea('点分格式', this.macDot, 'mac_dot')
                this.CopyRowArea('裸十六进制', this.macBare, 'mac_bare')
                SectionLabel({ labelText: '地址属性' })
                Row() {
                  Text('本地管理位')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                    .width(88)
                  Text(this.localAdminText)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary_color'))
                    .layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 8 })
                Row() {
                  Text('多播标识位')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                    .width(88)
                  Text(this.multicastText)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary_color'))
                    .layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 6 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor($r('app.color.card_bg_color'))
              .border({ width: 1, color: $r('app.color.card_border_color') })
              .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
              .margin({ top: 12 })
              .alignItems(HorizontalAlign.Start)
              .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
            }

            if (this.lookupNotFound) {
              Column() {
                Row({ space: 8 }) {
                  SymbolGlyph($r('sys.symbol.questionmark_circle'))
                    .fontSize(18)
                    .fontColor([$r('app.color.text_secondary_color')])
                  Text('未在 OUI 数据库中找到该前缀的厂商信息，可能为本地管理地址或未登记前缀')
                    .fontSize(13)
                    .fontColor($r('app.color.text_secondary_color'))
                    .layoutWeight(1)
                }
                .width('100%')
                SectionLabel({ labelText: '常用格式（点击复制）' })
                this.CopyRowArea('冒号格式', this.macColon, 'mac_colon')
                this.CopyRowArea('连字符格式', this.macDash, 'mac_dash')
                this.CopyRowArea('点分格式', this.macDot, 'mac_dot')
                this.CopyRowArea('裸十六进制', this.macBare, 'mac_bare')
                SectionLabel({ labelText: '地址属性' })
                Row() {
                  Text('本地管理位')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                    .width(88)
                  Text(this.localAdminText)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary_color'))
                    .layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 8 })
                Row() {
                  Text('多播标识位')
                    .fontSize(12)
                    .fontColor($r('app.color.text_secondary_color'))
                    .width(88)
                  Text(this.multicastText)
                    .fontSize(13)
                    .fontColor($r('app.color.text_primary_color'))
                    .layoutWeight(1)
                }
                .width('100%')
                .margin({ top: 6 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor($r('app.color.card_bg_color'))
              .border({ width: 1, color: $r('app.color.card_border_color') })
              .shadow({ radius: 12, color: $r('app.color.card_shadow_color'), offsetY: 4 })
              .margin({ top: 12 })
              .alignItems(HorizontalAlign.Start)
              .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
            }
          }
          .width('100%')
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
