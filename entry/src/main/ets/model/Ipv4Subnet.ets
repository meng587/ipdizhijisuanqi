export function parseIpToBytes(ipText: string): number[] {
  const parts: string[] = ipText.trim().split('.');
  if (parts.length !== 4) {
    return [];
  }
  const bytes: number[] = [];
  for (let i = 0; i < parts.length; i++) {
    const seg: string = parts[i];
    if (seg.length === 0 || seg.length > 3) {
      return [];
    }
    let allDigits: boolean = true;
    for (let j = 0; j < seg.length; j++) {
      const ch: string = seg.charAt(j);
      if (ch < '0' || ch > '9') {
        allDigits = false;
        break;
      }
    }
    if (!allDigits) {
      return [];
    }
    const num: number = parseInt(seg, 10);
    if (num < 0 || num > 255) {
      return [];
    }
    bytes.push(num);
  }
  return bytes;
}

export function ipBytesToInt(bytes: number[]): number {
  return (bytes[0] * 16777216 + bytes[1] * 65536 + bytes[2] * 256 + bytes[3]) >>> 0;
}

export function intToIpText(value: number): string {
  const a: number = Math.floor(value / 16777216) % 256;
  const b: number = Math.floor(value / 65536) % 256;
  const c: number = Math.floor(value / 256) % 256;
  const d: number = value % 256;
  return `${a}.${b}.${c}.${d}`;
}

export function prefixToMaskInt(prefix: number): number {
  if (prefix <= 0) {
    return 0;
  }
  return (0xFFFFFFFF << (32 - prefix)) >>> 0;
}

export function intToBinaryText(value: number): string {
  let result: string = '';
  for (let octet = 0; octet < 4; octet++) {
    if (octet > 0) {
      result += '.';
    }
    const byteVal: number = Math.floor(value / Math.pow(2, (3 - octet) * 8)) % 256;
    let byteBits: string = '';
    for (let bit = 7; bit >= 0; bit--) {
      byteBits += (Math.floor(byteVal / Math.pow(2, bit)) % 2).toString();
    }
    result += byteBits;
  }
  return result;
}

export function parseMaskToPrefix(maskText: string): number {
  const trimmed: string = maskText.trim();
  if (trimmed.length === 0) {
    return -1;
  }
  if (trimmed.indexOf('.') >= 0) {
    const bytes: number[] = parseIpToBytes(trimmed);
    if (bytes.length !== 4) {
      return -1;
    }
    const maskInt: number = ipBytesToInt(bytes);
    const inverted: number = (~maskInt) >>> 0;
    if (inverted !== 0 && (((inverted + 1) & inverted) !== 0)) {
      return -1;
    }
    let prefix: number = 0;
    let rest: number = maskInt;
    while (rest !== 0) {
      prefix += rest & 1;
      rest = rest >>> 1;
    }
    return prefix;
  }
  let cidrText: string = trimmed;
  if (cidrText.charAt(0) === '/') {
    cidrText = cidrText.substring(1);
  }
  if (cidrText.length === 0 || cidrText.length > 2) {
    return -1;
  }
  let allDigits: boolean = true;
  for (let i = 0; i < cidrText.length; i++) {
    const ch: string = cidrText.charAt(i);
    if (ch < '0' || ch > '9') {
      allDigits = false;
      break;
    }
  }
  if (!allDigits) {
    return -1;
  }
  const prefix: number = parseInt(cidrText, 10);
  if (prefix < 0 || prefix > 32) {
    return -1;
  }
  return prefix;
}

export function getIpCategory(firstByte: number): string {
  if (firstByte === 127) {
    return 'A 类（环回地址）';
  }
  if (firstByte >= 1 && firstByte <= 126) {
    return 'A 类';
  }
  if (firstByte >= 128 && firstByte <= 191) {
    return 'B 类';
  }
  if (firstByte >= 192 && firstByte <= 223) {
    return 'C 类';
  }
  if (firstByte >= 224 && firstByte <= 239) {
    return 'D 类（组播）';
  }
  if (firstByte >= 240 && firstByte <= 255) {
    return 'E 类（实验保留）';
  }
  return '保留（本网络）';
}

export function getIpUsage(bytes: number[]): string {
  if (bytes[0] === 0) {
    return '本网络地址（0.0.0.0/8，RFC 1122）';
  }
  if (bytes[0] === 10) {
    return '私有地址（RFC 1918）';
  }
  if (bytes[0] === 172 && bytes[1] >= 16 && bytes[1] <= 31) {
    return '私有地址（RFC 1918）';
  }
  if (bytes[0] === 192 && bytes[1] === 168) {
    return '私有地址（RFC 1918）';
  }
  if (bytes[0] === 127) {
    return '环回地址（127.0.0.0/8）';
  }
  if (bytes[0] === 169 && bytes[1] === 254) {
    return '链路本地地址（Link-Local）';
  }
  if (bytes[0] === 100 && bytes[1] >= 64 && bytes[1] <= 127) {
    return '运营商级 NAT 地址（RFC 6598）';
  }
  if (bytes[0] >= 224 && bytes[0] <= 239) {
    return '组播地址（224.0.0.0/4）';
  }
  if (bytes[0] >= 240) {
    return '保留地址（240.0.0.0/4，含受限广播）';
  }
  return '公网地址';
}
