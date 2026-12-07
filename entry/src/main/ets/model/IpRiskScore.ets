import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const TAG: string = 'IpRiskScore';

// 免费注册后填入：AbuseIPDB https://www.abuseipdb.com/account/api（1000 次/天）
const ABUSEIPDB_API_KEY: string = '5f32b1cb59f7c7f0ebb1f09404770ac6167b0038ea4417123393540d275429a56f6eb5f2b51e2da9';
// 免费注册后填入：IPQS https://www.ipqualityscore.com/user/settings（5000 次/月）
const IPQS_API_KEY: string = 'Em96tapO0XjLd14mMqfCjnMBEMTP2ol8';

interface ProxyCheckEntryRaw {
  proxy: string;
  type: string;
  risk: number;
  provider: string;
}

interface AbuseIpDbDataRaw {
  abuseConfidenceScore: number;
  usageType: string;
  isProxy: boolean;
}

interface AbuseIpDbRaw {
  data: AbuseIpDbDataRaw;
}

interface IpQsRaw {
  success: boolean;
  message: string;
  fraud_score: number;
  proxy: boolean;
  vpn: boolean;
  tor: boolean;
}

export class RiskSourceResult {
  readonly sourceName: string;
  readonly configured: boolean;
  readonly riskScore: number;
  readonly detailText: string;
  readonly errorText: string;

  constructor(sourceName: string, configured: boolean, riskScore: number, detailText: string, errorText: string) {
    this.sourceName = sourceName;
    this.configured = configured;
    this.riskScore = riskScore;
    this.detailText = detailText;
    this.errorText = errorText;
  }
}

function textOfRaw(value: string): string {
  return typeof value === 'string' ? value.trim() : '';
}

async function fetchProxyCheck(ip: string): Promise<RiskSourceResult> {
  const url: string = `https://proxycheck.io/v2/${ip}?vpn=1&risk=1`;
  hilog.info(0x0000, TAG, 'proxycheck risk request');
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
    const raw: Record<string, Object> = JSON.parse(body) as Record<string, Object>;
    const statusObj: Object | undefined = raw['status'];
    if (typeof statusObj !== 'string' || statusObj !== 'ok') {
      throw new Error('风控服务状态异常');
    }
    const entryObj: Object | undefined = raw[ip];
    if (entryObj === undefined) {
      throw new Error('未返回该 IP 的风控数据');
    }
    const entry: ProxyCheckEntryRaw = entryObj as ProxyCheckEntryRaw;
    const riskScore: number = typeof entry.risk === 'number' && entry.risk >= 0
      ? Math.round(entry.risk) : -1;
    return new RiskSourceResult('proxycheck.io', true, riskScore, textOfRaw(entry.type), '');
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `proxycheck failed: code=${err.code} msg=${err.message}`);
    return new RiskSourceResult('proxycheck.io', true, -1, '', err.message);
  } finally {
    httpRequest.destroy();
  }
}

async function fetchAbuseIpDb(ip: string): Promise<RiskSourceResult> {
  if (ABUSEIPDB_API_KEY.length === 0) {
    return new RiskSourceResult('AbuseIPDB', false, -1, '', '未配置 key');
  }
  const url: string = `https://api.abuseipdb.com/api/v2/check?ipAddress=${ip}&maxAgeInDays=90`;
  const headers: Record<string, string> = { 'Key': ABUSEIPDB_API_KEY, 'Accept': 'application/json' };
  hilog.info(0x0000, TAG, 'abuseipdb risk request');
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request(url, {
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 8000,
      usingCache: false,
      header: headers
    });
    if (response.responseCode !== 200) {
      throw new Error(`服务返回 ${response.responseCode}`);
    }
    const body: string = typeof response.result === 'string'
      ? response.result
      : JSON.stringify(response.result);
    const raw: AbuseIpDbRaw = JSON.parse(body) as AbuseIpDbRaw;
    if (raw.data === undefined || raw.data === null) {
      throw new Error('未返回风控数据');
    }
    const riskScore: number = typeof raw.data.abuseConfidenceScore === 'number'
      && raw.data.abuseConfidenceScore >= 0 ? Math.round(raw.data.abuseConfidenceScore) : -1;
    let detail: string = textOfRaw(raw.data.usageType);
    if (raw.data.isProxy === true) {
      detail = detail.length > 0 ? `${detail} / 标记为代理` : '标记为代理';
    }
    return new RiskSourceResult('AbuseIPDB', true, riskScore, detail, '');
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `abuseipdb failed: code=${err.code} msg=${err.message}`);
    return new RiskSourceResult('AbuseIPDB', true, -1, '', err.message);
  } finally {
    httpRequest.destroy();
  }
}

async function fetchIpQs(ip: string): Promise<RiskSourceResult> {
  if (IPQS_API_KEY.length === 0) {
    return new RiskSourceResult('IPQualityScore', false, -1, '', '未配置 key');
  }
  const url: string = `https://ipqualityscore.com/api/json/ip/${IPQS_API_KEY}/${ip}?strictness=0`;
  hilog.info(0x0000, TAG, 'ipqs risk request');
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
    const raw: IpQsRaw = JSON.parse(body) as IpQsRaw;
    if (raw.success !== true) {
      throw new Error(textOfRaw(raw.message).length > 0 ? textOfRaw(raw.message) : '接口返回失败');
    }
    const riskScore: number = typeof raw.fraud_score === 'number' && raw.fraud_score >= 0
      ? Math.round(raw.fraud_score) : -1;
    const flags: string[] = [];
    if (raw.proxy === true) {
      flags.push('代理');
    }
    if (raw.vpn === true) {
      flags.push('VPN');
    }
    if (raw.tor === true) {
      flags.push('Tor');
    }
    let detail: string = '';
    for (let i: number = 0; i < flags.length; i++) {
      detail = detail.length > 0 ? `${detail} / ${flags[i]}` : flags[i];
    }
    return new RiskSourceResult('IPQualityScore', true, riskScore, detail, '');
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `ipqs failed: code=${err.code} msg=${err.message}`);
    return new RiskSourceResult('IPQualityScore', true, -1, '', err.message);
  } finally {
    httpRequest.destroy();
  }
}

export async function fetchAllRiskSources(ip: string): Promise<RiskSourceResult[]> {
  const tasks: Promise<RiskSourceResult>[] = [fetchProxyCheck(ip), fetchAbuseIpDb(ip), fetchIpQs(ip)];
  const results: RiskSourceResult[] = await Promise.all(tasks);
  return results;
}
