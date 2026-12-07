import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const TAG: string = 'DnsLeakProbe';

interface EdnsEndpointRaw {
  ip: string;
  geo: string;
}

interface EdnsApiRaw {
  dns?: EdnsEndpointRaw;
  edns?: EdnsEndpointRaw;
  client?: EdnsEndpointRaw;
}

export class DnsLeakResult {
  readonly dnsIp: string;
  readonly dnsGeo: string;
  readonly ednsIp: string;
  readonly ednsGeo: string;
  readonly clientIp: string;
  readonly clientGeo: string;
  readonly errorText: string;

  constructor(dnsIp: string, dnsGeo: string, ednsIp: string, ednsGeo: string,
    clientIp: string, clientGeo: string, errorText: string) {
    this.dnsIp = dnsIp;
    this.dnsGeo = dnsGeo;
    this.ednsIp = ednsIp;
    this.ednsGeo = ednsGeo;
    this.clientIp = clientIp;
    this.clientGeo = clientGeo;
    this.errorText = errorText;
  }
}

function endpointIp(value: EdnsEndpointRaw | undefined): string {
  if (value === undefined) {
    return '';
  }
  return typeof value.ip === 'string' ? value.ip.trim() : '';
}

function endpointGeo(value: EdnsEndpointRaw | undefined): string {
  if (value === undefined) {
    return '';
  }
  return typeof value.geo === 'string' ? value.geo.trim() : '';
}

export function commonGeoPrefixTokens(a: string, b: string): number {
  const aParts: string[] = a.split(' ');
  const bParts: string[] = b.split(' ');
  const len: number = Math.min(aParts.length, bParts.length);
  let count: number = 0;
  for (let i: number = 0; i < len; i++) {
    if (aParts[i].length === 0 || aParts[i] !== bParts[i]) {
      break;
    }
    count++;
  }
  return count;
}

export async function probeDnsLeak(): Promise<DnsLeakResult> {
  const url: string = 'http://edns.ip-api.com/json';
  hilog.info(0x0000, TAG, 'edns dns leak probe request');
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request(url, {
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 8000,
      usingCache: false
    });
    if (response.responseCode !== 200) {
      throw new Error(`服务返回 ${response.responseCode}`);
    }
    const body: string = typeof response.result === 'string'
      ? response.result
      : JSON.stringify(response.result);
    const raw: EdnsApiRaw = JSON.parse(body) as EdnsApiRaw;
    const dnsIp: string = endpointIp(raw.dns);
    const clientIp: string = endpointIp(raw.client);
    if (dnsIp.length === 0) {
      throw new Error('未获取到 DNS 解析出口信息');
    }
    return new DnsLeakResult(dnsIp, endpointGeo(raw.dns), endpointIp(raw.edns), endpointGeo(raw.edns),
      clientIp, endpointGeo(raw.client), '');
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `edns probe failed: code=${err.code} msg=${err.message}`);
    return new DnsLeakResult('', '', '', '', '', '', `DNS 泄露检测失败：${err.message}`);
  } finally {
    httpRequest.destroy();
  }
}
