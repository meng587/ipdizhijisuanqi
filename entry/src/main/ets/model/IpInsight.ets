import { http } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const TAG: string = 'IpInsight';

interface IpApiInsightRaw {
  status: string;
  message: string;
  query: string;
  country: string;
  countryCode: string;
  isp: string;
  org: string;
  as: string;
  asname: string;
  reverse: string;
  mobile: boolean;
  proxy: boolean;
  hosting: boolean;
}

interface RipestatWhoisRecord {
  key: string;
  value: string;
}

interface RipestatWhoisDataRaw {
  records: RipestatWhoisRecord[][];
}

interface RipestatWhoisRaw {
  status: string;
  data: RipestatWhoisDataRaw;
}

export enum IpInsightType {
  UNKNOWN = 0,
  RESIDENTIAL = 1,
  DATACENTER = 2,
  MOBILE = 3
}

export enum IpNativeKind {
  UNKNOWN = 0,
  NATIVE = 1,
  NON_NATIVE = 2
}

export enum IpAdviceLevel {
  NOT_RECOMMENDED = 0,
  AVERAGE = 1,
  RECOMMENDED = 2
}

const IDC_KEYWORDS: string[] = [
  'cloud', 'hosting', 'host', 'data center', 'datacenter', 'server', 'vps',
  'aws', 'amazon', 'azure', 'digitalocean', 'vultr', 'linode', 'ovh', 'hetzner',
  'contabo', 'colocation', 'rack', 'cdn', 'idc',
  '阿里云', '腾讯云', '华为云', '天翼云', '移动云', '京东云', '百度云', '百度智能云',
  '火山引擎', 'ucloud', '机房', '数据中心', '世纪互联', '万网'
];

export class IpSceneAdvice {
  readonly sceneName: string;
  readonly adviceText: string;
  readonly adviceLevel: IpAdviceLevel;

  constructor(sceneName: string, adviceText: string, adviceLevel: IpAdviceLevel) {
    this.sceneName = sceneName;
    this.adviceText = adviceText;
    this.adviceLevel = adviceLevel;
  }
}

export class IpInsightReport {
  readonly queryIp: string;
  readonly ipType: IpInsightType;
  readonly ipTypeText: string;
  readonly ipTypeDesc: string;
  readonly asText: string;
  readonly ipRangeText: string;
  readonly registeredCountry: string;
  readonly geoCountryCode: string;
  readonly reverseDns: string;
  readonly nativeKind: IpNativeKind;
  readonly nativeDesc: string;
  readonly proxyTagged: boolean;
  readonly riskScore: number;
  readonly riskSummary: string;
  readonly scenes: IpSceneAdvice[];

  constructor(queryIp: string, ipType: IpInsightType, ipTypeText: string, ipTypeDesc: string,
    asText: string, ipRangeText: string, registeredCountry: string, geoCountryCode: string,
    reverseDns: string,
    nativeKind: IpNativeKind, nativeDesc: string,
    proxyTagged: boolean, riskScore: number, riskSummary: string, scenes: IpSceneAdvice[]) {
    this.queryIp = queryIp;
    this.ipType = ipType;
    this.ipTypeText = ipTypeText;
    this.ipTypeDesc = ipTypeDesc;
    this.asText = asText;
    this.ipRangeText = ipRangeText;
    this.registeredCountry = registeredCountry;
    this.geoCountryCode = geoCountryCode;
    this.reverseDns = reverseDns;
    this.nativeKind = nativeKind;
    this.nativeDesc = nativeDesc;
    this.proxyTagged = proxyTagged;
    this.riskScore = riskScore;
    this.riskSummary = riskSummary;
    this.scenes = scenes;
  }
}

function textOf(value: string): string {
  return typeof value === 'string' ? value.trim() : '';
}

function matchesAnyKeyword(text: string, keywords: string[]): boolean {
  if (text.length === 0) {
    return false;
  }
  const lower: string = text.toLowerCase();
  for (let i = 0; i < keywords.length; i++) {
    if (lower.includes(keywords[i])) {
      return true;
    }
  }
  return false;
}

function atMost(level: IpAdviceLevel, cap: IpAdviceLevel): IpAdviceLevel {
  return level > cap ? cap : level;
}

function finalizeAdvice(sceneName: string, baseText: string, level: IpAdviceLevel, issues: string[]): IpSceneAdvice {
  let text: string = baseText;
  const maxIssues: number = 2;
  const count: number = issues.length > maxIssues ? maxIssues : issues.length;
  for (let i = 0; i < count; i++) {
    text = `${text}；${issues[i]}`;
  }
  return new IpSceneAdvice(sceneName, text, level);
}

function buildEcommerceAdvice(ipType: IpInsightType, proxyTagged: boolean,
  nativeKind: IpNativeKind, abuseScore: number, externalRisk: number): IpSceneAdvice {
  let text: string;
  let level: IpAdviceLevel;
  if (ipType === IpInsightType.DATACENTER) {
    text = '机房 IP 容易封号';
    level = IpAdviceLevel.NOT_RECOMMENDED;
  } else if (ipType === IpInsightType.MOBILE) {
    text = '蜂窝网络被视为真实用户，风控友好';
    level = IpAdviceLevel.RECOMMENDED;
  } else if (ipType === IpInsightType.RESIDENTIAL) {
    if (proxyTagged) {
      text = '住宅 IP 但有代理标记，易触发风控';
      level = IpAdviceLevel.AVERAGE;
    } else {
      text = '住宅 IP 风控友好，不易封号';
      level = IpAdviceLevel.RECOMMENDED;
    }
  } else {
    text = 'IP 信息不足，无法判断';
    level = IpAdviceLevel.AVERAGE;
  }
  const issues: string[] = [];
  if (nativeKind === IpNativeKind.NON_NATIVE) {
    level = IpAdviceLevel.NOT_RECOMMENDED;
    issues.push('注册地与定位不一致，跨境登录极易触发风控');
  } else if (nativeKind === IpNativeKind.NATIVE && level === IpAdviceLevel.RECOMMENDED) {
    issues.push('原生 IP，登录环境更稳定');
  }
  if (abuseScore >= 25) {
    level = IpAdviceLevel.NOT_RECOMMENDED;
    issues.push(`已有滥用记录（AbuseIPDB 指数 ${abuseScore}%）`);
  }
  if (externalRisk >= 60) {
    level = IpAdviceLevel.NOT_RECOMMENDED;
    issues.push('多库风控分偏高');
  }
  return finalizeAdvice('电商 / 跨境登录', text, level, issues);
}

function buildStreamingAdvice(ipType: IpInsightType, proxyTagged: boolean,
  nativeKind: IpNativeKind, abuseScore: number): IpSceneAdvice {
  let text: string;
  let level: IpAdviceLevel;
  if (ipType === IpInsightType.DATACENTER) {
    text = '多数流媒体封锁机房 IP';
    level = IpAdviceLevel.NOT_RECOMMENDED;
  } else if (ipType === IpInsightType.MOBILE) {
    text = '通常可以正常使用';
    level = IpAdviceLevel.RECOMMENDED;
  } else if (ipType === IpInsightType.RESIDENTIAL) {
    if (proxyTagged) {
      text = '住宅 IP 但有代理标记，解锁可能受限';
      level = IpAdviceLevel.AVERAGE;
    } else {
      text = '住宅 IP 通常可正常解锁';
      level = IpAdviceLevel.RECOMMENDED;
    }
  } else {
    text = 'IP 信息不足，无法判断';
    level = IpAdviceLevel.AVERAGE;
  }
  const issues: string[] = [];
  if (nativeKind === IpNativeKind.NATIVE && level === IpAdviceLevel.RECOMMENDED) {
    issues.push('原生 IP，可正常解锁本地内容库');
  } else if (nativeKind === IpNativeKind.NON_NATIVE) {
    level = atMost(level, IpAdviceLevel.AVERAGE);
    issues.push('非原生 IP，可能被判定为广播 IP 而限制解锁');
  }
  if (abuseScore >= 50) {
    level = IpAdviceLevel.NOT_RECOMMENDED;
    issues.push(`滥用记录较多（AbuseIPDB 指数 ${abuseScore}%）`);
  }
  return finalizeAdvice('流媒体', text, level, issues);
}

function buildAiModelAdvice(ipType: IpInsightType, proxyTagged: boolean,
  geoCountryCode: string, abuseScore: number): IpSceneAdvice {
  let text: string;
  let level: IpAdviceLevel;
  if (ipType === IpInsightType.DATACENTER) {
    text = '部分 AI 服务限制机房 IP';
    level = IpAdviceLevel.AVERAGE;
  } else if (ipType === IpInsightType.MOBILE) {
    text = '通常不受限制';
    level = IpAdviceLevel.RECOMMENDED;
  } else if (ipType === IpInsightType.RESIDENTIAL) {
    if (proxyTagged) {
      text = '住宅 IP 但有代理标记，可能被限制';
      level = IpAdviceLevel.AVERAGE;
    } else {
      text = '住宅 IP 通常不受限制';
      level = IpAdviceLevel.RECOMMENDED;
    }
  } else {
    text = 'IP 信息不足，无法判断';
    level = IpAdviceLevel.AVERAGE;
  }
  const restrictedRegions: string[] = ['HK', 'MO'];
  let regionRestricted: boolean = false;
  for (let i = 0; i < restrictedRegions.length; i++) {
    if (geoCountryCode === restrictedRegions[i]) {
      regionRestricted = true;
    }
  }
  const issues: string[] = [];
  if (regionRestricted) {
    level = atMost(level, IpAdviceLevel.AVERAGE);
    issues.push('港澳 IP 常被 ChatGPT 等 AI 服务限制');
  }
  if (abuseScore >= 50) {
    level = IpAdviceLevel.NOT_RECOMMENDED;
    issues.push(`滥用记录较多（AbuseIPDB 指数 ${abuseScore}%）`);
  }
  return finalizeAdvice('AI 大模型', text, level, issues);
}

function buildCrawlerAdvice(ipType: IpInsightType, abuseScore: number, externalRisk: number): IpSceneAdvice {
  let text: string;
  let level: IpAdviceLevel;
  if (ipType === IpInsightType.DATACENTER) {
    text = '机房 IP 稳定高速，适合爬虫';
    level = IpAdviceLevel.RECOMMENDED;
  } else if (ipType === IpInsightType.MOBILE) {
    text = '可用但成本高，注意频控';
    level = IpAdviceLevel.AVERAGE;
  } else if (ipType === IpInsightType.RESIDENTIAL) {
    text = '可用但住宅 IP 成本较高';
    level = IpAdviceLevel.AVERAGE;
  } else {
    text = 'IP 信息不足，无法判断';
    level = IpAdviceLevel.AVERAGE;
  }
  const issues: string[] = [];
  if (abuseScore >= 25) {
    level = IpAdviceLevel.NOT_RECOMMENDED;
    issues.push(`IP 已有滥用记录（AbuseIPDB 指数 ${abuseScore}%），易被目标站点封禁`);
  }
  if (externalRisk >= 60) {
    level = atMost(level, IpAdviceLevel.AVERAGE);
    issues.push('多库风控分偏高，建议更换 IP');
  }
  return finalizeAdvice('网络爬虫', text, level, issues);
}

export function buildSceneAdvice(ipType: IpInsightType, proxyTagged: boolean,
  nativeKind: IpNativeKind, geoCountryCode: string, abuseScore: number, externalRisk: number): IpSceneAdvice[] {
  const scenes: IpSceneAdvice[] = [];
  scenes.push(buildEcommerceAdvice(ipType, proxyTagged, nativeKind, abuseScore, externalRisk));
  scenes.push(buildStreamingAdvice(ipType, proxyTagged, nativeKind, abuseScore));
  scenes.push(buildAiModelAdvice(ipType, proxyTagged, geoCountryCode, abuseScore));
  scenes.push(buildCrawlerAdvice(ipType, abuseScore, externalRisk));
  return scenes;
}

async function fetchInsightRaw(ip: string): Promise<IpApiInsightRaw> {
  const base: string = ip.length > 0 ? `http://ip-api.com/json/${ip}` : 'http://ip-api.com/json/';
  const url: string = `${base}?lang=zh-CN&fields=status,message,query,country,countryCode,isp,org,as,asname,reverse,mobile,proxy,hosting`;
  hilog.info(0x0000, TAG, 'ip-api insight request');
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request(url, {
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000,
      usingCache: false
    });
    if (response.responseCode !== 200) {
      throw new Error(`服务返回 ${response.responseCode}`);
    }
    const body: string = typeof response.result === 'string'
      ? response.result
      : JSON.stringify(response.result);
    const raw: IpApiInsightRaw = JSON.parse(body) as IpApiInsightRaw;
    if (textOf(raw.status) !== 'success') {
      throw new Error(textOf(raw.message).length > 0 ? textOf(raw.message) : '解读数据获取失败');
    }
    return raw;
  } finally {
    httpRequest.destroy();
  }
}

function ipv4ToNumber(text: string): number {
  const parts: string[] = text.split('.');
  if (parts.length !== 4) {
    return -1;
  }
  let value: number = 0;
  for (let i = 0; i < 4; i++) {
    const part: string = parts[i].trim();
    if (part.length === 0 || part.length > 3) {
      return -1;
    }
    for (let j = 0; j < part.length; j++) {
      const ch: string = part.charAt(j);
      if (ch < '0' || ch > '9') {
        return -1;
      }
    }
    const num: number = Number(part);
    if (num < 0 || num > 255) {
      return -1;
    }
    value = value * 256 + num;
  }
  return value;
}

function numberToIpv4(value: number): string {
  const a: number = Math.floor(value / 16777216) % 256;
  const b: number = Math.floor(value / 65536) % 256;
  const c: number = Math.floor(value / 256) % 256;
  const d: number = value % 256;
  return `${a}.${b}.${c}.${d}`;
}

function formatInetnum(value: string): string {
  const trimmed: string = value.trim();
  const slashIdx: number = trimmed.indexOf('/');
  if (slashIdx > 0) {
    const baseText: string = trimmed.substring(0, slashIdx);
    const prefixText: string = trimmed.substring(slashIdx + 1);
    const prefix: number = Number(prefixText);
    const base: number = ipv4ToNumber(baseText);
    if (base >= 0 && Number.isInteger(prefix) && prefix >= 0 && prefix <= 32) {
      const hostBits: number = 32 - prefix;
      const blockSize: number = Math.pow(2, hostBits);
      const start: number = Math.floor(base / blockSize) * blockSize;
      const end: number = start + blockSize - 1;
      return `${numberToIpv4(start)} - ${numberToIpv4(end)}`;
    }
  }
  return trimmed;
}

class WhoisInfo {
  readonly rangeText: string;
  readonly registeredCountry: string;

  constructor(rangeText: string, registeredCountry: string) {
    this.rangeText = rangeText;
    this.registeredCountry = registeredCountry;
  }
}

async function fetchWhoisInfo(ip: string): Promise<WhoisInfo> {
  const url: string = `https://stat.ripe.net/data/whois/data.json?resource=${ip}`;
  hilog.info(0x0000, TAG, 'ripestat whois request');
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request(url, {
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 8000,
      usingCache: false
    });
    if (response.responseCode !== 200) {
      return new WhoisInfo('—', '');
    }
    const body: string = typeof response.result === 'string' ? response.result : '';
    const raw: RipestatWhoisRaw = JSON.parse(body) as RipestatWhoisRaw;
    const groups: RipestatWhoisRecord[][] = raw.data?.records ?? [];
    let rangeText: string = '—';
    let cidrFallback: string = '';
    let countryFallback: string = '';
    for (let g = 0; g < groups.length; g++) {
      const group: RipestatWhoisRecord[] = groups[g] ?? [];
      let groupRange: string = '';
      let groupCountry: string = '';
      for (let i = 0; i < group.length; i++) {
        const key: string = typeof group[i].key === 'string' ? group[i].key : '';
        const value: string = typeof group[i].value === 'string' ? group[i].value.trim() : '';
        if (value.length === 0) {
          continue;
        }
        const lowerKey: string = key.toLowerCase();
        if (groupRange.length === 0 && (lowerKey === 'inetnum' || lowerKey === 'netrange')) {
          groupRange = formatInetnum(value);
        } else if (cidrFallback.length === 0 && lowerKey === 'cidr') {
          cidrFallback = value;
        }
        if (groupCountry.length === 0 && lowerKey === 'country') {
          groupCountry = value.toUpperCase();
        }
      }
      if (groupRange.length > 0) {
        rangeText = groupRange;
        if (groupCountry.length > 0) {
          return new WhoisInfo(rangeText, groupCountry);
        }
      }
      if (countryFallback.length === 0 && groupCountry.length > 0) {
        countryFallback = groupCountry;
      }
    }
    if (rangeText === '—' && cidrFallback.length > 0) {
      rangeText = formatInetnum(cidrFallback);
    }
    return new WhoisInfo(rangeText, countryFallback);
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `ripestat whois failed: code=${err.code} msg=${err.message}`);
    return new WhoisInfo('—', '');
  } finally {
    httpRequest.destroy();
  }
}

export async function buildIpInsight(ip: string): Promise<IpInsightReport> {
  const raw: IpApiInsightRaw = await fetchInsightRaw(ip);
  const queryIp: string = textOf(raw.query).length > 0 ? textOf(raw.query) : ip;
  const whoisTask: Promise<WhoisInfo> = fetchWhoisInfo(queryIp);
  const ispText: string = textOf(raw.isp);
  const orgText: string = textOf(raw.org);
  const asnameText: string = textOf(raw.asname);
  const asText: string = textOf(raw.as).length > 0 ? textOf(raw.as)
    : (asnameText.length > 0 ? asnameText : '—');
  const countryText: string = textOf(raw.country);
  const countryCode: string = textOf(raw.countryCode).toUpperCase();
  const reverseDns: string = textOf(raw.reverse).length > 0 ? textOf(raw.reverse) : '—';
  const isProxy: boolean = raw.proxy === true;
  const isHosting: boolean = raw.hosting === true;
  const isMobile: boolean = raw.mobile === true;
  const idcByName: boolean = matchesAnyKeyword(`${ispText} ${orgText} ${asnameText}`, IDC_KEYWORDS);

  let ipType: IpInsightType = IpInsightType.RESIDENTIAL;
  if (isHosting || idcByName) {
    ipType = IpInsightType.DATACENTER;
  } else if (isMobile) {
    ipType = IpInsightType.MOBILE;
  }

  let ipTypeText: string = '住宅 IP';
  let ipTypeDesc: string = '属于家庭宽带网络，网络行为自然，可信度高，风控友好';
  if (ipType === IpInsightType.DATACENTER) {
    ipTypeText = '机房 IP';
    ipTypeDesc = '属于数据中心 / 云服务商网络，容易被识别为代理或 VPN，黑名单风险较高';
  } else if (ipType === IpInsightType.MOBILE) {
    ipTypeText = '移动网络 IP';
    ipTypeDesc = '来自移动蜂窝网络，通常被视为真实用户流量，可信度高';
  }

  const whoisInfo: WhoisInfo = await whoisTask;
  const ipRangeText: string = whoisInfo.rangeText;
  const registeredCountry: string = whoisInfo.registeredCountry;

  let nativeKind: IpNativeKind = IpNativeKind.UNKNOWN;
  let nativeDesc: string = '未获取到 IP 段注册地信息，无法判断是否为原生 IP';
  if (registeredCountry.length > 0 && countryCode.length > 0) {
    if (registeredCountry === countryCode) {
      nativeKind = IpNativeKind.NATIVE;
      nativeDesc = `IP 注册地与实际定位一致（${countryText}），属于本地原生网络资源`;
    } else {
      nativeKind = IpNativeKind.NON_NATIVE;
      nativeDesc = `该 IP 段注册地在 ${registeredCountry}，实际定位在 ${countryText}，属于跨地区广播的 IP`;
    }
  }

  let riskSummary: string = '';
  if (ipType === IpInsightType.DATACENTER && isProxy) {
    riskSummary = '该 IP 属于机房网络且带有代理 / VPN 标记，风险较高，多数平台会重点审查';
  } else if (ipType === IpInsightType.DATACENTER) {
    riskSummary = '该 IP 属于机房网络，黑名单风险较高，流媒体与电商场景容易被限制';
  } else if (isProxy) {
    riskSummary = '该 IP 带有代理 / VPN 标记，部分平台风控较严，建议谨慎使用';
  } else if (ipType === IpInsightType.MOBILE) {
    riskSummary = '未发现代理或机房标记，属于移动蜂窝网络，风控相对友好';
  } else {
    riskSummary = '未发现代理、机房等风险标记，IP 纯净度较高，风控相对友好';
  }

  let riskScore: number = 0;
  if (ipType === IpInsightType.DATACENTER) {
    riskScore += 25;
  } else if (ipType === IpInsightType.MOBILE) {
    riskScore += 5;
  }
  if (isProxy) {
    riskScore += 40;
  }
  if (nativeKind === IpNativeKind.NON_NATIVE) {
    riskScore += 15;
  } else if (nativeKind === IpNativeKind.UNKNOWN) {
    riskScore += 5;
  }
  if (reverseDns === '—') {
    riskScore += 5;
  }
  if (riskScore > 100) {
    riskScore = 100;
  }

  return new IpInsightReport(queryIp, ipType, ipTypeText, ipTypeDesc, asText, ipRangeText,
    registeredCountry, countryCode, reverseDns,
    nativeKind, nativeDesc, isProxy, riskScore, riskSummary,
    buildSceneAdvice(ipType, isProxy, nativeKind, countryCode, -1, -1));
}
