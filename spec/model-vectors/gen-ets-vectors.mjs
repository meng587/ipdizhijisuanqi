#!/usr/bin/env node
// 从 spec/model-vectors/vectors.json 生成鸿蒙本地单测使用的 ArkTS 向量数据模块。
// 用法：node spec/model-vectors/gen-ets-vectors.mjs
import { readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = resolve(here, '..', '..');
const outPath = join(repoRoot, 'entry', 'src', 'test', 'ModelVectorsData.ets');

const v = JSON.parse(readFileSync(join(here, 'vectors.json'), 'utf8'));
const lit = (x) => JSON.stringify(x);

const lines = [];
const emit = (s) => lines.push(s);
emit('// 本文件由 spec/model-vectors/gen-ets-vectors.mjs 根据 spec/model-vectors/vectors.json 自动生成，请勿手改。');
emit('// 修改向量后重新运行：node spec/model-vectors/gen-ets-vectors.mjs');
emit('');
emit('export interface V4ParseCase {');
emit('  input: string;');
emit('  bytes: number[] | null;');
emit('}');
emit('export interface V4MaskToPrefixCase {');
emit('  input: string;');
emit('  prefix: number;');
emit('}');
emit('export interface V4PrefixToMaskCase {');
emit('  prefix: number;');
emit('  mask: string;');
emit('}');
emit('export interface V4BinaryCase {');
emit('  input: string;');
emit('  text: string;');
emit('}');
emit('export interface V4CategoryCase {');
emit('  first: number;');
emit('  text: string;');
emit('}');
emit('export interface V4UsageCase {');
emit('  ip: string;');
emit('  text: string;');
emit('}');
emit('export interface V6ValidCase {');
emit('  input: string;');
emit('  full: string;');
emit('  compressed: string;');
emit('  type: string;');
emit('}');
emit('export interface V6PrefixCase {');
emit('  input: string;');
emit('  prefix: number;');
emit('}');
emit('export interface VectorSubnet {');
emit('  cidr: string;');
emit('  mask: string;');
emit('  range: string;');
emit('  broadcast: string;');
emit('  usable: number;');
emit('  hostsNeeded: number;');
emit('}');
emit('export interface FLSMCase {');
emit('  net: string;');
emit('  origMask: string;');
emit('  newPrefix: number;');
emit('  summary: string;');
emit('  subnets: VectorSubnet[];');
emit('}');
emit('export interface FLSMErrorCase {');
emit('  net: string;');
emit('  origMask: string;');
emit('  newPrefix: number;');
emit('  error: string;');
emit('}');
emit('export interface VLSMCase {');
emit('  net: string;');
emit('  origMask: string;');
emit('  hosts: string;');
emit('  summary: string;');
emit('  subnets: VectorSubnet[];');
emit('}');
emit('export interface VLSMErrorCase {');
emit('  net: string;');
emit('  origMask: string;');
emit('  hosts: string;');
emit('  error: string;');
emit('}');
emit('export interface SanTextPairCase {');
emit('  fn: string;');
emit('  input: string;');
emit('  output: string;');
emit('}');
emit('export interface ValidateCase {');
emit('  fn: string;');
emit('  text: string;');
emit('  max: number;');
emit('  error: string;');
emit('}');
emit('export interface MacBytesCase {');
emit('  text: string;');
emit('  bytes: number[];');
emit('}');
emit('export interface BaseParseCase {');
emit('  text: string;');
emit('  base: number;');
emit('  value: string | null;');
emit('}');
emit('');

const table = (name, type, arr) => {
  emit(`export const ${name}: ${type}[] = [`);
  for (const item of arr) emit(`  ${lit(item)},`);
  emit('];');
  emit('');
};

table('V4_PARSE', 'V4ParseCase', v.ipv4.parse);
table('V4_MASK_TO_PREFIX', 'V4MaskToPrefixCase', v.ipv4.maskToPrefix);
table('V4_PREFIX_TO_MASK', 'V4PrefixToMaskCase', v.ipv4.prefixToMask);
table('V4_BINARY', 'V4BinaryCase', v.ipv4.binary);
table('V4_CATEGORY', 'V4CategoryCase', v.ipv4.category);
table('V4_USAGE', 'V4UsageCase', v.ipv4.usage);
table('V6_VALID', 'V6ValidCase', v.ipv6.valid);
emit('export const V6_INVALID: string[] = [');
for (const item of v.ipv6.invalid) emit(`  ${lit(item)},`);
emit('];');
emit('');
table('V6_PREFIX', 'V6PrefixCase', v.ipv6.prefix);
table('SPLIT_FLSM', 'FLSMCase', v.split.flsm);
table('SPLIT_FLSM_ERRORS', 'FLSMErrorCase', v.split.flsmErrors);
table('SPLIT_VLSM', 'VLSMCase', v.split.vlsm);
table('SPLIT_VLSM_ERRORS', 'VLSMErrorCase', v.split.vlsmErrors);

const s = v.sanitizer;
const pairs = [];
for (const key of ['normalize', 'sanitizeIpV4', 'sanitizeIpV6', 'sanitizeDigits', 'sanitizeHex', 'sanitizeDomain']) {
  for (const c of s[key]) pairs.push({ fn: key, input: c.input, output: c.output });
}
table('SAN_TEXT_PAIRS', 'SanTextPairCase', pairs);

const validates = [];
for (const [fn, key] of [['validateIp', 'validateIp'], ['validateCompleteIp', 'validateCompleteIp'],
  ['validatePort', 'validatePort'], ['validateHost', 'validateHost'], ['validateCompleteHost', 'validateCompleteHost'],
  ['validateDomain', 'validateDomain'], ['validateCompleteDomain', 'validateCompleteDomain'],
  ['validateMacInput', 'validateMacInput'], ['validateCompleteMac', 'validateCompleteMac']]) {
  for (const c of s[key]) validates.push({ fn, text: c.text, max: 0, error: c.error });
}
for (const c of s.validateCount) validates.push({ fn: 'validateCount', text: c.text, max: c.max, error: c.error });
table('SAN_VALIDATE_CASES', 'ValidateCase', validates);
table('SAN_MAC_BYTES', 'MacBytesCase', s.parseMacBytes);
table('BASE_PARSE', 'BaseParseCase', v.baseConvert.parse);

writeFileSync(outPath, lines.join('\n'), 'utf8');
console.log(`wrote ${outPath} (${lines.length} lines)`);