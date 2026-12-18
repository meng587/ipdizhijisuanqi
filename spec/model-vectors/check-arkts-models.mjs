#!/usr/bin/env node
// 使用 spec/model-vectors/vectors.json 校验鸿蒙版 ArkTS 纯逻辑模型层。
// 需要 Node 22.6+（依赖内置 TypeScript 类型擦除）；脚本会把 entry/src/main/ets/model 下的
// 纯逻辑文件复制到临时目录并改写为 .ts 后导入执行，不修改仓库源码。
import { mkdtempSync, readFileSync, writeFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(here, '..', '..');
const modelDir = join(repoRoot, 'entry', 'src', 'main', 'ets', 'model');
const vectors = JSON.parse(readFileSync(join(here, 'vectors.json'), 'utf8'));

const PURE_MODELS = ['Ipv4Subnet.ets', 'Ipv6Subnet.ets', 'SubnetSplit.ets', 'InputSanitizer.ets', 'BaseConvert.ets'];

const tmp = mkdtempSync(join(tmpdir(), 'ipcalc-arkts-'));
try {
  writeFileSync(join(tmp, 'package.json'), JSON.stringify({ type: 'module' }));
  for (const file of PURE_MODELS) {
    let source = readFileSync(join(modelDir, file), 'utf8');
    source = source.replace(/from '\.\/([\w]+)'/g, "from './$1.ts'");
    writeFileSync(join(tmp, file.replace(/\.ets$/, '.ts')), source);
  }

  const ipv4 = await import(pathToFileURL(join(tmp, 'Ipv4Subnet.ts')).href);
  const ipv6 = await import(pathToFileURL(join(tmp, 'Ipv6Subnet.ts')).href);
  const split = await import(pathToFileURL(join(tmp, 'SubnetSplit.ts')).href);
  const san = await import(pathToFileURL(join(tmp, 'InputSanitizer.ts')).href);
  const base = await import(pathToFileURL(join(tmp, 'BaseConvert.ts')).href);

  let passed = 0;
  const failures = [];
  const check = (name, actual, expected) => {
    const a = JSON.stringify(actual);
    const e = JSON.stringify(expected);
    if (a === e) {
      passed++;
    } else {
      failures.push(`${name}: expected ${e}, got ${a}`);
    }
  };
  const ipBytes = (text) => {
    const bytes = ipv4.parseIpToBytes(text);
    return bytes.length === 4 ? bytes : null;
  };

  for (const c of vectors.ipv4.parse) check(`ipv4.parse(${c.input})`, ipBytes(c.input), c.bytes);
  for (const c of vectors.ipv4.maskToPrefix) check(`ipv4.parseMaskToPrefix(${c.input})`, ipv4.parseMaskToPrefix(c.input), c.prefix);
  for (const c of vectors.ipv4.prefixToMask) check(`ipv4.prefixToMaskInt(${c.prefix})`, ipv4.intToIpText(ipv4.prefixToMaskInt(c.prefix)), c.mask);
  for (const c of vectors.ipv4.binary) check(`ipv4.intToBinaryText(${c.input})`, ipv4.intToBinaryText(ipv4.ipBytesToInt(ipBytes(c.input))), c.text);
  for (const c of vectors.ipv4.category) check(`ipv4.getIpCategory(${c.first})`, ipv4.getIpCategory(c.first), c.text);
  for (const c of vectors.ipv4.usage) check(`ipv4.getIpUsage(${c.ip})`, ipv4.getIpUsage(ipBytes(c.ip)), c.text);

  for (const c of vectors.ipv6.valid) {
    const value = ipv6.parseIpv6ToBigInt(c.input);
    check(`ipv6.parse(${c.input}) != null`, value !== null, true);
    if (value !== null) {
      check(`ipv6.full(${c.input})`, ipv6.bigIntToFullIpv6(value), c.full);
      check(`ipv6.compressed(${c.input})`, ipv6.bigIntToCompressedIpv6(value), c.compressed);
      check(`ipv6.type(${c.input})`, ipv6.getIpv6Type(value), c.type);
    }
  }
  for (const input of vectors.ipv6.invalid) check(`ipv6.parseInvalid(${input})`, ipv6.parseIpv6ToBigInt(input), null);
  for (const c of vectors.ipv6.prefix) check(`ipv6.parseIpv6Prefix(${c.input})`, ipv6.parseIpv6Prefix(c.input), c.prefix);

  for (const c of vectors.split.flsm) {
    const r = split.buildFlsmSubnets(c.net, c.origMask, c.newPrefix);
    check(`split.flsm(${c.net}/${c.origMask} -> /${c.newPrefix}).error`, r.errorText, '');
    check(`split.flsm(${c.net}/${c.origMask} -> /${c.newPrefix}).summary`, r.summaryText, c.summary);
    check(`split.flsm(${c.net}/${c.origMask} -> /${c.newPrefix}).subnets`, r.subnets.map((s) => ({
      cidr: s.cidrText, mask: s.maskText, range: s.rangeText, broadcast: s.broadcastText,
      usable: s.usableCount, hostsNeeded: s.hostsNeeded,
    })), c.subnets);
  }
  for (const c of vectors.split.flsmErrors) {
    check(`split.flsmError(${c.net},${c.origMask},${c.newPrefix})`, split.buildFlsmSubnets(c.net, c.origMask, c.newPrefix).errorText, c.error);
  }
  for (const c of vectors.split.vlsm) {
    const r = split.buildVlsmSubnets(c.net, c.origMask, c.hosts);
    check(`split.vlsm(${c.net},${c.hosts}).error`, r.errorText, '');
    check(`split.vlsm(${c.net},${c.hosts}).summary`, r.summaryText, c.summary);
    check(`split.vlsm(${c.net},${c.hosts}).subnets`, r.subnets.map((s) => ({
      cidr: s.cidrText, mask: s.maskText, range: s.rangeText, broadcast: s.broadcastText,
      usable: s.usableCount, hostsNeeded: s.hostsNeeded,
    })), c.subnets);
  }
  for (const c of vectors.split.vlsmErrors) {
    check(`split.vlsmError(${c.net},${c.hosts})`, split.buildVlsmSubnets(c.net, c.origMask, c.hosts).errorText, c.error);
  }

  const s = vectors.sanitizer;
  for (const c of s.normalize) check(`sanitizer.normalize(${c.input})`, san.normalizeHalfWidth(c.input), c.output);
  for (const c of s.sanitizeIpV4) check(`sanitizer.sanitizeIpV4(${c.input})`, san.sanitizeIpV4Text(c.input), c.output);
  for (const c of s.sanitizeIpV6) check(`sanitizer.sanitizeIpV6(${c.input})`, san.sanitizeIpV6Text(c.input), c.output);
  for (const c of s.sanitizeDigits) check(`sanitizer.sanitizeDigits(${c.input})`, san.sanitizeDigitsText(c.input), c.output);
  for (const c of s.sanitizeHex) check(`sanitizer.sanitizeHex(${c.input})`, san.sanitizeHexDigitsText(c.input), c.output);
  for (const c of s.sanitizeDomain) check(`sanitizer.sanitizeDomain(${c.input})`, san.sanitizeDomainText(c.input), c.output);
  for (const c of s.validateIp) check(`sanitizer.validateIpInput(${c.text})`, san.validateIpInput(c.text), c.error);
  for (const c of s.validateCompleteIp) check(`sanitizer.validateCompleteIp(${c.text})`, san.validateCompleteIp(c.text), c.error);
  for (const c of s.validatePort) check(`sanitizer.validatePortInput(${c.text})`, san.validatePortInput(c.text), c.error);
  for (const c of s.validateCount) check(`sanitizer.validateCountInput(${c.text},${c.max})`, san.validateCountInput(c.text, c.max), c.error);
  for (const c of s.validateHost) check(`sanitizer.validateHostInput(${c.text})`, san.validateHostInput(c.text), c.error);
  for (const c of s.validateCompleteHost) check(`sanitizer.validateCompleteHost(${c.text})`, san.validateCompleteHost(c.text), c.error);
  for (const c of s.validateDomain) check(`sanitizer.validateDomainInput(${c.text})`, san.validateDomainInput(c.text), c.error);
  for (const c of s.validateCompleteDomain) check(`sanitizer.validateCompleteDomain(${c.text})`, san.validateCompleteDomain(c.text), c.error);
  for (const c of s.validateMacInput) check(`sanitizer.validateMacInput(${c.text})`, san.validateMacInput(c.text), c.error);
  for (const c of s.validateCompleteMac) check(`sanitizer.validateCompleteMac(${c.text})`, san.validateCompleteMac(c.text), c.error);
  for (const c of s.parseMacBytes) check(`sanitizer.parseMacBytes(${c.text})`, san.parseMacBytes(c.text), c.bytes);

  for (const c of vectors.baseConvert.parse) {
    const v = base.parseNumberInBase(c.text, c.base);
    check(`baseConvert.parseNumberInBase(${JSON.stringify(c.text)},${c.base})`, v === null ? null : v.toString(), c.value);
  }

  if (failures.length > 0) {
    console.error(`ArkTS model vectors: ${failures.length} FAILED, ${passed} passed`);
    for (const f of failures) console.error(`  - ${f}`);
    process.exitCode = 1;
  } else {
    console.log(`ArkTS model vectors: all ${passed} checks passed`);
  }
} finally {
  rmSync(tmp, { recursive: true, force: true });
}