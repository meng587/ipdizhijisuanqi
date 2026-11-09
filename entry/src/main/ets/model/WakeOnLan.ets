import { socket } from '@kit.NetworkKit';

export class WakeOnLan {
  static buildMagicPacket(macBytes: number[]): ArrayBuffer {
    const packet: Uint8Array = new Uint8Array(102);
    for (let i: number = 0; i < 6; i++) {
      packet[i] = 0xFF;
    }
    for (let i: number = 0; i < 16; i++) {
      for (let j: number = 0; j < 6; j++) {
        packet[6 + i * 6 + j] = macBytes[j];
      }
    }
    return packet.buffer;
  }

  static async sendMagicPacket(macBytes: number[], host: string, port: number): Promise<void> {
    const udp: socket.UDPSocket = socket.constructUDPSocketInstance();
    try {
      const localAddr: socket.NetAddress = { address: '0.0.0.0', port: 0, family: 1 };
      await udp.bind(localAddr);
      const extraOptions: socket.UDPExtraOptions = { broadcast: true };
      await udp.setExtraOptions(extraOptions);
      const remoteAddr: socket.NetAddress = { address: host, port: port, family: 1 };
      const sendOptions: socket.UDPSendOptions = { address: remoteAddr, data: WakeOnLan.buildMagicPacket(macBytes) };
      await udp.send(sendOptions);
    } finally {
      udp.close();
    }
  }
}
