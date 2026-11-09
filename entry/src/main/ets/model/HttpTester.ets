import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';

const MAX_BODY_LENGTH: number = 65536;

export class HttpResultInfo {
  readonly status: number;
  readonly elapsedMs: number;
  readonly headerText: string;
  readonly bodyText: string;

  constructor(status: number, elapsedMs: number, headerText: string, bodyText: string) {
    this.status = status;
    this.elapsedMs = elapsedMs;
    this.headerText = headerText;
    this.bodyText = bodyText;
  }
}

export class HttpTester {
  private current: http.HttpRequest | null = null;

  isRunning(): boolean {
    return this.current !== null;
  }

  cancel(): void {
    const request: http.HttpRequest | null = this.current;
    this.current = null;
    if (request !== null) {
      request.destroy();
    }
  }

  async sendRequest(url: string, method: http.RequestMethod, headers: Record<string, string>, body: string,
    timeoutMs: number): Promise<HttpResultInfo> {
    this.cancel();
    const request: http.HttpRequest = http.createHttp();
    this.current = request;
    const startMs: number = Date.now();
    const options: http.HttpRequestOptions = {
      method: method,
      header: headers,
      usingCache: false,
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: timeoutMs,
      readTimeout: timeoutMs
    };
    if (method === http.RequestMethod.POST || method === http.RequestMethod.PUT) {
      options.extraData = body;
    }
    try {
      const response: http.HttpResponse = await request.request(url, options);
      const elapsedMs: number = Date.now() - startMs;
      const cancelled: boolean = this.current !== request;
      this.current = null;
      request.destroy();
      if (cancelled) {
        throw new Error('请求已取消');
      }
      let bodyText: string = '';
      if (typeof response.result === 'string') {
        bodyText = response.result;
      } else {
        bodyText = JSON.stringify(response.result);
      }
      if (bodyText.length > MAX_BODY_LENGTH) {
        bodyText = `${bodyText.substring(0, MAX_BODY_LENGTH)}\n…(响应体已截断至 64KB)`;
      }
      let headerText: string = '';
      try {
        headerText = JSON.stringify(response.header, null, 2);
      } catch (error) {
        headerText = '';
      }
      return new HttpResultInfo(response.responseCode, elapsedMs, headerText, bodyText);
    } catch (error) {
      if (this.current === request) {
        this.current = null;
        request.destroy();
      }
      const err: BusinessError = error as BusinessError;
      throw new Error(err.message);
    }
  }
}
