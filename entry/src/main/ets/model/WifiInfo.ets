import { wifiManager } from '@kit.ConnectivityKit';
import { connection } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';

/** 一次 WiFi 状态快照 */
export class WifiSnapshot {
  wifiActive: boolean = false;
  connected: boolean = false;
  ssid: string = '';
  bssid: string = '';
  rssi: number = 0;
  frequency: number = 0;
  linkSpeed: number = 0;
  ifaceName: string = '';
  ipv4Text: string = '';
  maskText: string = '';
  prefixLength: number = -1;
  gatewayText: string = '';
  dnsText: string = '';
  stdLabel: string = '';
  stdDetail: string = '';
  widthText: string = '';
  errorText: string = '';
}

export function prefixToMask(prefix: number): string {
  if (prefix < 0 || prefix > 32) {
    return '';
  }
  const maskNumber: number = prefix === 0 ? 0 : (0xffffffff << (32 - prefix)) >>> 0;
  return `${(maskNumber >>> 24) & 0xff}.${(maskNumber >>> 16) & 0xff}.${(maskNumber >>> 8) & 0xff}.${maskNumber & 0xff}`;
}

export function wifiBandText(frequency: number): string {
  if (frequency <= 0) {
    return '';
  }
  if (frequency < 2500) {
    return '2.4 GHz';
  }
  if (frequency < 5925) {
    return '5 GHz';
  }
  return '6 GHz';
}

export function wifiChannelText(frequency: number): string {
  if (frequency <= 0) {
    return '';
  }
  let channel: number = 0;
  if (frequency === 2484) {
    channel = 14;
  } else if (frequency < 2500) {
    channel = Math.round((frequency - 2407) / 5);
  } else if (frequency < 5925) {
    channel = Math.round((frequency - 5000) / 5);
  } else {
    channel = Math.round((frequency - 5950) / 5);
  }
  if (channel <= 0) {
    return '';
  }
  return `信道 ${channel}`;
}

/** 协议世代：优先用 WifiCategory（4=WiFi7、3=WiFi6+、2=WiFi6），退化时按 802.11 标准推断 */
export function wifiGenerationText(category: number, standard: number): string {
  if (category === 4) {
    return 'Wi-Fi 7';
  }
  if (category === 3) {
    return 'Wi-Fi 6+';
  }
  if (category === 2) {
    return 'Wi-Fi 6';
  }
  if (standard === 6) {
    return 'Wi-Fi 6';
  }
  if (standard === 5) {
    return 'Wi-Fi 5';
  }
  if (standard === 4) {
    return 'Wi-Fi 4';
  }
  if (standard === 7) {
    return 'WiGig';
  }
  return '';
}

/** 802.11 标准代号 */
export function wifiStandardDetailText(standard: number): string {
  if (standard === 1) {
    return '802.11a';
  }
  if (standard === 2) {
    return '802.11b';
  }
  if (standard === 3) {
    return '802.11g';
  }
  if (standard === 4) {
    return '802.11n';
  }
  if (standard === 5) {
    return '802.11ac';
  }
  if (standard === 6) {
    return '802.11ax';
  }
  if (standard === 7) {
    return '802.11ad';
  }
  return '';
}

/** 信道带宽（WifiChannelWidth 枚举） */
export function wifiChannelWidthText(width: number): string {
  if (width === 0) {
    return '20 MHz';
  }
  if (width === 1) {
    return '40 MHz';
  }
  if (width === 2) {
    return '80 MHz';
  }
  if (width === 3) {
    return '160 MHz';
  }
  if (width === 4) {
    return '80+80 MHz';
  }
  return '';
}

/** 0 很弱 / 1 弱 / 2 中 / 3 强 / 4 极强 */
export function wifiSignalLevel(rssi: number): number {
  if (rssi >= -50) {
    return 4;
  }
  if (rssi >= -60) {
    return 3;
  }
  if (rssi >= -70) {
    return 2;
  }
  if (rssi >= -80) {
    return 1;
  }
  return 0;
}

export function wifiSignalLevelText(level: number): string {
  if (level === 4) {
    return '极强';
  }
  if (level === 3) {
    return '强';
  }
  if (level === 2) {
    return '中等';
  }
  if (level === 1) {
    return '偏弱';
  }
  return '很弱';
}

function isIpv4(text: string): boolean {
  return text.length > 0 && text.indexOf(':') < 0;
}

async function fillNetworkParams(snapshot: WifiSnapshot): Promise<void> {
  const netHandle: connection.NetHandle = await connection.getDefaultNet();
  const properties: connection.ConnectionProperties = await connection.getConnectionProperties(netHandle);
  snapshot.ifaceName = properties.interfaceName;
  const addresses = properties.linkAddresses;
  for (let i: number = 0; i < addresses.length; i++) {
    const address: string = addresses[i].address.address;
    if (isIpv4(address)) {
      snapshot.ipv4Text = address;
      snapshot.prefixLength = addresses[i].prefixLength;
      snapshot.maskText = prefixToMask(addresses[i].prefixLength);
      break;
    }
  }
  const routes = properties.routes;
  for (let i: number = 0; i < routes.length; i++) {
    const gateway: string = routes[i].gateway.address;
    if (isIpv4(gateway) && gateway !== '0.0.0.0') {
      snapshot.gatewayText = gateway;
      break;
    }
  }
  const dnsList: string[] = [];
  for (let i: number = 0; i < properties.dnses.length; i++) {
    const dns: string = properties.dnses[i].address;
    if (dns.length > 0) {
      dnsList.push(dns);
    }
  }
  snapshot.dnsText = dnsList.join('\n');
}

/** 读取当前 WiFi 连接与网络参数；不抛异常，失败原因写入 errorText */
export async function loadWifiSnapshot(): Promise<WifiSnapshot> {
  const snapshot: WifiSnapshot = new WifiSnapshot();
  try {
    snapshot.wifiActive = wifiManager.isWifiActive();
  } catch (err) {
    snapshot.wifiActive = false;
  }
  if (snapshot.wifiActive) {
    try {
      const linked: wifiManager.WifiLinkedInfo = await wifiManager.getLinkedInfo();
      snapshot.ssid = linked.ssid;
      snapshot.bssid = linked.bssid;
      snapshot.rssi = linked.rssi;
      snapshot.frequency = linked.frequency;
      snapshot.linkSpeed = linked.linkSpeed;
      snapshot.connected = linked.connState === wifiManager.ConnState.CONNECTED;
      snapshot.stdLabel = wifiGenerationText(linked.supportedWifiCategory as number, linked.wifiStandard as number);
      snapshot.stdDetail = wifiStandardDetailText(linked.wifiStandard as number);
      snapshot.widthText = wifiChannelWidthText(linked.channelWidth as number);
      if (!snapshot.connected) {
        snapshot.errorText = 'WiFi 已开启，但当前未连接到热点';
      }
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      if (error.code === 2501001) {
        snapshot.errorText = 'WiFi 已关闭';
      } else if (error.code === 201) {
        snapshot.errorText = '未获得 WiFi 信息权限';
      } else {
        snapshot.errorText = '读取 WiFi 信息失败';
      }
    }
  } else {
    snapshot.errorText = 'WiFi 已关闭，当前可能在使用移动网络';
  }
  try {
    await fillNetworkParams(snapshot);
  } catch (err) {
    if (snapshot.errorText.length === 0) {
      snapshot.errorText = '未获取到本机网络参数';
    }
  }
  return snapshot;
}

/** 附近扫描到的一个热点 */
export class WifiNeighbor {
  ssid: string = '';
  bssid: string = '';
  rssi: number = 0;
  frequency: number = 0;
  securityType: number = 0;
  connected: boolean = false;
  hidden: boolean = false;
  stdLabel: string = '';
  widthText: string = '';
}

export function wifiSecurityText(type: number): string {
  if (type === 1) {
    return '开放';
  }
  if (type === 2) {
    return 'WEP';
  }
  if (type === 3) {
    return 'WPA2';
  }
  if (type === 4) {
    return 'WPA3';
  }
  if (type === 5) {
    return 'WPA-企业';
  }
  if (type === 6) {
    return 'WPA3-企业';
  }
  if (type === 7) {
    return 'OWE';
  }
  if (type === 8) {
    return 'WAPI-证书';
  }
  if (type === 9) {
    return 'WAPI-PSK';
  }
  return '未知加密';
}

/** 扫描附近 WiFi：先触发一次扫描，随后读取扫描结果并按信号强度排序（同名只保留最强） */
export async function scanWifiNeighbors(currentBssid: string): Promise<WifiNeighbor[]> {
  try {
    wifiManager.startScan();
  } catch (err) {
  }
  await new Promise<void>((resolve: () => void): void => {
    setTimeout((): void => {
      resolve();
    }, 1200);
  });
  const raw: WifiNeighbor[] = [];
  try {
    const infos: wifiManager.WifiScanInfo[] = wifiManager.getScanInfoList();
    for (let i: number = 0; i < infos.length; i++) {
      const info: wifiManager.WifiScanInfo = infos[i];
      const item: WifiNeighbor = new WifiNeighbor();
      item.ssid = info.ssid;
      item.hidden = info.ssid.length === 0;
      item.bssid = info.bssid;
      item.rssi = info.rssi;
      item.frequency = info.frequency;
      item.securityType = info.securityType as number;
      item.connected = currentBssid.length > 0 && info.bssid === currentBssid;
      item.stdLabel = wifiGenerationText(info.supportedWifiCategory as number, 0);
      item.widthText = wifiChannelWidthText(info.channelWidth as number);
      raw.push(item);
    }
  } catch (err) {
  }
  const merged: WifiNeighbor[] = [];
  for (let i: number = 0; i < raw.length; i++) {
    const item: WifiNeighbor = raw[i];
    let found: boolean = false;
    for (let j: number = 0; j < merged.length; j++) {
      const sameName: boolean = item.hidden
        ? (merged[j].hidden && merged[j].bssid === item.bssid)
        : (!merged[j].hidden && merged[j].ssid === item.ssid);
      if (sameName) {
        found = true;
        if (item.rssi > merged[j].rssi) {
          merged[j] = item;
        }
        break;
      }
    }
    if (!found) {
      merged.push(item);
    }
  }
  merged.sort((a: WifiNeighbor, b: WifiNeighbor): number => b.rssi - a.rssi);
  return merged;
}
