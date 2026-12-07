import { http, connection } from '@kit.NetworkKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';

const TAG: string = 'IpLookup';

interface IpApiRaw {
  status: string;
  message: string;
  query: string;
  country: string;
  countryCode: string;
  regionName: string;
  city: string;
  isp: string;
  timezone: string;
}

interface PconlineRaw {
  ip: string;
  pro: string;
  proCode: string;
  city: string;
  addr: string;
  err: string;
}

interface IpInfoRaw {
  ip: string;
  city: string;
  region: string;
  country: string;
  org: string;
  timezone: string;
}

interface BaiduOpenItem {
  location: string;
  origip: string;
}

interface BaiduOpenRaw {
  status: string;
  msg: string;
  data: BaiduOpenItem[];
}

const BAIDU_FOREIGN_COUNTRIES: string[] = ['日本', '韩国', '朝鲜', '蒙古', '越南', '老挝', '柬埔寨',
  '泰国', '缅甸', '马来西亚', '新加坡', '印度尼西亚', '印尼', '菲律宾', '印度', '巴基斯坦',
  '孟加拉国', '尼泊尔', '斯里兰卡', '哈萨克斯坦', '伊朗', '伊拉克', '沙特阿拉伯', '阿联酋',
  '以色列', '土耳其', '俄罗斯', '乌克兰', '英国', '法国', '德国', '意大利', '西班牙',
  '葡萄牙', '荷兰', '比利时', '瑞士', '奥地利', '瑞典', '挪威', '芬兰', '丹麦', '波兰',
  '捷克', '匈牙利', '爱尔兰', '美国', '加拿大', '墨西哥', '巴西', '阿根廷', '智利',
  '澳大利亚', '新西兰', '南非', '埃及'];

const CHINESE_COUNTRY_NAMES: string[] = ['中国', '香港', '台湾', '澳门'].concat(BAIDU_FOREIGN_COUNTRIES);
const CHINESE_COUNTRY_CODES: string[] = ['CN', 'HK', 'TW', 'MO',
  'JP', 'KR', 'KP', 'MN', 'VN', 'LA', 'KH',
  'TH', 'MM', 'MY', 'SG', 'ID', 'ID', 'PH', 'IN', 'PK',
  'BD', 'NP', 'LK', 'KZ', 'IR', 'IQ', 'SA', 'AE',
  'IL', 'TR', 'RU', 'UA', 'GB', 'FR', 'DE', 'IT', 'ES',
  'PT', 'NL', 'BE', 'CH', 'AT', 'SE', 'NO', 'FI', 'DK', 'PL',
  'CZ', 'HU', 'IE', 'US', 'CA', 'MX', 'BR', 'AR', 'CL',
  'AU', 'NZ', 'ZA', 'EG'];

function chineseCountryToCode(name: string): string {
  const v: string = name.trim();
  for (let i = 0; i < CHINESE_COUNTRY_NAMES.length; i++) {
    if (v.startsWith(CHINESE_COUNTRY_NAMES[i])) {
      return CHINESE_COUNTRY_CODES[i];
    }
  }
  return '—';
}

export class IpLocationInfo {
  readonly query: string;
  readonly country: string;
  readonly region: string;
  readonly city: string;
  readonly isp: string;
  readonly timezone: string;
  readonly countryCode: string;

  constructor(query: string, country: string, region: string, city: string, isp: string, timezone: string,
    countryCode: string) {
    this.query = query;
    this.country = country;
    this.region = region;
    this.city = city;
    this.isp = isp;
    this.timezone = timezone;
    this.countryCode = countryCode;
  }
}

export class IpSourceResult {
  readonly sourceName: string;
  readonly info: IpLocationInfo | null;
  readonly errorText: string;

  constructor(sourceName: string, info: IpLocationInfo | null, errorText: string) {
    this.sourceName = sourceName;
    this.info = info;
    this.errorText = errorText;
  }
}

export class IpDisplayResult {
  readonly title: string;
  readonly subtitle: string;
  readonly info: IpLocationInfo | null;
  readonly detailText: string;
  readonly ispText: string;
  readonly timezoneText: string;

  constructor(title: string, subtitle: string, info: IpLocationInfo | null, detailText: string,
    ispText: string, timezoneText: string) {
    this.title = title;
    this.subtitle = subtitle;
    this.info = info;
    this.detailText = detailText;
    this.ispText = ispText;
    this.timezoneText = timezoneText;
  }
}

class LocationGroup {
  infos: IpLocationInfo[];
  names: string[];

  constructor() {
    this.infos = [];
    this.names = [];
  }
}

function normalizeText(value: string): string {
  return value.trim().toLowerCase();
}

function normalizeCountry(value: string): string {
  const v: string = normalizeText(value);
  if (v === 'cn' || v === 'china' || v === '中国') {
    return '中国';
  }
  if (v === 'us' || v === 'usa' || v === 'united states' || v === '美国') {
    return '美国';
  }
  return v;
}

function normalizeRegion(value: string): string {
  const v: string = value.trim();
  const suffixes: string[] = ['壮族自治区', '回族自治区', '维吾尔自治区', '特别行政区', '自治区', '省', '市'];
  for (let i: number = 0; i < suffixes.length; i++) {
    if (v.endsWith(suffixes[i]) && v.length > suffixes[i].length) {
      return v.substring(0, v.length - suffixes[i].length).toLowerCase();
    }
  }
  return normalizeText(v);
}

function normalizeCity(value: string): string {
  const v: string = value.trim();
  if (v.endsWith('市') && v.length > 1) {
    return v.substring(0, v.length - 1).toLowerCase();
  }
  return normalizeText(v);
}

function isMissing(value: string): boolean {
  const v: string = value.trim();
  return v.length === 0 || v === '—';
}

function fieldCompatible(a: string, b: string, normalizer: (value: string) => string): boolean {
  if (isMissing(a) || isMissing(b)) {
    return true;
  }
  return normalizer(a) === normalizer(b);
}

function resultsCompatible(a: IpLocationInfo, b: IpLocationInfo): boolean {
  if (isMissing(a.country) || isMissing(b.country)) {
    return false;
  }
  if (normalizeCountry(a.country) !== normalizeCountry(b.country)) {
    return false;
  }
  if (!fieldCompatible(a.region, b.region, normalizeRegion)) {
    return false;
  }
  return fieldCompatible(a.city, b.city, normalizeCity);
}

function groupCompatible(group: LocationGroup, info: IpLocationInfo): boolean {
  for (let i: number = 0; i < group.infos.length; i++) {
    if (!resultsCompatible(group.infos[i], info)) {
      return false;
    }
  }
  return true;
}

function firstKnown(values: string[]): string {
  for (let i: number = 0; i < values.length; i++) {
    if (!isMissing(values[i])) {
      return values[i];
    }
  }
  return '—';
}

export function buildDisplayResults(results: IpSourceResult[]): IpDisplayResult[] {
  const display: IpDisplayResult[] = [];
  const groups: LocationGroup[] = [];
  for (let i: number = 0; i < results.length; i++) {
    const item: IpSourceResult = results[i];
    if (item.info === null) {
      display.push(new IpDisplayResult(item.sourceName, '', null, item.errorText, '', ''));
      continue;
    }
    let matched: LocationGroup | null = null;
    for (let j: number = 0; j < groups.length; j++) {
      if (groupCompatible(groups[j], item.info)) {
        matched = groups[j];
        break;
      }
    }
    if (matched === null) {
      const group: LocationGroup = new LocationGroup();
      group.infos.push(item.info);
      group.names.push(item.sourceName);
      groups.push(group);
    } else {
      matched.infos.push(item.info);
      matched.names.push(item.sourceName);
    }
  }
  for (let i: number = 0; i < groups.length; i++) {
    const group: LocationGroup = groups[i];
    const countries: string[] = [];
    const regions: string[] = [];
    const cities: string[] = [];
    const queries: string[] = [];
    const isps: string[] = [];
    const timezones: string[] = [];
    const codes: string[] = [];
    for (let j: number = 0; j < group.infos.length; j++) {
      const info: IpLocationInfo = group.infos[j];
      queries.push(info.query);
      countries.push(info.country);
      regions.push(info.region);
      cities.push(info.city);
      codes.push(info.countryCode);
      if (!isMissing(info.isp) && isps.indexOf(info.isp) < 0) {
        isps.push(info.isp);
      }
      if (!isMissing(info.timezone) && timezones.indexOf(info.timezone) < 0) {
        timezones.push(info.timezone);
      }
    }
    const mergedInfo: IpLocationInfo = new IpLocationInfo(firstKnown(queries), firstKnown(countries),
      firstKnown(regions), firstKnown(cities), '', '', firstKnown(codes));
    const title: string = group.infos.length === 1
      ? group.names[0]
      : `${group.infos.length} 个数据源结果一致`;
    const subtitle: string = group.infos.length === 1 ? '' : group.names.join('、');
    display.push(new IpDisplayResult(title, subtitle, mergedInfo, '',
      isps.length > 0 ? isps.join(' / ') : '—',
      timezones.length > 0 ? timezones.join(' / ') : '—'));
  }
  return display;
}

function orDash(value: string): string {
  return typeof value === 'string' && value.length > 0 ? value : '—';
}

function extractJsonBody(raw: string): string {
  const start: number = raw.indexOf('{');
  const end: number = raw.lastIndexOf('}');
  if (start < 0 || end <= start) {
    return '';
  }
  return raw.substring(start, end + 1);
}

function extractIspFromAddr(addr: string): string {
  const trimmed: string = addr.trim();
  const lastSpace: number = trimmed.lastIndexOf(' ');
  if (lastSpace < 0) {
    return '';
  }
  return trimmed.substring(lastSpace + 1);
}

async function fetchPconline(ip: string): Promise<IpLocationInfo> {
  const url: string = ip.length > 0
    ? `https://whois.pconline.com.cn/ipJson.jsp?ip=${ip}&json=true`
    : 'https://whois.pconline.com.cn/ipJson.jsp?json=true';
  hilog.info(0x0000, TAG, 'pconline request');
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request(url, {
      expectDataType: http.HttpDataType.ARRAY_BUFFER,
      connectTimeout: 5000,
      readTimeout: 5000,
      usingCache: false
    });
    if (response.responseCode !== 200) {
      throw new Error(`pconline 返回 ${response.responseCode}`);
    }
    if (!(response.result instanceof ArrayBuffer)) {
      throw new Error('pconline 响应格式异常');
    }
    const decoder: util.TextDecoder = util.TextDecoder.create('gbk', { ignoreBOM: true });
    const body: string = decoder.decodeWithStream(new Uint8Array(response.result));
    const raw: PconlineRaw = JSON.parse(extractJsonBody(body)) as PconlineRaw;
    if (raw.err.length > 0 && raw.err !== 'noprovince') {
      throw new Error(raw.err);
    }
    const queryIp: string = orDash(raw.ip) === '—' ? ip : raw.ip;
    if (raw.err === 'noprovince') {
      const countryText: string = raw.addr.trim();
      return new IpLocationInfo(queryIp, countryText.length > 0 ? countryText : '境外', '—', '—', '—', '—',
        chineseCountryToCode(countryText));
    }
    const ispText: string = extractIspFromAddr(raw.addr);
    return new IpLocationInfo(queryIp, '中国', orDash(raw.pro), orDash(raw.city),
      ispText.length > 0 ? ispText : '—', '—', 'CN');
  } finally {
    httpRequest.destroy();
  }
}

async function fetchIpApi(ip: string): Promise<IpLocationInfo> {
  const base: string = ip.length > 0 ? `http://ip-api.com/json/${ip}` : 'http://ip-api.com/json/';
  const url: string = `${base}?lang=zh-CN&fields=status,message,query,country,countryCode,regionName,city,isp,timezone`;
  hilog.info(0x0000, TAG, 'ip-api request');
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
    const raw: IpApiRaw = JSON.parse(body) as IpApiRaw;
    if (raw.status !== 'success') {
      throw new Error(raw.message.length > 0 ? raw.message : '查询失败');
    }
    return new IpLocationInfo(orDash(raw.query), orDash(raw.country), orDash(raw.regionName),
      orDash(raw.city), orDash(raw.isp), orDash(raw.timezone), orDash(raw.countryCode).toUpperCase());
  } finally {
    httpRequest.destroy();
  }
}

async function fetchIpInfo(ip: string): Promise<IpLocationInfo> {
  const url: string = ip.length > 0 ? `https://ipinfo.io/${ip}/json` : 'https://ipinfo.io/json';
  hilog.info(0x0000, TAG, 'ipinfo request');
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
    const raw: IpInfoRaw = JSON.parse(body) as IpInfoRaw;
    return new IpLocationInfo(orDash(raw.ip), orDash(raw.country), orDash(raw.region),
      orDash(raw.city), orDash(raw.org), orDash(raw.timezone),
      typeof raw.country === 'string' && raw.country.length === 2 ? raw.country.toUpperCase() : '—');
  } finally {
    httpRequest.destroy();
  }
}

interface SelfIpApiRaw {
  status: string;
  query: string;
}

export async function fetchSelfIpv4(): Promise<string> {
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request('https://ip.3322.net', {
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000,
      usingCache: false
    });
    if (response.responseCode === 200) {
      const body: string = typeof response.result === 'string' ? response.result : '';
      const ip: string = body.trim();
      if (ip.length > 0 && ip.indexOf('.') >= 0) {
        return ip;
      }
    }
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `3322 failed: code=${err.code} msg=${err.message}`);
  } finally {
    httpRequest.destroy();
  }
  const fallbackRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await fallbackRequest.request('http://ip-api.com/json/?fields=status,query', {
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000,
      usingCache: false
    });
    if (response.responseCode === 200) {
      const body: string = typeof response.result === 'string' ? response.result : JSON.stringify(response.result);
      const raw: SelfIpApiRaw = JSON.parse(body) as SelfIpApiRaw;
      if (raw.status === 'success' && typeof raw.query === 'string' && raw.query.indexOf('.') >= 0) {
        return raw.query;
      }
    }
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `ip-api self failed: code=${err.code} msg=${err.message}`);
  } finally {
    fallbackRequest.destroy();
  }
  return '';
}

function parseBaiduLocation(location: string, queryIp: string): IpLocationInfo {
  const rawParts: string[] = location.split(' ');
  const parts: string[] = [];
  for (let i: number = 0; i < rawParts.length; i++) {
    const p: string = rawParts[i].trim();
    if (p.length > 0) {
      parts.push(p);
    }
  }
  if (parts.length === 0) {
    throw new Error('无归属结果');
  }
  const place: string = parts[0];
  const isp: string = parts.length >= 2 ? parts[parts.length - 1] : '—';
  const shengIdx: number = place.indexOf('省');
  if (shengIdx >= 0) {
    const city: string = place.substring(shengIdx + 1);
    return new IpLocationInfo(queryIp, '中国', place.substring(0, shengIdx + 1),
      city.length > 0 ? city : '—', isp, '—', 'CN');
  }
  const zizhiIdx: number = place.indexOf('自治区');
  if (zizhiIdx >= 0) {
    const city: string = place.substring(zizhiIdx + 3);
    return new IpLocationInfo(queryIp, '中国', place.substring(0, zizhiIdx + 3),
      city.length > 0 ? city : '—', isp, '—', 'CN');
  }
  const tebieIdx: number = place.indexOf('特别行政区');
  if (tebieIdx >= 0) {
    const city: string = place.substring(tebieIdx + 5);
    return new IpLocationInfo(queryIp, '中国', place.substring(0, tebieIdx + 5),
      city.length > 0 ? city : '—', isp, '—', 'CN');
  }
  const shiIdx: number = place.indexOf('市');
  if (shiIdx >= 1 && shiIdx <= 2) {
    const city: string = place.substring(shiIdx + 1);
    return new IpLocationInfo(queryIp, '中国', place.substring(0, shiIdx + 1),
      city.length > 0 ? city : '—', isp, '—', 'CN');
  }
  for (let i: number = 0; i < BAIDU_FOREIGN_COUNTRIES.length; i++) {
    const c: string = BAIDU_FOREIGN_COUNTRIES[i];
    if (place.startsWith(c) && place.length > c.length) {
      return new IpLocationInfo(queryIp, c, '—', place.substring(c.length), '—', '—',
        chineseCountryToCode(c));
    }
  }
  return new IpLocationInfo(queryIp, place, '—', '—', '—', '—', chineseCountryToCode(place));
}

async function fetchBaidu(ip: string): Promise<IpLocationInfo> {
  let queryIp: string = ip;
  if (queryIp.length === 0) {
    queryIp = await fetchSelfIpv4();
  }
  const url: string = `https://opendata.baidu.com/api.php?query=${queryIp}&co=&resource_id=6006&oe=utf8`;
  hilog.info(0x0000, TAG, 'baidu request');
  const httpRequest: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await httpRequest.request(url, {
      method: http.RequestMethod.GET,
      header: { 'User-Agent': 'Mozilla/5.0 (Linux; Android 10) AppleWebKit/537.36' },
      expectDataType: http.HttpDataType.STRING,
      connectTimeout: 5000,
      readTimeout: 5000,
      usingCache: false
    });
    if (response.responseCode !== 200) {
      throw new Error(`服务返回 ${response.responseCode}`);
    }
    const body: string = typeof response.result === 'string' ? response.result : '';
    const raw: BaiduOpenRaw = JSON.parse(body) as BaiduOpenRaw;
    const msg: string = typeof raw.msg === 'string' ? raw.msg : '';
    if (raw.status !== '0' || raw.data === undefined || raw.data.length === 0) {
      throw new Error(msg.length > 0 ? msg : '无归属结果');
    }
    const locationText: string = typeof raw.data[0].location === 'string' ? raw.data[0].location : '';
    return parseBaiduLocation(locationText, queryIp);
  } finally {
    httpRequest.destroy();
  }
}

function wrapSource(sourceName: string, task: Promise<IpLocationInfo>): Promise<IpSourceResult> {
  return task
    .then((info: IpLocationInfo): IpSourceResult => new IpSourceResult(sourceName, info, ''))
    .catch((error: BusinessError): IpSourceResult => {
      hilog.warn(0x0000, TAG, `${sourceName} failed: code=${error.code} msg=${error.message}`);
      return new IpSourceResult(sourceName, null, error.message);
    });
}

export async function lookupAllSources(ip: string): Promise<IpSourceResult[]> {
  const tasks: Promise<IpSourceResult>[] = [
    wrapSource('太平洋 whois（国内）', fetchPconline(ip)),
    wrapSource('百度 opendata（国内）', fetchBaidu(ip)),
    wrapSource('ip-api.com', fetchIpApi(ip)),
    wrapSource('ipinfo.io', fetchIpInfo(ip))
  ];
  return Promise.all(tasks);
}

export async function getLocalIpAddress(): Promise<string> {
  const netHandle: connection.NetHandle = await connection.getDefaultNet();
  const properties: connection.ConnectionProperties = await connection.getConnectionProperties(netHandle);
  const addresses = properties.linkAddresses;
  for (let i: number = 0; i < addresses.length; i++) {
    const address: string = addresses[i].address.address;
    if (address.indexOf(':') < 0) {
      return address;
    }
  }
  if (addresses.length > 0) {
    return addresses[0].address.address;
  }
  return '';
}
