import { parseIpToBytes } from './Ipv4Subnet';

const HEX_DIGITS: string = '0123456789abcdef';

function isHexGroup(group: string): boolean {
  if (group.length === 0 || group.length > 4) {
    return false;
  }
  for (let i = 0; i < group.length; i++) {
    if (HEX_DIGITS.indexOf(group.charAt(i)) < 0) {
      return false;
    }
  }
  return true;
}

function splitGroups(part: string): string[] {
  if (part.length === 0) {
    return [];
  }
  return part.split(':');
}

export function parseIpv6ToBigInt(text: string): bigint | null {
  let addrText: string = text.trim().toLowerCase();
  if (addrText.length === 0) {
    return null;
  }
  if (addrText.indexOf('.') >= 0) {
    const lastColonPos: number = addrText.lastIndexOf(':');
    if (lastColonPos < 0) {
      return null;
    }
    const v4Part: string = addrText.substring(lastColonPos + 1);
    const bytes: number[] = parseIpToBytes(v4Part);
    if (bytes.length !== 4) {
      return null;
    }
    const highGroup: number = ((bytes[0] << 8) | bytes[1]) & 0xFFFF;
    const lowGroup: number = ((bytes[2] << 8) | bytes[3]) & 0xFFFF;
    addrText = `${addrText.substring(0, lastColonPos + 1)}${highGroup.toString(16)}:${lowGroup.toString(16)}`;
  }
  const dcIndex: number = addrText.indexOf('::');
  let headPart: string = addrText;
  let tailPart: string = '';
  let hasDc: boolean = false;
  if (dcIndex >= 0) {
    if (addrText.indexOf('::', dcIndex + 1) >= 0) {
      return null;
    }
    hasDc = true;
    headPart = addrText.substring(0, dcIndex);
    tailPart = addrText.substring(dcIndex + 2);
  }
  const headGroups: string[] = splitGroups(headPart);
  const tailGroups: string[] = splitGroups(tailPart);
  for (let i = 0; i < headGroups.length; i++) {
    if (!isHexGroup(headGroups[i])) {
      return null;
    }
  }
  for (let i = 0; i < tailGroups.length; i++) {
    if (!isHexGroup(tailGroups[i])) {
      return null;
    }
  }
  const totalGroups: number = headGroups.length + tailGroups.length;
  let missingGroups: number = 0;
  if (hasDc) {
    missingGroups = 8 - totalGroups;
    if (missingGroups < 1) {
      return null;
    }
  } else if (totalGroups !== 8) {
    return null;
  }
  let result: bigint = 0n;
  for (let i = 0; i < headGroups.length; i++) {
    result = (result << 16n) | BigInt(parseInt(headGroups[i], 16));
  }
  for (let i = 0; i < missingGroups; i++) {
    result = result << 16n;
  }
  for (let i = 0; i < tailGroups.length; i++) {
    result = (result << 16n) | BigInt(parseInt(tailGroups[i], 16));
  }
  return result;
}

function toGroups(value: bigint): number[] {
  const groupVals: number[] = [];
  let rest: bigint = value;
  for (let i = 0; i < 8; i++) {
    groupVals.unshift(Number(rest & 0xFFFFn));
    rest = rest >> 16n;
  }
  return groupVals;
}

function padHex4(groupVal: number): string {
  let s: string = groupVal.toString(16);
  while (s.length < 4) {
    s = `0${s}`;
  }
  return s;
}

export function bigIntToFullIpv6(value: bigint): string {
  const groupVals: number[] = toGroups(value);
  const parts: string[] = [];
  for (let i = 0; i < groupVals.length; i++) {
    parts.push(padHex4(groupVals[i]));
  }
  return parts.join(':');
}

export function bigIntToCompressedIpv6(value: bigint): string {
  const groupVals: number[] = toGroups(value);
  let bestStart: number = -1;
  let bestLen: number = 1;
  let i: number = 0;
  while (i < 8) {
    if (groupVals[i] === 0) {
      let j: number = i;
      while (j < 8 && groupVals[j] === 0) {
        j++;
      }
      if (j - i > bestLen) {
        bestLen = j - i;
        bestStart = i;
      }
      i = j;
    } else {
      i++;
    }
  }
  const hexGroups: string[] = [];
  for (let k = 0; k < 8; k++) {
    hexGroups.push(groupVals[k].toString(16));
  }
  if (bestStart < 0) {
    return hexGroups.join(':');
  }
  const headText: string = hexGroups.slice(0, bestStart).join(':');
  const tailText: string = hexGroups.slice(bestStart + bestLen).join(':');
  if (headText.length === 0 && tailText.length === 0) {
    return '::';
  }
  if (headText.length === 0) {
    return `::${tailText}`;
  }
  if (tailText.length === 0) {
    return `${headText}::`;
  }
  return `${headText}::${tailText}`;
}

export function parseIpv6Prefix(text: string): number {
  let prefixText: string = text.trim();
  if (prefixText.charAt(0) === '/') {
    prefixText = prefixText.substring(1);
  }
  if (prefixText.length === 0 || prefixText.length > 3) {
    return -1;
  }
  let allDigits: boolean = true;
  for (let i = 0; i < prefixText.length; i++) {
    const ch: string = prefixText.charAt(i);
    if (ch < '0' || ch > '9') {
      allDigits = false;
      break;
    }
  }
  if (!allDigits) {
    return -1;
  }
  const prefix: number = parseInt(prefixText, 10);
  if (prefix < 0 || prefix > 128) {
    return -1;
  }
  return prefix;
}

export function getIpv6Type(value: bigint): string {
  if (value === 0n) {
    return '未指定地址 (::)';
  }
  if (value === 1n) {
    return '环回地址 (::1)';
  }
  if ((value >> 96n) === 0xFFFFn) {
    return 'IPv4 映射地址 (::ffff:0:0/96)';
  }
  if ((value >> 96n) === 0x64FF9Bn) {
    return 'NAT64 转换地址 (64:ff9b::/96)';
  }
  if ((value >> 96n) === 0x20010DB8n) {
    return '文档保留地址 (2001:db8::/32)';
  }
  if ((value >> 112n) === 0x2002n) {
    return '6to4 隧道地址 (2002::/16)';
  }
  if ((value >> 118n) === 0x3FAn) {
    return '链路本地地址 (fe80::/10)';
  }
  if ((value >> 121n) === 0x7En) {
    return '唯一本地地址 (fc00::/7)';
  }
  if ((value >> 120n) === 0xFFn) {
    return '组播地址 (ff00::/8)';
  }
  if ((value >> 125n) === 0x1n) {
    return '全球单播地址 (2000::/3)';
  }
  return '保留地址';
}
