import { socket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { util } from '@kit.ArkTS';

export class UdpResultInfo {
  readonly elapsedMs: number;
  readonly replyLength: number;
  readonly replyHex: string;
  readonly replyText: string;
  readonly remoteAddress: string;
  readonly remotePort: number;

  constructor(elapsedMs: number, replyLength: number, replyHex: string, replyText: string,
    remoteAddress: string, remotePort: number) {
    this.elapsedMs = elapsedMs;
    this.replyLength = replyLength;
    this.replyHex = replyHex;
    this.replyText = replyText;
    this.remoteAddress = remoteAddress;
    this.remotePort = remotePort;
  }
}

export function buildHexPayload(hexText: string): Uint8Array | null {
  let cleaned: string = '';
  for (let i: number = 0; i < hexText.length; i++) {
    const ch: string = hexText.charAt(i);
    if (ch === ' ' || ch === ':' || ch === '-' || ch === ',' || ch === '\n' || ch === '\r' || ch === '\t') {
      continue;
    }
    if ('0123456789abcdefABCDEF'.indexOf(ch) < 0) {
      return null;
    }
    cleaned += ch;
  }
  if (cleaned.length === 0 || cleaned.length % 2 !== 0) {
    return null;
  }
  const bytes: Uint8Array = new Uint8Array(cleaned.length / 2);
  for (let i: number = 0; i < bytes.length; i++) {
    bytes[i] = parseInt(cleaned.substring(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

export function bytesToHexText(bytes: Uint8Array): string {
  let result: string = '';
  for (let i: number = 0; i < bytes.length; i++) {
    if (i > 0) {
      if (i % 16 === 0) {
        result += '\n';
      } else {
        result += ' ';
      }
    }
    const hex: string = bytes[i].toString(16).toUpperCase();
    result += hex.length < 2 ? `0${hex}` : hex;
  }
  return result;
}

export function utf8ToBytes(text: string): Uint8Array {
  const encoder: util.TextEncoder = util.TextEncoder.create('utf-8');
  return encoder.encodeInto(text);
}

export class UdpTester {
  private udp: socket.UDPSocket | null = null;
  private timeoutId: number = -1;
  private pendingReject: ((reason: Error) => void) | null = null;
  private decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  cancel(): void {
    this.closeSocket();
  }

  private closeSocket(): void {
    if (this.timeoutId >= 0) {
      clearTimeout(this.timeoutId);
      this.timeoutId = -1;
    }
    const udp: socket.UDPSocket | null = this.udp;
    this.udp = null;
    if (udp !== null) {
      udp.off('message');
      udp.off('error');
      udp.close().catch((): void => {
      });
    }
    const reject: ((reason: Error) => void) | null = this.pendingReject;
    this.pendingReject = null;
    if (reject !== null) {
      reject(new Error('已取消'));
    }
  }

  async sendAndReceive(host: string, port: number, payload: Uint8Array, timeoutMs: number,
    localPort: number): Promise<UdpResultInfo> {
    this.closeSocket();
    const udp: socket.UDPSocket = socket.constructUDPSocketInstance();
    this.udp = udp;
    const bindAddress: socket.NetAddress = { address: '0.0.0.0', port: localPort };
    try {
      await udp.bind(bindAddress);
    } catch (error) {
      if (this.udp === udp) {
        this.udp = null;
      }
      udp.close().catch((): void => {
      });
      const err = error as BusinessError;
      throw new Error(err.message);
    }
    const buffer: ArrayBuffer = new ArrayBuffer(payload.length);
    const view: Uint8Array = new Uint8Array(buffer);
    for (let i: number = 0; i < payload.length; i++) {
      view[i] = payload[i];
    }
    const startMs: number = Date.now();
    return new Promise<UdpResultInfo>((resolve: (value: UdpResultInfo) => void,
      reject: (reason: Error) => void) => {
      let settled: boolean = false;
      this.pendingReject = reject;
      udp.on('message', (info: socket.SocketMessageInfo): void => {
        if (settled) {
          return;
        }
        settled = true;
        const bytes: Uint8Array = new Uint8Array(info.message);
        const result: UdpResultInfo = new UdpResultInfo(
          Date.now() - startMs,
          bytes.byteLength,
          bytesToHexText(bytes),
          this.decoder.decodeWithStream(bytes),
          info.remoteInfo.address,
          info.remoteInfo.port
        );
        this.pendingReject = null;
        this.closeSocket();
        resolve(result);
      });
      udp.on('error', (error: BusinessError): void => {
        if (settled) {
          return;
        }
        settled = true;
        this.pendingReject = null;
        this.closeSocket();
        reject(new Error(error.message));
      });
      this.timeoutId = setTimeout((): void => {
        if (settled) {
          return;
        }
        settled = true;
        this.pendingReject = null;
        this.closeSocket();
        reject(new Error(`等待响应超时（${timeoutMs}ms）`));
      }, timeoutMs);
      const sendOptions: socket.UDPSendOptions = {
        address: { address: host, port: port },
        data: buffer
      };
      udp.send(sendOptions).catch((error: BusinessError): void => {
        if (settled) {
          return;
        }
        settled = true;
        this.pendingReject = null;
        this.closeSocket();
        reject(new Error(error.message));
      });
    });
  }
}
