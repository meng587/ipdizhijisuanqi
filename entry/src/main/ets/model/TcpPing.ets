import { socket } from '@kit.NetworkKit';

export class PingResultItem {
  readonly seq: number;
  readonly latencyMs: number;

  constructor(seq: number, latencyMs: number) {
    this.seq = seq;
    this.latencyMs = latencyMs;
  }
}

function sleep(ms: number): Promise<void> {
  return new Promise<void>((resolve) => {
    setTimeout(resolve, ms);
  });
}

export class TcpPinger {
  private cancelled: boolean = false;

  cancel(): void {
    this.cancelled = true;
  }

  async ping(host: string, port: number, count: number, timeoutMs: number,
    onItem: (item: PingResultItem) => void): Promise<void> {
    this.cancelled = false;
    for (let seq: number = 1; seq <= count; seq++) {
      if (this.cancelled) {
        return;
      }
      const startMs: number = Date.now();
      const ok: boolean = await this.probe(host, port, timeoutMs);
      const latencyMs: number = ok ? Date.now() - startMs : -1;
      if (this.cancelled) {
        return;
      }
      onItem(new PingResultItem(seq, latencyMs));
      if (seq < count) {
        await sleep(400);
      }
    }
  }

  private async probe(host: string, port: number, timeoutMs: number): Promise<boolean> {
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
