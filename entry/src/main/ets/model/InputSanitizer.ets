import { parseIpv6ToBigInt } from './Ipv6Subnet';

export function normalizeHalfWidth(raw: string): string {
  let result: string = '';
  for (let i = 0; i < raw.length; i++) {
    const code: number = raw.charCodeAt(i);
    if (code >= 0xFF10 && code <= 0xFF19) {
      result += String.fromCharCode(code - 0xFF10 + 0x30);
    } else if (code >= 0xFF21 && code <= 0xFF3A) {
      result += String.fromCharCode(code - 0xFF21 + 0x41);
    } else if (code >= 0xFF41 && code <= 0xFF5A) {
      result += String.fromCharCode(code - 0xFF41 + 0x61);
    } else if (code === 0xFF1A) {
      result += ':';
    } else if (code === 0xFF0E || code === 0x3002) {
      result += '.';
    } else {
      result += String.fromCharCode(code);
    }
  }
  return result;
}

function keepAllowedChars(raw: string, allowedChars: string): string {
  let result: string = '';
  for (let i = 0; i < raw.length; i++) {
    const ch: string = raw.charAt(i);
    if (allowedChars.indexOf(ch) >= 0) {
      result += ch;
    }
  }
  return result;
}

export function sanitizeIpV4Text(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789.');
}

export function sanitizeIpV6Text(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789abcdefABCDEF:');
}

export function sanitizeDigitsText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789');
}

export function sanitizeHexDigitsText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789abcdefABCDEF');
}

export function sanitizeBase32DigitsText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789abcdefghijklmnopqrstuvABCDEFGHIJKLMNOPQRSTUV');
}

export function sanitizeBase36DigitsText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ');
}

function isAllDigits(text: string): boolean {
  if (text.length === 0) {
    return false;
  }
  for (let i = 0; i < text.length; i++) {
    const ch: string = text.charAt(i);
    if (ch < '0' || ch > '9') {
      return false;
    }
  }
  return true;
}

export function validateIpInput(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const parts: string[] = trimmed.split('.');
  if (parts.length > 4) {
    return 'IP 地址最多 4 段';
  }
  for (let i: number = 0; i < parts.length; i++) {
    const part: string = parts[i];
    if (part.length === 0) {
      if (i === parts.length - 1) {
        continue;
      }
      return 'IP 段不能为空';
    }
    if (part.length > 3 || !isAllDigits(part)) {
      return '每段数值 0-255';
    }
    const value: number = parseInt(part, 10);
    if (isNaN(value) || value > 255) {
      return '每段数值 0-255';
    }
  }
  return '';
}

export function validateCompleteIp(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '请输入主机地址';
  }
  const parts: string[] = trimmed.split('.');
  if (parts.length !== 4) {
    return 'IP 地址需为 4 段，如 192.168.1.10';
  }
  for (let i: number = 0; i < parts.length; i++) {
    const part: string = parts[i];
    if (part.length === 0 || part.length > 3 || !isAllDigits(part)) {
      return 'IP 每段需为 0-255 的数字';
    }
    const value: number = parseInt(part, 10);
    if (isNaN(value) || value < 0 || value > 255) {
      return 'IP 每段需为 0-255 的数字';
    }
  }
  return '';
}

export function validatePortInput(text: string): string {
  if (text.length === 0) {
    return '';
  }
  if (!isAllDigits(text)) {
    return '端口范围 1-65535';
  }
  const value: number = parseInt(text, 10);
  if (isNaN(value) || value < 1 || value > 65535) {
    return '端口范围 1-65535';
  }
  return '';
}

export function validateCountInput(text: string, maxCount: number): string {
  if (text.length === 0) {
    return '';
  }
  if (!isAllDigits(text)) {
    return `次数范围 1-${maxCount}`;
  }
  const value: number = parseInt(text, 10);
  if (isNaN(value) || value < 1 || value > maxCount) {
    return `次数范围 1-${maxCount}`;
  }
  return '';
}

export function sanitizeDomainText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw),
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-');
}

export function validateDomainInput(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '';
  }
  if (trimmed.length > 253) {
    return '域名最长 253 字符';
  }
  const labels: string[] = trimmed.split('.');
  for (let i: number = 0; i < labels.length; i++) {
    const label: string = labels[i];
    if (label.length === 0) {
      if (i === labels.length - 1) {
        continue;
      }
      return '域名的每段不能为空';
    }
    if (label.length > 63) {
      return '域名每段最长 63 字符';
    }
    if (label.startsWith('-') || label.endsWith('-')) {
      return '域名每段不能以 - 开头或结尾';
    }
  }
  return '';
}

export function validateCompleteDomain(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '请输入域名';
  }
  if (trimmed.length > 253) {
    return '域名最长 253 字符';
  }
  const labels: string[] = trimmed.split('.');
  if (labels.length < 2) {
    return '域名需至少两段，如 www.example.com';
  }
  for (let i: number = 0; i < labels.length; i++) {
    const label: string = labels[i];
    if (label.length === 0) {
      return '域名格式不正确';
    }
    if (label.length > 63) {
      return '域名每段最长 63 字符';
    }
    if (label.startsWith('-') || label.endsWith('-')) {
      return '域名每段不能以 - 开头或结尾';
    }
  }
  return '';
}

export function sanitizeHostText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789abcdefABCDEF.:');
}

export function validateHostInput(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '';
  }
  if (trimmed.indexOf(':') >= 0) {
    return validateIpV6Input(trimmed);
  }
  return validateIpInput(trimmed);
}

function validateIpV6Input(text: string): string {
  const parts: string[] = text.split(':');
  if (parts.length > 10) {
    return 'IPv6 地址段数超限';
  }
  let emptyCount: number = 0;
  for (let i: number = 0; i < parts.length; i++) {
    const part: string = parts[i];
    if (part.length === 0) {
      emptyCount++;
      if (emptyCount > 2) {
        return 'IPv6 格式不正确';
      }
      continue;
    }
    if (part.length > 4) {
      return 'IPv6 每段最多 4 位十六进制';
    }
  }
  return '';
}

export function validateCompleteHost(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '请输入主机地址';
  }
  if (trimmed.indexOf(':') >= 0) {
    if (parseIpv6ToBigInt(trimmed) === null) {
      return 'IPv6 地址格式不正确，如 240e:e9a:100::35';
    }
    return '';
  }
  return validateCompleteIp(trimmed);
}

export function sanitizeMacText(raw: string): string {
  return keepAllowedChars(normalizeHalfWidth(raw), '0123456789abcdefABCDEF:-');
}

export function validateMacInput(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '';
  }
  const hexOnly: string = keepAllowedChars(trimmed, '0123456789abcdefABCDEF');
  if (hexOnly.length > 12) {
    return 'MAC 地址为 12 位十六进制（6 组）';
  }
  return '';
}

export function validateCompleteMac(text: string): string {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return '请输入 MAC 地址';
  }
  let hexOnly: string = '';
  for (let i: number = 0; i < trimmed.length; i++) {
    const ch: string = trimmed.charAt(i);
    if (ch === ':' || ch === '-') {
      continue;
    }
    if ('0123456789abcdefABCDEF'.indexOf(ch) < 0) {
      return 'MAC 地址含非法字符';
    }
    hexOnly += ch;
  }
  if (hexOnly.length !== 12) {
    return 'MAC 地址需为 12 位十六进制，如 AA:BB:CC:DD:EE:FF';
  }
  return '';
}

export function parseMacBytes(text: string): number[] {
  let hexOnly: string = '';
  for (let i: number = 0; i < text.length; i++) {
    const ch: string = text.charAt(i);
    if (ch !== ':' && ch !== '-') {
      hexOnly += ch;
    }
  }
  const bytes: number[] = [];
  for (let i: number = 0; i < 6; i++) {
    bytes.push(parseInt(hexOnly.substring(i * 2, i * 2 + 2), 16));
  }
  return bytes;
}
