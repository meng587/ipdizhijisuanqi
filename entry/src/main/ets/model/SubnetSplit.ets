import { parseIpToBytes, ipBytesToInt, intToIpText, prefixToMaskInt, parseMaskToPrefix } from './Ipv4Subnet';

export class SplitSubnetInfo {
  readonly subnetIndex: number;
  readonly cidrText: string;
  readonly maskText: string;
  readonly rangeText: string;
  readonly broadcastText: string;
  readonly usableCount: number;
  readonly hostsNeeded: number;

  constructor(subnetIndex: number, cidrText: string, maskText: string, rangeText: string,
    broadcastText: string, usableCount: number, hostsNeeded: number) {
    this.subnetIndex = subnetIndex;
    this.cidrText = cidrText;
    this.maskText = maskText;
    this.rangeText = rangeText;
    this.broadcastText = broadcastText;
    this.usableCount = usableCount;
    this.hostsNeeded = hostsNeeded;
  }
}

export class SplitResult {
  readonly subnets: SplitSubnetInfo[];
  readonly summaryText: string;
  readonly errorText: string;

  constructor(subnets: SplitSubnetInfo[], summaryText: string, errorText: string) {
    this.subnets = subnets;
    this.summaryText = summaryText;
    this.errorText = errorText;
  }
}

const MAX_FLSM_SUBNETS: number = 512;
const MAX_VLSM_SUBNETS: number = 16;

function buildError(message: string): SplitResult {
  return new SplitResult([], '', message);
}

function buildSubnetInfo(index: number, start: number, prefix: number, hostsNeeded: number): SplitSubnetInfo {
  const step: number = Math.pow(2, 32 - prefix);
  const broadcastInt: number = (start + step - 1) >>> 0;
  const maskInt: number = prefixToMaskInt(prefix);
  let usableCount: number = step - 2;
  let firstHost: number = start + 1;
  let lastHost: number = broadcastInt - 1;
  if (prefix === 31) {
    usableCount = 2;
    firstHost = start;
    lastHost = broadcastInt;
  } else if (prefix === 32) {
    usableCount = 1;
    firstHost = start;
    lastHost = start;
  }
  return new SplitSubnetInfo(
    index,
    `${intToIpText(start)}/${prefix}`,
    intToIpText(maskInt),
    `${intToIpText(firstHost)} ~ ${intToIpText(lastHost)}`,
    intToIpText(broadcastInt),
    usableCount,
    hostsNeeded
  );
}

export function buildFlsmSubnets(netText: string, origMaskText: string, newPrefix: number): SplitResult {
  const bytes: number[] = parseIpToBytes(netText);
  if (bytes.length !== 4) {
    return buildError('网络地址格式不正确，请输入如 192.168.1.0');
  }
  const origPrefix: number = parseMaskToPrefix(origMaskText);
  if (origPrefix < 0) {
    return buildError('原前缀长度不正确，支持 0-32 或点分十进制掩码');
  }
  if (newPrefix <= origPrefix || newPrefix > 32) {
    return buildError(`新前缀长度需大于原前缀 /${origPrefix} 且不超过 32`);
  }
  const subnetCount: number = Math.pow(2, newPrefix - origPrefix);
  if (subnetCount > MAX_FLSM_SUBNETS) {
    return buildError(`子网数量过多（${subnetCount} 个），最多支持 ${MAX_FLSM_SUBNETS} 个，请减小划分粒度`);
  }
  const ipInt: number = ipBytesToInt(bytes);
  const maskInt: number = prefixToMaskInt(origPrefix);
  const networkInt: number = (ipInt & maskInt) >>> 0;
  const step: number = Math.pow(2, 32 - newPrefix);
  const subnets: SplitSubnetInfo[] = [];
  for (let i: number = 0; i < subnetCount; i++) {
    const start: number = (networkInt + i * step) >>> 0;
    subnets.push(buildSubnetInfo(i + 1, start, newPrefix, -1));
  }
  let summary: string = `${intToIpText(networkInt)}/${origPrefix} 等长划分为 ${subnetCount} 个子网（每个 /${newPrefix}）`;
  if (ipInt !== networkInt) {
    summary += `\n输入地址已自动对齐到网络地址`;
  }
  return new SplitResult(subnets, summary, '');
}

class HostsDemand {
  readonly demandIndex: number;
  readonly hosts: number;
  readonly prefix: number;

  constructor(demandIndex: number, hosts: number, prefix: number) {
    this.demandIndex = demandIndex;
    this.hosts = hosts;
    this.prefix = prefix;
  }
}

function parseHostsDemands(hostsText: string): HostsDemand[] | null {
  const trimmed: string = hostsText.trim();
  if (trimmed.length === 0) {
    return null;
  }
  const parts: string[] = trimmed.split(/[,，\s]+/);
  const demands: HostsDemand[] = [];
  for (let i: number = 0; i < parts.length; i++) {
    const part: string = parts[i];
    if (part.length === 0) {
      continue;
    }
    if (demands.length >= MAX_VLSM_SUBNETS) {
      return null;
    }
    let allDigits: boolean = true;
    for (let j: number = 0; j < part.length; j++) {
      const ch: string = part.charAt(j);
      if (ch < '0' || ch > '9') {
        allDigits = false;
        break;
      }
    }
    if (!allDigits) {
      return null;
    }
    const hosts: number = parseInt(part, 10);
    if (hosts < 1 || hosts > 16777214) {
      return null;
    }
    // /31（点对点）与 /32（单主机）无需扣除网络地址和广播地址
    const needed: number = hosts <= 2 ? hosts : hosts + 2;
    let blockSize: number = 1;
    while (blockSize < needed) {
      blockSize *= 2;
    }
    const prefix: number = 32 - Math.log2(blockSize);
    demands.push(new HostsDemand(demands.length + 1, hosts, prefix));
  }
  if (demands.length === 0) {
    return null;
  }
  return demands;
}

export function buildVlsmSubnets(netText: string, origMaskText: string, hostsText: string): SplitResult {
  const bytes: number[] = parseIpToBytes(netText);
  if (bytes.length !== 4) {
    return buildError('网络地址格式不正确，请输入如 192.168.1.0');
  }
  const origPrefix: number = parseMaskToPrefix(origMaskText);
  if (origPrefix < 0) {
    return buildError('原前缀长度不正确，支持 0-32 或点分十进制掩码');
  }
  const demands: HostsDemand[] | null = parseHostsDemands(hostsText);
  if (demands === null) {
    return buildError(`主机数格式不正确，请输入 1-16777214 之间的数字，最多 ${MAX_VLSM_SUBNETS} 组，逗号分隔`);
  }
  const sortedDemands: HostsDemand[] = demands.slice(0);
  sortedDemands.sort((a: HostsDemand, b: HostsDemand): number => b.hosts - a.hosts);
  const ipInt: number = ipBytesToInt(bytes);
  const maskInt: number = prefixToMaskInt(origPrefix);
  const networkInt: number = (ipInt & maskInt) >>> 0;
  const broadcastLimit: number = ((networkInt | ((~maskInt) >>> 0)) >>> 0);
  let cursor: number = networkInt;
  const subnets: SplitSubnetInfo[] = [];
  for (let i: number = 0; i < sortedDemands.length; i++) {
    const demand: HostsDemand = sortedDemands[i];
    const blockSize: number = Math.pow(2, 32 - demand.prefix);
    const aligned: number = Math.ceil(cursor / blockSize) * blockSize;
    if (aligned + blockSize - 1 > broadcastLimit) {
      return buildError(`地址空间不足：第 ${demand.demandIndex} 组（需 ${demand.hosts} 台）超出 ${intToIpText(networkInt)}/${origPrefix} 范围`);
    }
    subnets.push(buildSubnetInfo(subnets.length + 1, aligned, demand.prefix, demand.hosts));
    cursor = aligned + blockSize;
  }
  let summary: string = `${intToIpText(networkInt)}/${origPrefix} 按主机数需求划分为 ${subnets.length} 个子网（从大到小依次分配）`;
  const lastUsable: number = origPrefix >= 31 ? broadcastLimit : broadcastLimit - 1;
  if (cursor <= lastUsable) {
    summary += `\n剩余可用空间：${intToIpText(cursor)} ~ ${intToIpText(lastUsable)}`;
  } else {
    summary += '\n地址空间已全部分配';
  }
  return new SplitResult(subnets, summary, '');
}
