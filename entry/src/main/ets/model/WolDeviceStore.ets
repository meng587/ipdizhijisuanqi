import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

export class WolDevice {
  name: string = '';
  mac: string = '';
  host: string = '';
  port: number = 9;

  constructor(name: string, mac: string, host: string, port: number) {
    this.name = name;
    this.mac = mac;
    this.host = host;
    this.port = port;
  }
}

interface WolDeviceRaw {
  name: string;
  mac: string;
  host: string;
  port: number;
}

const STORE_NAME = 'wol_devices';
const KEY_DEVICES = 'devices';
const MAX_DEVICE_COUNT = 20;

export class WolDeviceStore {
  static async loadDevices(context: common.Context): Promise<WolDevice[]> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    const rawValue: preferences.ValueType = store.getSync(KEY_DEVICES, '');
    const raw: string = typeof rawValue === 'string' ? rawValue : '';
    const devices: WolDevice[] = [];
    if (raw.length === 0) {
      return devices;
    }
    try {
      const parsed = JSON.parse(raw) as WolDeviceRaw[];
      for (let i: number = 0; i < parsed.length; i++) {
        const item: WolDeviceRaw = parsed[i];
        if (typeof item.name !== 'string' || typeof item.mac !== 'string' ||
          typeof item.host !== 'string' || typeof item.port !== 'number') {
          continue;
        }
        devices.push(new WolDevice(item.name, item.mac, item.host, item.port));
      }
    } catch (error) {
      return [];
    }
    return devices;
  }

  static async saveDevices(context: common.Context, devices: WolDevice[]): Promise<void> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    await store.put(KEY_DEVICES, JSON.stringify(devices));
    await store.flush();
  }
}
