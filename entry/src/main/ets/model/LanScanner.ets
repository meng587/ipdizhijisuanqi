import { socket, connection } from '@kit.NetworkKit';
import { getServiceName } from './PortScanner';
import { intToIpText } from './Ipv4Subnet';

export class LanHostResult {
  readonly ip: string;
  readonly openPort: number;
  readonly serviceName: string;

  constructor(ip: string, openPort: number) {
    this.ip = ip;
    this.openPort = openPort;
    this.serviceName = getServiceName(openPort);
  }
}

export class LanSubnetInfo {
  readonly ip: string;
  readonly prefix: number;

  constructor(ip: string, prefix: number) {
    this.ip = ip;
    this.prefix = prefix;
  }
}

const LAN_PROBE_PORTS: number[] = [445, 139, 80, 443, 22, 3389, 5555, 8080];

export async function getLocalSubnet(): Promise<LanSubnetInfo> {
  const netHandle: connection.NetHandle = await connection.getDefaultNet();
  const properties: connection.ConnectionProperties = await connection.getConnectionProperties(netHandle);
  const addresses = properties.linkAddresses;
  for (let i: number = 0; i < addresses.length; i++) {
    const address: string = addresses[i].address.address;
    const prefix: number = addresses[i].prefixLength;
    if (address.indexOf(':') < 0) {
      return new LanSubnetInfo(address, prefix);
    }
  }
  throw new Error('未获取到本机 IPv4 地址');
}

export class LanScanner {
  private cancelled: boolean = false;

  cancel(): void {
    this.cancelled = true;
  }

  async scan(startIpInt: number, endIpInt: number, timeoutMs: number, concurrency: number,
    onProgress: (doneCount: number, totalCount: number) => void,
    onHost: (host: LanHostResult) => void): Promise<void> {
    this.cancelled = false;
    const totalCount: number = endIpInt - startIpInt + 1;
    let nextIp: number = startIpInt;
    let doneCount: number = 0;
    const worker = async (): Promise<void> => {
      while (!this.cancelled) {
        const ipInt: number = nextIp;
        nextIp++;
        if (ipInt > endIpInt) {
          return;
        }
        const ip: string = intToIpText(ipInt);
        const port: number = await this.probeHost(ip, timeoutMs);
        doneCount++;
        if (port >= 0) {
          onHost(new LanHostResult(ip, port));
        }
        onProgress(doneCount, totalCount);
      }
    };
    const workers: Promise<void>[] = [];
    const actualConcurrency: number = Math.min(Math.max(concurrency, 1), 32);
    for (let i: number = 0; i < actualConcurrency; i++) {
      workers.push(worker());
    }
    await Promise.all(workers);
  }

  private async probeHost(ip: string, timeoutMs: number): Promise<number> {
    return new Promise<number>((resolve: (port: number) => void) => {
      let pending: number = LAN_PROBE_PORTS.length;
      let settled: boolean = false;
      const finish = (port: number): void => {
        if (settled) {
          return;
        }
        settled = true;
        resolve(port);
      };
      for (let i: number = 0; i < LAN_PROBE_PORTS.length; i++) {
        const port: number = LAN_PROBE_PORTS[i];
        this.probePort(ip, port, timeoutMs).then((ok: boolean): void => {
          if (ok) {
            finish(port);
            return;
          }
          pending--;
          if (pending === 0) {
            finish(-1);
          }
        });
      }
    });
  }

  private async probePort(ip: string, port: number, timeoutMs: number): Promise<boolean> {
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    try {
      const address: socket.NetAddress = { address: ip, port: port };
      const options: socket.TCPConnectOptions = { address: address, timeout: timeoutMs };
      await tcp.connect(options);
      tcp.close().catch((): void => {
      });
      return true;
    } catch (error) {
      tcp.close().catch((): void => {
      });
      return false;
    }
  }
}
