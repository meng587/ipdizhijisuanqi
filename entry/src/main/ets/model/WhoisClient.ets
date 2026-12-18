import { socket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';

const DEFAULT_WHOIS_SERVER: string = 'whois.iana.org';
const WHOIS_PORT: number = 43;
const WHOIS_CONNECT_TIMEOUT_MS: number = 10000;
const WHOIS_READ_TIMEOUT_MS: number = 20000;

export class WhoisClient {
  private cancelled: boolean = false;
  private current: socket.TCPSocket | null = null;
  private decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  cancel(): void {
    this.cancelled = true;
    const tcp: socket.TCPSocket | null = this.current;
    this.current = null;
    if (tcp !== null) {
      tcp.off('message');
      tcp.off('close');
      tcp.off('error');
      tcp.close().catch((): void => {
      });
    }
  }

  async lookup(query: string, serverOverride: string): Promise<string> {
    this.cancelled = false;
    const override: string = serverOverride.trim();
    const server: string = override.length > 0 ? override : DEFAULT_WHOIS_SERVER;
    let result: string = await this.queryServer(server, query);
    if (this.cancelled) {
      return result;
    }
    if (override.length === 0) {
      const referral: string = this.parseReferral(result);
      if (referral.length > 0 && referral !== server) {
        const second: string = await this.queryServer(referral, query);
        result = `${result}\n\n—— 已转介至 ${referral} 查询 ——\n\n${second}`;
      }
    }
    return result;
  }

  private parseReferral(text: string): string {
    const lines: string[] = text.split('\n');
    for (let i: number = 0; i < lines.length; i++) {
      const line: string = lines[i].trim();
      const lower: string = line.toLowerCase();
      if (!lower.startsWith('whois:')) {
        continue;
      }
      const sep: number = line.indexOf(':');
      const value: string = line.substring(sep + 1).trim();
      if (value.length > 0 && value.indexOf(' ') < 0) {
        return value;
      }
    }
    return '';
  }

  private async queryServer(server: string, query: string): Promise<string> {
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    this.current = tcp;
    try {
      const address: socket.NetAddress = { address: server, port: WHOIS_PORT };
      const connectOptions: socket.TCPConnectOptions = { address: address, timeout: WHOIS_CONNECT_TIMEOUT_MS };
      await tcp.connect(connectOptions);
      const text: string = await this.readUntilClose(tcp, query);
      return text;
    } catch (error) {
      const err: BusinessError = error as BusinessError;
      if (this.current === tcp) {
        this.current = null;
      }
      tcp.off('message');
      tcp.off('close');
      tcp.off('error');
      tcp.close().catch((): void => {
      });
      throw new Error(err.message);
    }
  }

  private readUntilClose(tcp: socket.TCPSocket, query: string): Promise<string> {
    return new Promise<string>((resolve: (value: string) => void, reject: (reason: Error) => void) => {
      let buffer: string = '';
      let done: boolean = false;
      let timeoutId: number = -1;
      const finishWith = (value: string): void => {
        if (done) {
          return;
        }
        done = true;
        if (timeoutId >= 0) {
          clearTimeout(timeoutId);
        }
        tcp.off('message');
        tcp.off('close');
        tcp.off('error');
        tcp.close().catch((): void => {
        });
        if (this.current === tcp) {
          this.current = null;
        }
        resolve(value);
      };
      const failWith = (message: string): void => {
        if (done) {
          return;
        }
        done = true;
        if (timeoutId >= 0) {
          clearTimeout(timeoutId);
        }
        tcp.off('message');
        tcp.off('close');
        tcp.off('error');
        tcp.close().catch((): void => {
        });
        if (this.current === tcp) {
          this.current = null;
        }
        reject(new Error(message));
      };
      tcp.on('message', (info: socket.SocketMessageInfo): void => {
        const bytes: Uint8Array = new Uint8Array(info.message);
        buffer += this.decoder.decodeWithStream(bytes);
      });
      tcp.on('close', (): void => {
        finishWith(buffer);
      });
      tcp.on('error', (error: BusinessError): void => {
        failWith(error.message);
      });
      timeoutId = setTimeout((): void => {
        finishWith(buffer);
      }, WHOIS_READ_TIMEOUT_MS);
      const sendOptions: socket.TCPSendOptions = { data: `${query}\r\n` };
      tcp.send(sendOptions).catch((error: BusinessError): void => {
        failWith(error.message);
      });
    });
  }
}
