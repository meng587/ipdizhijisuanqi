import { socket } from '@kit.NetworkKit';

export class ScanPortResult {
  readonly port: number;
  readonly open: boolean;
  readonly serviceName: string;

  constructor(port: number, open: boolean, serviceName: string) {
    this.port = port;
    this.open = open;
    this.serviceName = serviceName;
  }
}

export const COMMON_SCAN_PORTS: number[] =
  [21, 22, 23, 25, 53, 80, 110, 135, 139, 143, 443, 445, 1433, 1521, 3306, 3389, 5432, 5900, 6379, 8080, 8443, 9200, 27017];

export function getServiceName(port: number): string {
  if (port === 21) {
    return 'FTP';
  }
  if (port === 22) {
    return 'SSH';
  }
  if (port === 23) {
    return 'Telnet';
  }
  if (port === 25) {
    return 'SMTP';
  }
  if (port === 53) {
    return 'DNS';
  }
  if (port === 80) {
    return 'HTTP';
  }
  if (port === 110) {
    return 'POP3';
  }
  if (port === 135) {
    return 'RPC';
  }
  if (port === 139) {
    return 'NetBIOS';
  }
  if (port === 143) {
    return 'IMAP';
  }
  if (port === 443) {
    return 'HTTPS';
  }
  if (port === 445) {
    return 'SMB';
  }
  if (port === 1433) {
    return 'SQL Server';
  }
  if (port === 1521) {
    return 'Oracle';
  }
  if (port === 3306) {
    return 'MySQL';
  }
  if (port === 3389) {
    return 'RDP';
  }
  if (port === 5432) {
    return 'PostgreSQL';
  }
  if (port === 5900) {
    return 'VNC';
  }
  if (port === 6379) {
    return 'Redis';
  }
  if (port === 8080) {
    return 'HTTP Alt';
  }
  if (port === 8443) {
    return 'HTTPS Alt';
  }
  if (port === 9200) {
    return 'Elasticsearch';
  }
  if (port === 27017) {
    return 'MongoDB';
  }
  return '';
}

export class PortScanner {
  private cancelled: boolean = false;

  cancel(): void {
    this.cancelled = true;
  }

  async scan(host: string, ports: number[], timeoutMs: number, concurrency: number,
    onProgress: (doneCount: number, totalCount: number) => void,
    onPortResult: (result: ScanPortResult) => void): Promise<void> {
    this.cancelled = false;
    let nextIndex: number = 0;
    let doneCount: number = 0;
    const totalCount: number = ports.length;
    const worker = async (): Promise<void> => {
      while (!this.cancelled) {
        const index: number = nextIndex;
        nextIndex++;
        if (index >= totalCount) {
          return;
        }
        const port: number = ports[index];
        const open: boolean = await this.probePort(host, port, timeoutMs);
        doneCount++;
        onPortResult(new ScanPortResult(port, open, getServiceName(port)));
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

  private async probePort(host: string, port: number, timeoutMs: number): Promise<boolean> {
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    try {
      const address: socket.NetAddress = { address: host, port: port };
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
