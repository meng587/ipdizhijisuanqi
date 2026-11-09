import { curves } from '@kit.ArkUI';
import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { SectionLabel } from '../ui/components/SectionLabel';
import { ErrorRowArea } from '../ui/components/ErrorRowArea';
import { PanelScaffold } from '../ui/components/PanelScaffold';
import { PanelServices } from '../ui/PanelServices';
import { performCopy, CopyFeedback } from '../ui/CopyUtil';
import { tickHaptic as doTickHaptic } from '../ui/HapticsUtil';
import { HttpTester, HttpResultInfo } from '../model/HttpTester';
import { sanitizeDigitsText } from '../model/InputSanitizer';

export class HttpHeaderRow {
  readonly rowId: string;
  key: string = '';
  value: string = '';

  constructor(rowId: string) {
    this.rowId = rowId;
  }
}

@Component
export struct HttpPanel {
  @Consume('funcPage') funcPage: number;
  services: PanelServices = new PanelServices();
  @State httpUrlText: string = 'https://';
  @State httpMethodIdx: number = 0;
  @State httpTimeoutText: string = '10000';
  @State httpBodyText: string = '';
  @State httpHeaderRows: HttpHeaderRow[] = [new HttpHeaderRow('h0')];
  @State httpRunning: boolean = false;
  @State httpResult: HttpResultInfo | null = null;
  @State errorText: string = '';
  private httpTester: HttpTester = new HttpTester();
  private httpCancelled: boolean = false;
  private headerRowSeq: number = 1;
  httpMethodList: http.RequestMethod[] = [
    http.RequestMethod.GET, http.RequestMethod.HEAD, http.RequestMethod.POST,
    http.RequestMethod.PUT, http.RequestMethod.DELETE
  ];
  httpMethodLabels: string[] = ['GET', 'HEAD', 'POST', 'PUT', 'DELETE'];

  aboutToAppear(): void {
    this.services.setCancelHandler(12, (): void => {
      this.cancelRequest();
    });
  }

  aboutToDisappear(): void {
    this.cancelRequest();
  }

  cancelRequest(): void {
    this.httpCancelled = true;
    this.httpTester.cancel();
    this.httpRunning = false;
  }

  tickHaptic(): void {
    doTickHaptic();
  }

  setError(message: string): void {
    this.errorText = message;
  }

  copyText(rowId: string, text: string): void {
    const feedback: CopyFeedback = new CopyFeedback();
    performCopy(this.getUIContext(), feedback, rowId, text, -1, -1);
  }

  copyHttpHeaders(): void {
    const result: HttpResultInfo | null = this.httpResult;
    if (result === null) {
      return;
    }
    this.copyText('http_headers', result.headerText);
  }

  copyHttpBody(): void {
    const result: HttpResultInfo | null = this.httpResult;
    if (result === null) {
      return;
    }
    this.copyText('http_body', result.bodyText);
  }

  setMethod(idx: number): void {
    if (this.httpMethodIdx === idx) {
      return;
    }
    this.tickHaptic();
    this.httpMethodIdx = idx;
  }

  handleTimeoutChange(text: string): void {
    this.httpTimeoutText = sanitizeDigitsText(text);
  }

  addHeaderRow(): void {
    this.tickHaptic();
    const row: HttpHeaderRow = new HttpHeaderRow(`h${this.headerRowSeq}`);
    this.headerRowSeq++;
    const newList: HttpHeaderRow[] = this.httpHeaderRows.slice(0);
    newList.push(row);
    this.httpHeaderRows = newList;
  }

  removeHeaderRow(rowId: string): void {
    this.tickHaptic();
    const newList: HttpHeaderRow[] = [];
    for (let i: number = 0; i < this.httpHeaderRows.length; i++) {
      if (this.httpHeaderRows[i].rowId !== rowId) {
        newList.push(this.httpHeaderRows[i]);
      }
    }
    this.httpHeaderRows = newList;
  }

  isBodyVisible(): boolean {
    const method: http.RequestMethod = this.httpMethodList[this.httpMethodIdx];
    return method === http.RequestMethod.POST || method === http.RequestMethod.PUT;
  }

  sendRequest(): void {
    if (this.httpRunning) {
      return;
    }
    const url: string = this.httpUrlText.trim();
    if (url.length === 0) {
      this.setError('请输入请求 URL');
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      this.setError('URL 需以 http:// 或 https:// 开头');
      return;
    }
    let timeoutMs: number = parseInt(this.httpTimeoutText, 10);
    if (isNaN(timeoutMs) || timeoutMs < 1000) {
      timeoutMs = 1000;
    }
    if (timeoutMs > 60000) {
      timeoutMs = 60000;
    }
    const headers: Record<string, string> = {};
    for (let i: number = 0; i < this.httpHeaderRows.length; i++) {
      const row: HttpHeaderRow = this.httpHeaderRows[i];
      const key: string = row.key.trim();
      if (key.length > 0) {
        headers[key] = row.value.trim();
      }
    }
    this.errorText = '';
    this.httpCancelled = false;
    this.httpRunning = true;
    this.httpResult = null;
    const method: http.RequestMethod = this.httpMethodList[this.httpMethodIdx];
    this.httpTester.sendRequest(url, method, headers, this.httpBodyText, timeoutMs)
      .then((result: HttpResultInfo): void => {
        this.httpRunning = false;
        if (this.httpCancelled) {
          return;
        }
        this.httpResult = result;
      })
      .catch((error: BusinessError): void => {
        this.httpRunning = false;
        if (this.httpCancelled) {
          return;
        }
        this.setError(`请求失败：${error.message}`);
      });
  }

  getStatusColor(): string {
    const result: HttpResultInfo | null = this.httpResult;
    if (result === null) {
      return '#34C759';
    }
    if (result.status >= 200 && result.status < 300) {
      return '#34C759';
    }
    if (result.status >= 300 && result.status < 400) {
      return '#FF9F0A';
    }
    return '#FF453A';
  }

  @Builder
  MethodChip(chipLabel: string, chipIdx: number) {
    Text(chipLabel)
      .fontSize(12)
      .fontWeight(this.httpMethodIdx === chipIdx ? FontWeight.Bold : FontWeight.Medium)
      .fontColor(this.httpMethodIdx === chipIdx ? Color.White : $r('app.color.text_secondary_color'))
      .layoutWeight(1)
      .height(34)
      .textAlign(TextAlign.Center)
      .borderRadius(9)
      .backgroundColor(this.httpMethodIdx === chipIdx
        ? $r('app.color.primary_color')
        : $r('app.color.input_bg_color'))
      .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.96 })
      .onClick(() => {
        this.setMethod(chipIdx);
      })
  }

  @Builder
  HeaderRowsArea() {
    ForEach(this.httpHeaderRows, (row: HttpHeaderRow) => {
      Row({ space: 6 }) {
        TextInput({ placeholder: '名称', text: row.key })
          .layoutWeight(1)
          .height(40)
          .fontSize(13)
          .fontColor($r('app.color.text_primary_color'))
          .placeholderColor($r('app.color.text_secondary_color'))
          .caretColor($r('app.color.primary_color'))
          .backgroundColor($r('app.color.input_bg_color'))
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .onChange((text: string) => {
            row.key = text;
          })
        TextInput({ placeholder: '值', text: row.value })
          .layoutWeight(1)
          .height(40)
          .fontSize(13)
          .fontColor($r('app.color.text_primary_color'))
          .placeholderColor($r('app.color.text_secondary_color'))
          .caretColor($r('app.color.primary_color'))
          .backgroundColor($r('app.color.input_bg_color'))
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .onChange((text: string) => {
            row.value = text;
          })
        SymbolGlyph($r('sys.symbol.minus_circle_fill'))
          .fontSize(18)
          .fontColor(['#FF453A'])
          .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.9 })
          .onClick(() => {
            this.removeHeaderRow(row.rowId);
          })
      }
      .width('100%')
      .margin({ top: 8 })
    }, (row: HttpHeaderRow) => row.rowId)
  }

  build() {
    if (this.funcPage === 12) {
      Stack() {
        PanelScaffold({
          scaffoldTitle: 'HTTP 测试',
          onBack: (): void => {
            this.services.closeFuncPage();
          }
        }) {
          Column() {
            Column() {
              SectionLabel({ labelText: '请求 URL' })
              TextInput({ placeholder: '例如 https://www.example.com', text: this.httpUrlText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor($r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.httpUrlText = text;
                })
              SectionLabel({ labelText: '请求方法' })
              Row({ space: 6 }) {
                this.MethodChip('GET', 0)
                this.MethodChip('HEAD', 1)
                this.MethodChip('POST', 2)
                this.MethodChip('PUT', 3)
                this.MethodChip('DELETE', 4)
              }
              .width('100%')
              .margin({ top: 6 })
              SectionLabel({ labelText: '超时（1000-60000 毫秒）' })
              TextInput({ placeholder: '例如 10000', text: this.httpTimeoutText })
                .width('100%')
                .height(48)
                .fontSize(15)
                .fontColor($r('app.color.text_primary_color'))
                .placeholderColor($r('app.color.text_secondary_color'))
                .caretColor($r('app.color.primary_color'))
                .backgroundColor($r('app.color.input_bg_color'))
                .borderRadius(12)
                .padding({ left: 14, right: 14 })
                .margin({ top: 6 })
                .onChange((text: string) => {
                  this.handleTimeoutChange(text);
                })
              SectionLabel({ labelText: '自定义请求头（可选）' })
              this.HeaderRowsArea()
              Row({ space: 6 }) {
                SymbolGlyph($r('sys.symbol.plus_circle_fill'))
                  .fontSize(16)
                  .fontColor([$r('app.color.primary_color')])
                Text('添加请求头')
                  .fontSize(13)
                  .fontColor($r('app.color.primary_color'))
              }
              .width('100%')
              .height(36)
              .justifyContent(FlexAlign.Center)
              .borderRadius(10)
              .backgroundColor($r('app.color.input_bg_color'))
              .margin({ top: 8 })
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
              .onClick(() => {
                this.addHeaderRow();
              })
              if (this.isBodyVisible()) {
                SectionLabel({ labelText: '请求体（可选）' })
                TextArea({ placeholder: '输入请求体内容', text: this.httpBodyText })
                  .width('100%')
                  .height(96)
                  .fontSize(13)
                  .fontColor($r('app.color.text_primary_color'))
                  .placeholderColor($r('app.color.text_secondary_color'))
                  .caretColor($r('app.color.primary_color'))
                  .backgroundColor($r('app.color.input_bg_color'))
                  .borderRadius(12)
                  .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                  .margin({ top: 6 })
                  .onChange((text: string) => {
                    this.httpBodyText = text;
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
                if (this.httpRunning) {
                  LoadingProgress()
                    .width(18)
                    .height(18)
                    .color(Color.White)
                }
                Text(this.httpRunning ? '请求中…' : '发送请求')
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
              .enabled(!this.httpRunning)
              .onClick(() => {
                this.sendRequest();
              })
            ErrorRowArea({ errorText: this.errorText })
            if (this.httpResult !== null) {
              Column() {
                Row() {
                  Text('状态码')
                    .fontSize(13)
                    .fontColor($r('app.color.text_secondary_color'))
                  Text(`${this.httpResult.status}`)
                    .fontSize(18)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.getStatusColor())
                    .fontFamily('monospace')
                    .margin({ left: 10 })
                  Blank()
                  Text(`耗时 ${this.httpResult.elapsedMs} ms`)
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor($r('app.color.primary_color'))
                }
                .width('100%')
                SectionLabel({ labelText: '响应头' })
                Scroll() {
                  Text(this.httpResult.headerText.length > 0 ? this.httpResult.headerText : '（无）')
                    .fontSize(12)
                    .fontFamily('monospace')
                    .fontColor($r('app.color.text_primary_color'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                }
                .width('100%')
                .height(140)
                .padding(10)
                .borderRadius(12)
                .backgroundColor('#1C1C1E')
                .scrollBar(BarState.Auto)
                .edgeEffect(EdgeEffect.Spring)
                .align(Alignment.Top)
                .margin({ top: 6 })
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.text_clipboard'))
                    .fontSize(14)
                    .fontColor([$r('app.color.primary_color')])
                  Text('复制响应头')
                    .fontSize(13)
                    .fontColor($r('app.color.primary_color'))
                }
                .width('100%')
                .height(36)
                .justifyContent(FlexAlign.Center)
                .borderRadius(10)
                .backgroundColor($r('app.color.input_bg_color'))
                .margin({ top: 8 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                .onClick(() => {
                  this.copyHttpHeaders();
                })
                SectionLabel({ labelText: '响应体' })
                Scroll() {
                  Text(this.httpResult.bodyText.length > 0 ? this.httpResult.bodyText : '（无响应体）')
                    .fontSize(12)
                    .fontFamily('monospace')
                    .fontColor($r('app.color.text_primary_color'))
                    .width('100%')
                    .textAlign(TextAlign.Start)
                }
                .width('100%')
                .height(260)
                .padding(10)
                .borderRadius(12)
                .backgroundColor('#1C1C1E')
                .scrollBar(BarState.Auto)
                .edgeEffect(EdgeEffect.Spring)
                .align(Alignment.Top)
                .margin({ top: 6 })
                Row({ space: 6 }) {
                  SymbolGlyph($r('sys.symbol.text_clipboard'))
                    .fontSize(14)
                    .fontColor([$r('app.color.primary_color')])
                  Text('复制响应体')
                    .fontSize(13)
                    .fontColor($r('app.color.primary_color'))
                }
                .width('100%')
                .height(36)
                .justifyContent(FlexAlign.Center)
                .borderRadius(10)
                .backgroundColor($r('app.color.input_bg_color'))
                .margin({ top: 8 })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                .onClick(() => {
                  this.copyHttpBody();
                })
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
