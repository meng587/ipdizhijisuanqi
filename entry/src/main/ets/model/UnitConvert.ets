import { util } from '@kit.ArkTS';

export class DataUnitItem {
  readonly unitId: string;
  readonly unitLabel: string;
  readonly bitsPerUnit: number;

  constructor(unitId: string, unitLabel: string, bitsPerUnit: number) {
    this.unitId = unitId;
    this.unitLabel = unitLabel;
    this.bitsPerUnit = bitsPerUnit;
  }
}

export const STORAGE_UNIT_LIST: DataUnitItem[] = [
  new DataUnitItem('bit', 'bit', 1),
  new DataUnitItem('byte', 'B（字节）', 8),
  new DataUnitItem('kb', 'KB（1000 进制）', 8 * 1000),
  new DataUnitItem('kib', 'KiB（1024 进制）', 8 * 1024),
  new DataUnitItem('mb', 'MB', 8 * 1000 * 1000),
  new DataUnitItem('mib', 'MiB', 8 * 1024 * 1024),
  new DataUnitItem('gb', 'GB', 8 * 1000 * 1000 * 1000),
  new DataUnitItem('gib', 'GiB', 8 * 1024 * 1024 * 1024),
  new DataUnitItem('tb', 'TB', 8 * 1000 * 1000 * 1000 * 1000),
  new DataUnitItem('tib', 'TiB', 8 * 1024 * 1024 * 1024 * 1024),
  new DataUnitItem('pb', 'PB', 8 * 1000 * 1000 * 1000 * 1000 * 1000),
  new DataUnitItem('pib', 'PiB', 8 * 1024 * 1024 * 1024 * 1024 * 1024)
];

export const RATE_UNIT_LIST: DataUnitItem[] = [
  new DataUnitItem('bps', 'bps', 1),
  new DataUnitItem('kbps', 'Kbps', 1000),
  new DataUnitItem('mbps', 'Mbps', 1000 * 1000),
  new DataUnitItem('gbps', 'Gbps', 1000 * 1000 * 1000),
  new DataUnitItem('tbps', 'Tbps', 1000 * 1000 * 1000 * 1000)
];

export function parseDecimalValue(text: string): number | null {
  const trimmed: string = text.trim();
  if (trimmed.length === 0) {
    return null;
  }
  let dotSeen: boolean = false;
  for (let i: number = 0; i < trimmed.length; i++) {
    const ch: string = trimmed.charAt(i);
    if (ch === '.') {
      if (dotSeen || i === 0 || i === trimmed.length - 1) {
        return null;
      }
      dotSeen = true;
      continue;
    }
    if (ch < '0' || ch > '9') {
      return null;
    }
  }
  const value: number = Number(trimmed);
  if (isNaN(value) || value < 0) {
    return null;
  }
  return value;
}

export function formatConvNumber(value: number): string {
  if (isNaN(value) || !isFinite(value)) {
    return '—';
  }
  if (value === 0) {
    return '0';
  }
  const rounded: number = Number(value.toPrecision(12));
  return rounded.toString();
}

export function sanitizeDecimalText(raw: string): string {
  let result: string = '';
  let dotSeen: boolean = false;
  const normalized: string = raw;
  for (let i: number = 0; i < normalized.length; i++) {
    const ch: string = normalized.charAt(i);
    if (ch >= '0' && ch <= '9') {
      result += ch;
      continue;
    }
    if (ch === '.' && !dotSeen) {
      dotSeen = true;
      result += ch;
    }
  }
  return result;
}

export function utf8BytesOf(text: string): Uint8Array {
  const encoder: util.TextEncoder = util.TextEncoder.create('utf-8');
  return encoder.encodeInto(text);
}

export function bytesToHexPairs(bytes: Uint8Array): string {
  let result: string = '';
  for (let i: number = 0; i < bytes.length; i++) {
    if (i > 0) {
      if (i % 16 === 0) {
        result += '\n';
      } else {
        result += ' ';
      }
    }
    const hex: string = bytes[i].toString(16).toUpperCase();
    result += hex.length < 2 ? `0${hex}` : hex;
  }
  return result;
}

export function bytesToDecimalList(bytes: Uint8Array): string {
  let result: string = '';
  for (let i: number = 0; i < bytes.length; i++) {
    if (i > 0) {
      result += ' ';
    }
    result += bytes[i].toString();
  }
  return result;
}

export function codePointsText(text: string): string {
  let result: string = '';
  let index: number = 0;
  while (index < text.length) {
    const code: number = text.charCodeAt(index);
    let point: number = code;
    if (code >= 0xD800 && code <= 0xDBFF && index + 1 < text.length) {
      const next: number = text.charCodeAt(index + 1);
      if (next >= 0xDC00 && next <= 0xDFFF) {
        point = (code - 0xD800) * 0x400 + (next - 0xDC00) + 0x10000;
        index++;
      }
    }
    if (result.length > 0) {
      result += ' ';
    }
    const hex: string = point.toString(16).toUpperCase();
    const padded: string = hex.length < 4 ? '0'.repeat(4 - hex.length) + hex : hex;
    result += `U+${padded}`;
    index++;
  }
  return result;
}

export function base64OfText(text: string): string {
  const helper: util.Base64Helper = new util.Base64Helper();
  return helper.encodeToStringSync(utf8BytesOf(text));
}

export function urlEncodedOf(text: string): string {
  return encodeURIComponent(text);
}
