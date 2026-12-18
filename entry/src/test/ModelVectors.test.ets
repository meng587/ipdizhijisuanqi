import { describe, it, expect } from '@ohos/hypium';
import {
  parseIpToBytes, ipBytesToInt, intToIpText, prefixToMaskInt, parseMaskToPrefix,
  intToBinaryText, getIpCategory, getIpUsage
} from '../main/ets/model/Ipv4Subnet';
import {
  parseIpv6ToBigInt, bigIntToFullIpv6, bigIntToCompressedIpv6, parseIpv6Prefix, getIpv6Type
} from '../main/ets/model/Ipv6Subnet';
import { buildFlsmSubnets, buildVlsmSubnets, SplitResult } from '../main/ets/model/SubnetSplit';
import {
  normalizeHalfWidth, sanitizeIpV4Text, sanitizeIpV6Text, sanitizeDigitsText, sanitizeHexDigitsText,
  sanitizeDomainText, validateIpInput, validateCompleteIp, validatePortInput, validateCountInput,
  validateHostInput, validateCompleteHost, validateDomainInput, validateCompleteDomain,
  validateMacInput, validateCompleteMac, parseMacBytes
} from '../main/ets/model/InputSanitizer';
import { parseNumberInBase } from '../main/ets/model/BaseConvert';
import {
  V4ParseCase, V4MaskToPrefixCase, V4PrefixToMaskCase, V4BinaryCase, V4CategoryCase, V4UsageCase,
  V6ValidCase, V6PrefixCase, VectorSubnet, FLSMCase, FLSMErrorCase, VLSMCase, VLSMErrorCase,
  SanTextPairCase, ValidateCase, MacBytesCase, BaseParseCase,
  V4_PARSE, V4_MASK_TO_PREFIX, V4_PREFIX_TO_MASK, V4_BINARY, V4_CATEGORY, V4_USAGE,
  V6_VALID, V6_INVALID, V6_PREFIX, SPLIT_FLSM, SPLIT_FLSM_ERRORS, SPLIT_VLSM, SPLIT_VLSM_ERRORS,
  SAN_TEXT_PAIRS, SAN_VALIDATE_CASES, SAN_MAC_BYTES, BASE_PARSE
} from './ModelVectorsData';

let checked: number = 0;
const failures: string[] = [];

function check(name: string, expected: string, actual: string): void {
  checked++;
  if (expected !== actual) {
    failures.push(`${name}: expected ${expected}, got ${actual}`);
  }
}

function ipBytesJson(text: string): string {
  const bytes: number[] = parseIpToBytes(text);
  return bytes.length === 4 ? JSON.stringify(bytes) : 'null';
}

function resultLines(result: SplitResult): string {
  const lines: string[] = [];
  for (const s of result.subnets) {
    lines.push(`${s.cidrText}|${s.maskText}|${s.rangeText}|${s.broadcastText}|${s.usableCount}|${s.hostsNeeded}`);
  }
  return JSON.stringify(lines);
}

function vectorSubnetLines(subnets: VectorSubnet[]): string {
  const lines: string[] = [];
  for (const s of subnets) {
    lines.push(`${s.cidr}|${s.mask}|${s.range}|${s.broadcast}|${s.usable}|${s.hostsNeeded}`);
  }
  return JSON.stringify(lines);
}

function runIpv4(): void {
  for (const c of V4_PARSE) {
    check(`ipv4.parse(${c.input})`, JSON.stringify(c.bytes), ipBytesJson(c.input));
  }
  for (const c of V4_MASK_TO_PREFIX) {
    check(`ipv4.parseMaskToPrefix(${c.input})`, `${c.prefix}`, `${parseMaskToPrefix(c.input)}`);
  }
  for (const c of V4_PREFIX_TO_MASK) {
    check(`ipv4.prefixToMask(${c.prefix})`, c.mask, intToIpText(prefixToMaskInt(c.prefix)));
  }
  for (const c of V4_BINARY) {
    check(`ipv4.binary(${c.input})`, c.text, intToBinaryText(ipBytesToInt(parseIpToBytes(c.input))));
  }
  for (const c of V4_CATEGORY) {
    check(`ipv4.category(${c.first})`, c.text, getIpCategory(c.first));
  }
  for (const c of V4_USAGE) {
    check(`ipv4.usage(${c.ip})`, c.text, getIpUsage(parseIpToBytes(c.ip)));
  }
}

function runIpv6(): void {
  for (const c of V6_VALID) {
    const value: bigint | null = parseIpv6ToBigInt(c.input);
    check(`ipv6.parse(${c.input})`, 'valid', value !== null ? 'valid' : 'null');
    if (value !== null) {
      check(`ipv6.full(${c.input})`, c.full, bigIntToFullIpv6(value));
      check(`ipv6.compressed(${c.input})`, c.compressed, bigIntToCompressedIpv6(value));
      check(`ipv6.type(${c.input})`, c.type, getIpv6Type(value));
    }
  }
  for (const input of V6_INVALID) {
    check(`ipv6.invalid(${input})`, 'null', parseIpv6ToBigInt(input) === null ? 'null' : 'parsed');
  }
  for (const c of V6_PREFIX) {
    check(`ipv6.parsePrefix(${c.input})`, `${c.prefix}`, `${parseIpv6Prefix(c.input)}`);
  }
}

function runSplit(): void {
  for (const c of SPLIT_FLSM) {
    const r: SplitResult = buildFlsmSubnets(c.net, c.origMask, c.newPrefix);
    const name: string = `split.flsm(${c.net}/${c.origMask}->/${c.newPrefix})`;
    check(`${name}.error`, '', r.errorText);
    check(`${name}.summary`, c.summary, r.summaryText);
    check(`${name}.subnets`, vectorSubnetLines(c.subnets), resultLines(r));
  }
  for (const c of SPLIT_FLSM_ERRORS) {
    check(`split.flsmError(${c.net},${c.origMask},${c.newPrefix})`, c.error,
      buildFlsmSubnets(c.net, c.origMask, c.newPrefix).errorText);
  }
  for (const c of SPLIT_VLSM) {
    const r: SplitResult = buildVlsmSubnets(c.net, c.origMask, c.hosts);
    const name: string = `split.vlsm(${c.net},${c.hosts})`;
    check(`${name}.error`, '', r.errorText);
    check(`${name}.summary`, c.summary, r.summaryText);
    check(`${name}.subnets`, vectorSubnetLines(c.subnets), resultLines(r));
  }
  for (const c of SPLIT_VLSM_ERRORS) {
    check(`split.vlsmError(${c.net},${c.origMask},${c.hosts})`, c.error,
      buildVlsmSubnets(c.net, c.origMask, c.hosts).errorText);
  }
}

function runSanitizer(): void {
  for (const c of SAN_TEXT_PAIRS) {
    let actual: string = '';
    if (c.fn === 'normalize') {
      actual = normalizeHalfWidth(c.input);
    } else if (c.fn === 'sanitizeIpV4') {
      actual = sanitizeIpV4Text(c.input);
    } else if (c.fn === 'sanitizeIpV6') {
      actual = sanitizeIpV6Text(c.input);
    } else if (c.fn === 'sanitizeDigits') {
      actual = sanitizeDigitsText(c.input);
    } else if (c.fn === 'sanitizeHex') {
      actual = sanitizeHexDigitsText(c.input);
    } else if (c.fn === 'sanitizeDomain') {
      actual = sanitizeDomainText(c.input);
    }
    check(`sanitizer.${c.fn}(${c.input})`, c.output, actual);
  }
  for (const c of SAN_VALIDATE_CASES) {
    let actual: string = '';
    if (c.fn === 'validateIp') {
      actual = validateIpInput(c.text);
    } else if (c.fn === 'validateCompleteIp') {
      actual = validateCompleteIp(c.text);
    } else if (c.fn === 'validatePort') {
      actual = validatePortInput(c.text);
    } else if (c.fn === 'validateCount') {
      actual = validateCountInput(c.text, c.max);
    } else if (c.fn === 'validateHost') {
      actual = validateHostInput(c.text);
    } else if (c.fn === 'validateCompleteHost') {
      actual = validateCompleteHost(c.text);
    } else if (c.fn === 'validateDomain') {
      actual = validateDomainInput(c.text);
    } else if (c.fn === 'validateCompleteDomain') {
      actual = validateCompleteDomain(c.text);
    } else if (c.fn === 'validateMacInput') {
      actual = validateMacInput(c.text);
    } else if (c.fn === 'validateCompleteMac') {
      actual = validateCompleteMac(c.text);
    }
    check(`sanitizer.${c.fn}(${c.text})`, c.error, actual);
  }
  for (const c of SAN_MAC_BYTES) {
    check(`sanitizer.parseMacBytes(${c.text})`, JSON.stringify(c.bytes), JSON.stringify(parseMacBytes(c.text)));
  }
}

function runBaseConvert(): void {
  for (const c of BASE_PARSE) {
    const value: bigint | null = parseNumberInBase(c.text, c.base);
    check(`baseConvert.parse(${c.text},${c.base})`, c.value === null ? 'null' : c.value,
      value === null ? 'null' : value.toString());
  }
}

export default function modelVectorsTest(): void {
  describe('ModelVectorsTest', () => {
    it('ipv4Vectors', 0, () => {
      runIpv4();
      expect(failures.join('\n')).assertEqual('');
    });
    it('ipv6Vectors', 0, () => {
      runIpv6();
      expect(failures.join('\n')).assertEqual('');
    });
    it('splitVectors', 0, () => {
      runSplit();
      expect(failures.join('\n')).assertEqual('');
    });
    it('sanitizerVectors', 0, () => {
      runSanitizer();
      expect(failures.join('\n')).assertEqual('');
    });
    it('baseConvertVectors', 0, () => {
      runBaseConvert();
      expect(failures.join('\n')).assertEqual('');
    });
    it('vectorsExecuted', 0, () => {
      runIpv4();
      runIpv6();
      runSplit();
      runSanitizer();
      runBaseConvert();
      expect(failures.join('\n')).assertEqual('');
      expect(checked > 200).assertTrue();
    });
  });
}