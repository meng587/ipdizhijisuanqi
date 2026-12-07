import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { resolveDomain } from './DnsResolver';
import { UdpTester, buildHexPayload } from './UdpTester';

const TAG: string = 'StunProbe';

interface StunServerDef {
  host: string;
  port: number;
}

const STUN_SERVERS: StunServerDef[] = [
  { host: 'stun.cloudflare.com', port: 3478 },
  { host: 'stun.chat.bilibili.com', port: 3478 },
  { host: 'stun.miwifi.com', port: 3478 },
  { host: 'stun.qq.com', port: 3478 }
];

export class StunServerProbeResult {
  readonly host: string;
  readonly stunIp: string;
  readonly errorText: string;

  constructor(host: string, stunIp: string, errorText: string) {
    this.host = host;
    this.stunIp = stunIp;
    this.errorText = errorText;
  }
}

export class StunMultiProbeResult {
  readonly servers: StunServerProbeResult[];
  readonly okCount: number;
  readonly distinctIps: string[];

  constructor(servers: StunServerProbeResult[], okCount: number, distinctIps: string[]) {
    this.servers = servers;
    this.okCount = okCount;
    this.distinctIps = distinctIps;
  }
}

function buildTransactionId(): Uint8Array {
  const txId: Uint8Array = new Uint8Array(12);
  for (let i = 0; i < 12; i++) {
    txId[i] = Math.floor(Math.random() * 256);
  }
  return txId;
}

function buildStunRequest(txId: Uint8Array): Uint8Array {
  const packet: Uint8Array = new Uint8Array(20);
  packet[0] = 0x00;
  packet[1] = 0x01;
  packet[2] = 0x00;
  packet[3] = 0x00;
  packet[4] = 0x21;
  packet[5] = 0x12;
  packet[6] = 0xA4;
  packet[7] = 0x42;
  for (let i = 0; i < 12; i++) {
    packet[8 + i] = txId[i];
  }
  return packet;
}

function parseStunMappedAddress(data: Uint8Array, txId: Uint8Array): string {
  if (data.length < 20) {
    throw new Error('STUN 响应长度异常');
  }
  const msgType: number = (data[0] << 8) | data[1];
  if (msgType !== 0x0101) {
    throw new Error('STUN 服务器返回非成功响应');
  }
  for (let i = 0; i < 12; i++) {
    if (data[8 + i] !== txId[i]) {
      throw new Error('STUN 事务 ID 不匹配');
    }
  }
  const msgLen: number = (data[2] << 8) | data[3];
  const end: number = Math.min(20 + msgLen, data.length);
  let offset: number = 20;
  let fallback: string = '';
  while (offset + 4 <= end) {
    const attrType: number = (data[offset] << 8) | data[offset + 1];
    const attrLen: number = (data[offset + 2] << 8) | data[offset + 3];
    if (attrLen < 0 || offset + 4 + attrLen > end) {
      break;
    }
    if (attrType === 0x0020 && attrLen >= 8 && data[offset + 5] === 0x01) {
      const a: number = data[offset + 8] ^ 0x21;
      const b: number = data[offset + 9] ^ 0x12;
      const c: number = data[offset + 10] ^ 0xA4;
      const d: number = data[offset + 11] ^ 0x42;
      return `${a}.${b}.${c}.${d}`;
    }
    if (attrType === 0x0001 && attrLen >= 8 && data[offset + 5] === 0x01 && fallback.length === 0) {
      fallback = `${data[offset + 8]}.${data[offset + 9]}.${data[offset + 10]}.${data[offset + 11]}`;
    }
    let padded: number = attrLen % 4;
    if (padded !== 0) {
      padded = 4 - padded;
    }
    offset += 4 + attrLen + padded;
  }
  if (fallback.length > 0) {
    return fallback;
  }
  throw new Error('STUN 响应中未找到映射地址');
}

async function probeStunServer(host: string, port: number): Promise<string> {
  const dns = await resolveDomain(host);
  if (dns.ipv4List.length === 0) {
    throw new Error('STUN 服务器域名无 IPv4 解析结果');
  }
  const txId: Uint8Array = buildTransactionId();
  const request: Uint8Array = buildStunRequest(txId);
  const tester: UdpTester = new UdpTester();
  const reply = await tester.sendAndReceive(dns.ipv4List[0], port, request, 3000, 0);
  const replyBytes: Uint8Array | null = buildHexPayload(reply.replyHex);
  if (replyBytes === null) {
    throw new Error('STUN 响应解析失败');
  }
  return parseStunMappedAddress(replyBytes, txId);
}

async function probeOneServer(server: StunServerDef): Promise<StunServerProbeResult> {
  try {
    const ip: string = await probeStunServer(server.host, server.port);
    return new StunServerProbeResult(server.host, ip, '');
  } catch (error) {
    const err = error as BusinessError;
    hilog.warn(0x0000, TAG, `${server.host} failed: ${err.message}`);
    return new StunServerProbeResult(server.host, '', err.message);
  }
}

export async function probeStunAllServers(): Promise<StunMultiProbeResult> {
  const tasks: Promise<StunServerProbeResult>[] = [];
  for (let i = 0; i < STUN_SERVERS.length; i++) {
    tasks.push(probeOneServer(STUN_SERVERS[i]));
  }
  const results: StunServerProbeResult[] = await Promise.all(tasks);
  let okCount: number = 0;
  const distinct: string[] = [];
  for (let i = 0; i < results.length; i++) {
    if (results[i].stunIp.length > 0) {
      okCount++;
      if (!distinct.includes(results[i].stunIp)) {
        distinct.push(results[i].stunIp);
      }
    }
  }
  return new StunMultiProbeResult(results, okCount, distinct);
}
