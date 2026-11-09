import { connection } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';

export class DnsResult {
  readonly ipv4List: string[];
  readonly ipv6List: string[];

  constructor(ipv4List: string[], ipv6List: string[]) {
    this.ipv4List = ipv4List;
    this.ipv6List = ipv6List;
  }
}

export async function resolveDomain(host: string): Promise<DnsResult> {
  let addresses: connection.NetAddress[] = [];
  try {
    addresses = await connection.getAddressesByName(host);
  } catch (error) {
    const err = error as BusinessError;
    throw new Error(`域名无法解析，请检查域名拼写或网络连接（code ${err.code}）`);
  }
  const ipv4List: string[] = [];
  const ipv6List: string[] = [];
  for (let i: number = 0; i < addresses.length; i++) {
    const address: string = addresses[i].address;
    if (address.indexOf(':') >= 0) {
      if (ipv6List.indexOf(address) < 0) {
        ipv6List.push(address);
      }
    } else {
      if (ipv4List.indexOf(address) < 0) {
        ipv4List.push(address);
      }
    }
  }
  return new DnsResult(ipv4List, ipv6List);
}
