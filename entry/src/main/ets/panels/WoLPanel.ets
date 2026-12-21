import { appColor } from '../theme/ThemeManager';
import { BusinessError } from '@kit.BasicServicesKit';
import { curves } from '@kit.ArkUI';
import { InputError } from '../ui/components/SectionLabel';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { EmbeddedActionSheet } from '../ui/components/EmbeddedActionSheet';
import { PanelServices } from '../ui/PanelServices';
import { tickHaptic as doTickHaptic, successHaptic as doSuccessHaptic } from '../ui/HapticsUtil';
import { WakeOnLan } from '../model/WakeOnLan';
import { WolDevice, WolDeviceStore } from '../model/WolDeviceStore';
import {
  sanitizeIpV4Text,
  sanitizeDigitsText,
  validateIpInput,
  validateCompleteIp,
  validatePortInput,
  parseMacBytes
} from '../model/InputSanitizer';

@Component
export struct WoLPanel {
  @Consume('funcPage') @Watch('onFuncPageChange') funcPage: number;
  @Consume('panelEmbed') panelEmbed: boolean;
  services: PanelServices = new PanelServices();
  @State wolMacParts: string[] = ['', '', '', '', '', ''];
  @State wolMacError: string = '';
  private wolPasteGuardActive: boolean = false;
  private wolPasteGuardUntil: number = 0;
  @State wolHostText: string = '255.255.255.255';
  @State wolHostError: string = '';
  @State wolPortText: string = '9';
  @State wolPortError: string = '';
  @State wolSending: boolean = false;
  @State wolLogLines: string[] = [];
  @State wolLastHost: string = '';
  @State wolLastName: string = '';
  @State wolNameText: string = '';
  @State wolDevices: WolDevice[] = [];
  @State wolAddVisible: boolean = false;
  @State wolAddEmbedVisible: boolean = false;
  @State wolEditingIndex: number = -1;
  private wolListScroller: ListScroller = new ListScroller();

  aboutToAppear(): void {
    WolDeviceStore.loadDevices(getContext(this)).then((devices: WolDevice[]) => {
      this.wolDevices = devices;
    });
    this.services.openWolAddWith = (host: string, mac: string): void => {
      this.tickHaptic();
      this.wolEditingIndex = -1;
      this.wolNameText = '';
      if (mac.length > 0) {
        this.setWolMacPartsFromText(mac);
      } else {
        this.wolMacParts = ['', '', '', '', '', ''];
      }
      this.wolMacError = '';
      this.wolHostText = host;
      this.wolHostError = '';
      this.wolPortText = '9';
      this.wolPortError = '';
      this.getUIContext().animateTo({ curve: curves.springMotion(0.38, 0.85) }, () => {
        this.funcPage = 6;
      });
      setTimeout(() => {
        if (this.funcPage === 6) {
          this.showWolAddSheet();
        }
      }, 350);
    };
  }

  onFuncPageChange(): void {
    if (this.funcPage !== 6) {
      this.wolAddVisible = false;
      this.wolAddEmbedVisible = false;
    }
  }

  showWolAddSheet(): void {
    if (this.panelEmbed) {
      this.wolAddEmbedVisible = true;
    } else {
      this.wolAddVisible = true;
    }
  }

  closeWolAddSheet(): void {
    this.wolAddVisible = false;
    this.wolAddEmbedVisible = false;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  successHaptic(): void {
    doSuccessHaptic();
  }

  sanitizeWolHexPair(raw: string): string {
    let result: string = '';
    for (let i: number = 0; i < raw.length && result.length < 2; i++) {
      const ch: string = raw.charAt(i);
      if ('0123456789abcdefABCDEF'.indexOf(ch) >= 0) {
        result += ch.toUpperCase();
      }
    }
    return result;
  }

  getJoinedWolMacHex(): string {
    let joined: string = '';
    for (let i: number = 0; i < this.wolMacParts.length; i++) {
      joined += this.wolMacParts[i];
    }
    return joined;
  }

  getWolMacColonText(): string {
    return `${this.wolMacParts[0]}:${this.wolMacParts[1]}:${this.wolMacParts[2]}:${this.wolMacParts[3]}:${this.wolMacParts[4]}:${this.wolMacParts[5]}`;
  }

  extractWolMacHex(raw: string): string {
    let hex: string = '';
    for (let i: number = 0; i < raw.length; i++) {
      const ch: string = raw.charAt(i);
      if ('0123456789abcdefABCDEF'.indexOf(ch) >= 0) {
        hex += ch.toUpperCase();
      }
    }
    return hex;
  }

  isWolMacComplete(): boolean {
    for (let i: number = 0; i < this.wolMacParts.length; i++) {
      if (this.wolMacParts[i].length !== 2) {
        return false;
      }
    }
    return true;
  }

  setWolMacPartsFromText(text: string): void {
    const hex: string = this.extractWolMacHex(text).substring(0, 12);
    const parts: string[] = ['', '', '', '', '', ''];
    for (let i: number = 0; i < 6; i++) {
      parts[i] = hex.substring(i * 2, i * 2 + 2);
    }
    this.wolMacParts = parts;
  }

  focusWolMacSegment(segIdx: number): void {
    this.getUIContext().getFocusController().requestFocus(`wolMacSeg${segIdx}`);
  }

  handleWolMacSegmentChange(segIdx: number, text: string): void {
    if (this.wolPasteGuardActive) {
      this.wolPasteGuardActive = false;
      if (Date.now() < this.wolPasteGuardUntil) {
        return;
      }
    }
    const sanitized: string = this.sanitizeWolHexPair(text);
    if (sanitized === this.wolMacParts[segIdx]) {
      return;
    }
    this.wolMacParts[segIdx] = sanitized;
    this.wolMacError = '';
    if (sanitized.length === 2 && segIdx < 5) {
      this.focusWolMacSegment(segIdx + 1);
    }
  }

  handleWolMacSegmentKey(segIdx: number, event: KeyEvent): void {
    if (event.type === KeyType.Down && event.keyCode === 2049
      && segIdx > 0 && this.wolMacParts[segIdx].length === 0) {
      this.focusWolMacSegment(segIdx - 1);
    }
  }

  handleWolMacPaste(segIdx: number, value: string): void {
    let hex: string = this.extractWolMacHex(value);
    if (hex.length === 0) {
      return;
    }
    if (hex.length > 12) {
      hex = hex.substring(0, 12);
    }
    this.wolPasteGuardActive = true;
    this.wolPasteGuardUntil = Date.now() + 150;
    const startIdx: number = hex.length === 12 ? 0 : segIdx;
    let pos: number = 0;
    let lastFilled: number = startIdx;
    for (let i: number = startIdx; i < 6 && pos < hex.length; i++) {
      this.wolMacParts[i] = hex.substring(pos, pos + 2);
      lastFilled = i;
      pos += 2;
    }
    this.wolMacError = '';
    if (lastFilled < 5) {
      this.focusWolMacSegment(lastFilled + 1);
    }
  }

  handleWolHostChange(text: string): void {
    const cleaned: string = sanitizeIpV4Text(text);
    if (cleaned === this.wolHostText) {
      this.wolHostText = '';
    }
    this.wolHostText = cleaned;
    this.wolHostError = validateIpInput(cleaned);
  }

  handleWolPortChange(text: string): void {
    this.wolPortText = sanitizeDigitsText(text);
    this.wolPortError = validatePortInput(this.wolPortText);
  }

  async wakeWolDevice(index: number): Promise<void> {
    if (this.wolSending) {
      return;
    }
    if (index < 0 || index >= this.wolDevices.length) {
      return;
    }
    const device: WolDevice = this.wolDevices[index];
    const macBytes: number[] = parseMacBytes(device.mac);
    this.wolSending = true;
    this.wolLastHost = device.host;
    this.wolLastName = device.name;
    const logLines: string[] = [`正在唤醒 ${device.name}（${device.mac}）…`];
    this.wolLogLines = logLines.slice(0);
    let okCount: number = 0;
    const totalAttempts: number = 3;
    for (let i: number = 0; i < totalAttempts; i++) {
      try {
        await WakeOnLan.sendMagicPacket(macBytes, device.host, device.port);
        okCount++;
        logLines.push(`第 ${i + 1}/${totalAttempts} 个唤醒包已发送`);
      } catch (error) {
        const err = error as BusinessError;
        logLines.push(`第 ${i + 1}/${totalAttempts} 个发送失败：${err.message}`);
      }
      this.wolLogLines = logLines.slice(0);
      if (i < totalAttempts - 1) {
        await new Promise<void>((resolve: () => void) => {
          setTimeout(resolve, 200);
        });
      }
    }
    if (okCount > 0) {
      this.successHaptic();
      logLines.push(`已向 ${device.host}:${device.port} 发送 ${okCount} 个唤醒包`);
    } else {
      logLines.push('发送失败，请检查网络连接');
    }
    this.wolLogLines = logLines.slice(0);
    this.wolSending = false;
  }

  handleWolNameChange(text: string): void {
    this.wolNameText = text;
  }

  async saveWolDevice(): Promise<void> {
    if (!this.isWolMacComplete()) {
      this.wolMacError = '请补全 6 组十六进制字符（每组 2 位）';
      return;
    }
    this.wolMacError = '';
    const mac: string = this.getWolMacColonText();
    const host: string = this.wolHostText.trim();
    const hostError: string = validateCompleteIp(host);
    if (hostError.length > 0) {
      this.wolHostError = hostError;
      return;
    }
    const port: number = parseInt(this.wolPortText, 10);
    if (isNaN(port) || port < 1 || port > 65535) {
      this.wolPortError = '端口范围 1-65535';
      return;
    }
    let name: string = this.wolNameText.trim();
    if (name.length === 0) {
      name = `设备 ${mac}`;
    }
    if (name.length > 20) {
      name = name.substring(0, 20);
    }
    const newDevice: WolDevice = new WolDevice(name, mac, host, port);
    const newList: WolDevice[] = this.wolDevices.slice(0);
    if (this.wolEditingIndex >= 0 && this.wolEditingIndex < newList.length) {
      newList[this.wolEditingIndex] = newDevice;
    } else {
      let replaced: boolean = false;
      const newMacHex: string = this.getJoinedWolMacHex();
      for (let i: number = 0; i < newList.length; i++) {
        if (this.extractWolMacHex(newList[i].mac) === newMacHex) {
          newList[i] = newDevice;
          replaced = true;
          break;
        }
      }
      if (!replaced) {
        newList.unshift(newDevice);
      }
    }
    while (newList.length > 20) {
      newList.pop();
    }
    try {
      await WolDeviceStore.saveDevices(getContext(this), newList);
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
        this.wolDevices = newList;
      });
      this.closeWolAddSheet();
      this.successHaptic();
      this.getUIContext().getPromptAction().showToast({ message: '已保存', duration: 1200, bottom: '45%' });
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '保存失败', duration: 1200, bottom: '45%' });
    }
  }

  openAddWolDevice(): void {
    this.tickHaptic();
    this.wolEditingIndex = -1;
    this.wolNameText = '';
    this.wolMacParts = ['', '', '', '', '', ''];
    this.wolMacError = '';
    this.wolHostText = '255.255.255.255';
    this.wolHostError = '';
    this.wolPortText = '9';
    this.wolPortError = '';
    this.showWolAddSheet();
  }

  openEditWolDevice(index: number): void {
    this.tickHaptic();
    const device: WolDevice = this.wolDevices[index];
    this.wolEditingIndex = index;
    this.wolNameText = device.name;
    this.setWolMacPartsFromText(device.mac);
    this.wolMacError = '';
    this.wolHostText = device.host;
    this.wolHostError = '';
    this.wolPortText = `${device.port}`;
    this.wolPortError = '';
    this.showWolAddSheet();
  }

  async deleteWolDevice(index: number): Promise<void> {
    this.tickHaptic();
    const newList: WolDevice[] = this.wolDevices.slice(0);
    newList.splice(index, 1);
    try {
      await WolDeviceStore.saveDevices(getContext(this), newList);
      this.getUIContext().animateTo({ curve: curves.springMotion(0.4, 0.8) }, (): void => {
        this.wolDevices = newList;
      });
    } catch (error) {
      this.getUIContext().getPromptAction().showToast({ message: '删除失败', duration: 1200, bottom: '45%' });
    }
  }

  openPingFromWol(address: string): void {
    this.services.openPingWith(address, '', false);
  }

  openMacLookupFromWol(): void {
    this.closeWolAddSheet();
    this.services.openMacLookupWith(this.getJoinedWolMacHex());
  }

  openMacLookupFromDeviceList(index: number): void {
    if (index < 0 || index >= this.wolDevices.length) {
      return;
    }
    const device: WolDevice = this.wolDevices[index];
    this.services.openMacLookupWith(device.mac);
  }

  @Builder
  WolSwipeActionsBuilder(index: number) {
    Row({ space: 8 }) {
      Column({ space: 3 }) {
        SymbolGlyph($r('sys.symbol.barcode_viewfinder'))
          .fontSize(17)
          .fontColor(['#FFFFFF'])
        Text('厂商')
          .fontSize(11)
          .fontColor('#FFFFFF')
      }
      .width(56)
      .height(56)
      .justifyContent(FlexAlign.Center)
      .borderRadius(14)
      .backgroundColor(appColor('vendor_action_color'))
      .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
      .onClick(() => {
        this.wolListScroller.closeAllSwipeActions();
        this.openMacLookupFromDeviceList(index);
      })

      Column({ space: 3 }) {
        SymbolGlyph($r('sys.symbol.square_and_pencil'))
          .fontSize(17)
          .fontColor([appColor('on_primary_color')])
        Text('编辑')
          .fontSize(11)
          .fontColor(appColor('on_primary_color'))
      }
      .width(56)
      .height(56)
      .justifyContent(FlexAlign.Center)
      .borderRadius(14)
      .backgroundColor(appColor('primary_color'))
      .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
      .onClick(() => {
        this.wolListScroller.closeAllSwipeActions();
        this.openEditWolDevice(index);
      })

      Column({ space: 3 }) {
        SymbolGlyph($r('sys.symbol.trash_fill'))
          .fontSize(17)
          .fontColor([appColor('on_error_color')])
        Text('删除')
          .fontSize(11)
          .fontColor(appColor('on_error_color'))
      }
      .width(56)
      .height(56)
      .justifyContent(FlexAlign.Center)
      .borderRadius(14)
      .backgroundColor(appColor('error_text_color'))
      .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
      .onClick(() => {
        this.wolListScroller.closeAllSwipeActions();
        this.deleteWolDevice(index);
      })
    }
    .height('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  WolDeviceSheetBuilder() {
    Column({ space: 10 }) {
      Text('设备名称（别名）')
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_secondary_color'))
        .width('100%')
      TextInput({ placeholder: '如 办公室电脑', text: this.wolNameText })
        .width('100%')
        .height(48)
        .fontSize(15)
        .fontColor(appColor('text_primary_color'))
        .placeholderColor(appColor('text_secondary_color'))
        .caretColor(appColor('primary_color'))
        .backgroundColor(appColor('input_bg_color'))
        .borderRadius(12)
        .padding({ left: 14, right: 14 })
        .onChange((text: string) => {
          this.handleWolNameChange(text);
        })
      Text('MAC 地址')
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_secondary_color'))
        .width('100%')
        .margin({ top: 4 })
      Row({ space: 4 }) {
        TextInput({ text: this.wolMacParts[0] })
          .key('wolMacSeg0')
          .layoutWeight(1)
          .height(46)
          .maxLength(2)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .textAlign(TextAlign.Center)
          .padding(0)
          .fontColor(appColor('text_primary_color'))
          .caretColor(appColor('primary_color'))
          .backgroundColor(appColor('input_bg_color'))
          .borderRadius(10)
          .onChange((text: string) => {
            this.handleWolMacSegmentChange(0, text);
          })
          .onKeyEvent((event: KeyEvent) => {
            this.handleWolMacSegmentKey(0, event);
          })
          .onPaste((value: string) => {
            this.handleWolMacPaste(0, value);
          })
        Text(':')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(appColor('text_secondary_color'))
        TextInput({ text: this.wolMacParts[1] })
          .key('wolMacSeg1')
          .layoutWeight(1)
          .height(46)
          .maxLength(2)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .textAlign(TextAlign.Center)
          .padding(0)
          .fontColor(appColor('text_primary_color'))
          .caretColor(appColor('primary_color'))
          .backgroundColor(appColor('input_bg_color'))
          .borderRadius(10)
          .onChange((text: string) => {
            this.handleWolMacSegmentChange(1, text);
          })
          .onKeyEvent((event: KeyEvent) => {
            this.handleWolMacSegmentKey(1, event);
          })
          .onPaste((value: string) => {
            this.handleWolMacPaste(1, value);
          })
        Text(':')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(appColor('text_secondary_color'))
        TextInput({ text: this.wolMacParts[2] })
          .key('wolMacSeg2')
          .layoutWeight(1)
          .height(46)
          .maxLength(2)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .textAlign(TextAlign.Center)
          .padding(0)
          .fontColor(appColor('text_primary_color'))
          .caretColor(appColor('primary_color'))
          .backgroundColor(appColor('input_bg_color'))
          .borderRadius(10)
          .onChange((text: string) => {
            this.handleWolMacSegmentChange(2, text);
          })
          .onKeyEvent((event: KeyEvent) => {
            this.handleWolMacSegmentKey(2, event);
          })
          .onPaste((value: string) => {
            this.handleWolMacPaste(2, value);
          })
        Text(':')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(appColor('text_secondary_color'))
        TextInput({ text: this.wolMacParts[3] })
          .key('wolMacSeg3')
          .layoutWeight(1)
          .height(46)
          .maxLength(2)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .textAlign(TextAlign.Center)
          .padding(0)
          .fontColor(appColor('text_primary_color'))
          .caretColor(appColor('primary_color'))
          .backgroundColor(appColor('input_bg_color'))
          .borderRadius(10)
          .onChange((text: string) => {
            this.handleWolMacSegmentChange(3, text);
          })
          .onKeyEvent((event: KeyEvent) => {
            this.handleWolMacSegmentKey(3, event);
          })
          .onPaste((value: string) => {
            this.handleWolMacPaste(3, value);
          })
        Text(':')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(appColor('text_secondary_color'))
        TextInput({ text: this.wolMacParts[4] })
          .key('wolMacSeg4')
          .layoutWeight(1)
          .height(46)
          .maxLength(2)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .textAlign(TextAlign.Center)
          .padding(0)
          .fontColor(appColor('text_primary_color'))
          .caretColor(appColor('primary_color'))
          .backgroundColor(appColor('input_bg_color'))
          .borderRadius(10)
          .onChange((text: string) => {
            this.handleWolMacSegmentChange(4, text);
          })
          .onKeyEvent((event: KeyEvent) => {
            this.handleWolMacSegmentKey(4, event);
          })
          .onPaste((value: string) => {
            this.handleWolMacPaste(4, value);
          })
        Text(':')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(appColor('text_secondary_color'))
        TextInput({ text: this.wolMacParts[5] })
          .key('wolMacSeg5')
          .layoutWeight(1)
          .height(46)
          .maxLength(2)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .textAlign(TextAlign.Center)
          .padding(0)
          .fontColor(appColor('text_primary_color'))
          .caretColor(appColor('primary_color'))
          .backgroundColor(appColor('input_bg_color'))
          .borderRadius(10)
          .onChange((text: string) => {
            this.handleWolMacSegmentChange(5, text);
          })
          .onKeyEvent((event: KeyEvent) => {
            this.handleWolMacSegmentKey(5, event);
          })
          .onPaste((value: string) => {
            this.handleWolMacPaste(5, value);
          })
      }
      .width('100%')
      .margin({ top: 6 })
      Text('粘贴完整 MAC 地址可自动填入全部分组')
        .fontSize(11)
        .fontColor(appColor('text_secondary_color'))
        .width('100%')
        .margin({ top: 6 })
      InputError({ errorText: this.wolMacError })
      if (this.isWolMacComplete()) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.barcode_viewfinder'))
            .fontSize(15)
            .fontColor([appColor('primary_color')])
          Text('查询该 MAC 的厂商信息')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(appColor('primary_color'))
        }
        .width('100%')
        .height(38)
        .justifyContent(FlexAlign.Center)
        .borderRadius(10)
        .backgroundColor(appColor('input_bg_color'))
        .margin({ top: 8 })
        .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
        .onClick(() => {
          this.openMacLookupFromWol();
        })
      }
      Text('发送地址（广播或指定 IP）')
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_secondary_color'))
        .width('100%')
        .margin({ top: 4 })
      TextInput({ placeholder: '255.255.255.255', text: this.wolHostText })
        .width('100%')
        .height(48)
        .fontSize(15)
        .fontColor(this.wolHostError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
        .placeholderColor(appColor('text_secondary_color'))
        .caretColor(appColor('primary_color'))
        .backgroundColor(appColor('input_bg_color'))
        .borderRadius(12)
        .padding({ left: 14, right: 14 })
        .onChange((text: string) => {
          this.handleWolHostChange(text);
        })
      InputError({ errorText: this.wolHostError })
      Text('端口（常用 9 或 7）')
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(appColor('text_secondary_color'))
        .width('100%')
        .margin({ top: 4 })
      TextInput({ placeholder: '例如 9', text: this.wolPortText })
        .width('100%')
        .height(48)
        .fontSize(15)
        .fontColor(this.wolPortError.length > 0 ? appColor('error_text_color') : appColor('text_primary_color'))
        .placeholderColor(appColor('text_secondary_color'))
        .caretColor(appColor('primary_color'))
        .backgroundColor(appColor('input_bg_color'))
        .borderRadius(12)
        .padding({ left: 14, right: 14 })
        .onChange((text: string) => {
          this.handleWolPortChange(text);
        })
      InputError({ errorText: this.wolPortError })
      Row({ space: 10 }) {
        Button('取消')
          .layoutWeight(1)
          .height(48)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(appColor('text_primary_color'))
          .borderRadius(24)
          .backgroundColor(appColor('input_bg_color'))
          .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
          .onClick(() => {
            this.closeWolAddSheet();
          })
        Button('保存')
          .layoutWeight(1)
          .height(48)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(Color.White)
          .borderRadius(24)
          .linearGradient({ angle: 135, colors: [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]] })
          .shadow({ radius: 12, color: appColor('button_shadow_color'), offsetY: 6 })
          .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
          .onClick(() => {
            this.saveWolDevice();
          })
      }
      .width('100%')
      .margin({ top: 10 })
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 8, bottom: 32 })
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.funcPage === 6) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'WoL 唤醒',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              Row() {
                Text('已保存设备')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(appColor('text_secondary_color'))
                Blank()
                Row({ space: 4 }) {
                  SymbolGlyph($r('sys.symbol.plus'))
                    .fontSize(12)
                    .fontColor([appColor('primary_color')])
                  Text('添加设备')
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(appColor('primary_color'))
                }
                .height(30)
                .padding({ left: 12, right: 12 })
                .justifyContent(FlexAlign.Center)
                .borderRadius(15)
                .backgroundColor(appColor('input_bg_color'))
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.95 })
                .onClick(() => {
                  this.openAddWolDevice();
                })
              }
              .width('100%')
              if (this.wolDevices.length === 0) {
                Column({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.pc'))
                    .fontSize(30)
                    .fontColor([appColor('text_secondary_color')])
                  Text('还没有唤醒设备')
                    .fontSize(14)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(appColor('text_primary_color'))
                  Text('先添加设备（名称 + MAC 地址），保存后点击唤醒按钮即可一键唤醒')
                    .fontSize(12)
                    .fontColor(appColor('text_secondary_color'))
                    .textAlign(TextAlign.Center)
                    .width('100%')
                }
                .width('100%')
                .padding({ top: 28, bottom: 28, left: 20, right: 20 })
                .borderRadius(16)
                .backgroundColor(appColor('input_bg_color'))
                .margin({ top: 10 })
                .alignItems(HorizontalAlign.Center)
              }
              List({ space: 6, scroller: this.wolListScroller }) {
                ForEach(this.wolDevices, (device: WolDevice, index: number) => {
                  ListItem() {
                    Row() {
                      Column({ space: 2 }) {
                        Text(device.name)
                          .fontSize(14)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(appColor('text_primary_color'))
                        Text(device.mac)
                          .fontSize(11)
                          .fontColor(appColor('text_secondary_color'))
                          .fontFamily('monospace')
                      }
                      .alignItems(HorizontalAlign.Start)
                      .layoutWeight(1)

                      Row({ space: 4 }) {
                        SymbolGlyph($r('sys.symbol.power'))
                          .fontSize(14)
                          .fontColor([Color.White])
                        Text('唤醒')
                          .fontSize(13)
                          .fontWeight(FontWeight.Medium)
                          .fontColor(Color.White)
                      }
                      .padding({ left: 14, right: 14 })
                      .height(36)
                      .borderRadius(18)
                      .linearGradient({ angle: 135, colors: [[appColor('gradient_start_color'), 0], [appColor('gradient_end_color'), 1]] })
                      .shadow({ radius: 6, color: appColor('button_shadow_color'), offsetY: 2 })
                      .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.95 })
                      .onClick(() => {
                        this.wakeWolDevice(index);
                      })
                    }
                    .width('100%')
                    .alignItems(VerticalAlign.Center)
                    .padding({ top: 12, bottom: 12, left: 12, right: 12 })
                    .borderRadius(12)
                    .backgroundColor(appColor('card_bg_color'))
                    .border({ width: 1, color: appColor('card_border_color') })
                  }
                  .swipeAction({
                    end: {
                      builder: (): void => {
                        this.WolSwipeActionsBuilder(index);
                      }
                    }
                  })
                  .transition({ type: TransitionType.All, opacity: 0, scale: { x: 0.85, y: 0.85 } })
                }, (device: WolDevice, index: number) => `${index}_${device.mac}_${device.name}_${device.host}_${device.port}`)
              }
              .width('100%')
              .margin({ top: 10 })
              if (this.wolLogLines.length > 0) {
                Column() {
                  Row({ space: 8 }) {
                    Text('唤醒记录')
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(appColor('text_primary_color'))
                    if (this.wolSending) {
                      LoadingProgress()
                        .width(14)
                        .height(14)
                        .color(appColor('text_secondary_color'))
                    }
                  }
                  .width('100%')
                  ForEach(this.wolLogLines, (line: string) => {
                    Text(line)
                      .fontSize(12)
                      .fontFamily('monospace')
                      .fontColor(appColor('text_primary_color'))
                      .width('100%')
                      .margin({ top: 6 })
                  }, (line: string, index: number) => `${index}_${line}`)
                  if (!this.wolSending && this.wolLastHost.length > 0 && this.wolLastHost !== '255.255.255.255') {
                    Row({ space: 8 }) {
                      SymbolGlyph($r('sys.symbol.dot_radiowaves'))
                        .fontSize(15)
                        .fontColor([appColor('primary_color')])
                      Text('用 Ping 测试该地址是否已唤醒')
                        .fontSize(13)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(appColor('primary_color'))
                    }
                    .width('100%')
                    .height(40)
                    .justifyContent(FlexAlign.Center)
                    .borderRadius(12)
                    .backgroundColor(appColor('input_bg_color'))
                    .margin({ top: 12 })
                    .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                    .onClick(() => {
                      this.openPingFromWol(this.wolLastHost);
                    })
                  }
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
              }
              Column() {
                Text('说明')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(appColor('text_primary_color'))
                  .width('100%')
                Text('· 点击唤醒按钮发送唤醒包；左滑设备卡可查厂商/编辑/删除，设备长期保存')
                  .fontSize(12)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 目标设备需支持并在 BIOS / 系统设置中开启 WoL（网络唤醒）功能')
                  .fontSize(12)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 手机需与目标设备处于同一局域网，部分路由器会隔离广播流量')
                  .fontSize(12)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 受限广播 255.255.255.255 不通时，可改用子网广播地址（如 192.168.1.255）或设备 IP')
                  .fontSize(12)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
                Text('· 连发 3 个唤醒包提高成功率；设备启动需数秒，可用 Ping 验证是否已开机')
                  .fontSize(12)
                  .fontColor(appColor('text_secondary_color'))
                  .width('100%')
                  .lineHeight(17)
                  .margin({ top: 4 })
              }
              .width('100%')
              .padding(12)
              .borderRadius(16)
              .backgroundColor(appColor('input_bg_color'))
              .margin({ top: 12 })
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor(appColor('card_bg_color'))
            .border({ width: 1, color: appColor('card_border_color') })
            .shadow({ radius: 12, color: appColor('card_shadow_color'), offsetY: 4 })
            .bindSheet($$this.wolAddVisible, this.WolDeviceSheetBuilder(), {
              title: { title: this.wolEditingIndex >= 0 ? '编辑设备' : '添加设备' },
              detents: [SheetSize.LARGE],
              blurStyle: BlurStyle.Thick,
              showClose: false,
              dragBar: true
            })
            .transition(TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 12 })).animation({ curve: curves.springMotion(0.4, 0.9) }))
          }
          .width('100%')
        }

        EmbeddedActionSheet({
          sheetVisible: this.panelEmbed && this.wolAddEmbedVisible,
          sheetTitle: this.wolEditingIndex >= 0 ? '编辑设备' : '添加设备',
          sheetWidth: 620,
          onClose: (): void => {
            this.closeWolAddSheet();
          }
        }) {
          this.WolDeviceSheetBuilder()
        }
      }
      .width('100%')
      .height('100%')
    }
  }
}
