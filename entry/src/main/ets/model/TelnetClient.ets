import { socket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';

export class TelnetClient {
  private tcp: socket.TCPSocket | null = null;
  private decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
  private connected: boolean = false;
  private onMessage: (text: string) => void = (): void => {};
  private onClosed: (reason: string) => void = (): void => {};

  setCallbacks(onMessage: (text: string) => void, onClosed: (reason: string) => void): void {
    this.onMessage = onMessage;
    this.onClosed = onClosed;
  }

  isConnected(): boolean {
    return this.connected;
  }

  async connect(host: string, port: number, timeoutMs: number): Promise<void> {
    this.disconnect();
    const tcp: socket.TCPSocket = socket.constructTCPSocketInstance();
    this.tcp = tcp;
    tcp.on('message', (info: socket.SocketMessageInfo) => {
      const bytes: Uint8Array = new Uint8Array(info.message);
      const text: string = this.decoder.decodeWithStream(bytes);
      if (text.length > 0) {
        this.onMessage(text);
      }
    });
    tcp.on('close', () => {
      if (this.connected) {
        this.connected = false;
        this.onClosed('远程主机关闭了连接');
      }
    });
    tcp.on('error', (error: BusinessError) => {
      if (this.connected) {
        this.connected = false;
        this.onClosed('连接异常：' + error.message);
      }
    });
    const address: socket.NetAddress = { address: host, port: port };
    const options: socket.TCPConnectOptions = { address: address, timeout: timeoutMs };
    try {
      await tcp.connect(options);
      this.connected = true;
    } catch (error) {
      this.disconnect();
      const err: BusinessError = error as BusinessError;
      throw new Error(err.message);
    }
  }

  async send(text: string): Promise<void> {
    const tcp: socket.TCPSocket | null = this.tcp;
    if (tcp === null || !this.connected) {
      throw new Error('尚未建立连接');
    }
    const options: socket.TCPSendOptions = { data: text };
    await tcp.send(options);
  }

  disconnect(): void {
    const tcp: socket.TCPSocket | null = this.tcp;
    this.tcp = null;
    this.connected = false;
    if (tcp !== null) {
      tcp.off('message');
      tcp.off('close');
      tcp.off('error');
      tcp.close().catch((): void => {
      });
    }
  }
}
