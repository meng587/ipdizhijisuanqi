import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';

export class MacLookupResult {
  readonly vendor: string;
  readonly blockType: string;

  constructor(vendor: string, blockType: string) {
    this.vendor = vendor;
    this.blockType = blockType;
  }
}

// 回退精简表：rawfile/oui.txt 缺失或解析失败时使用
const FALLBACK_ENTRIES: string[] = [
  '00000C|Cisco Systems, Inc',
  '00001A|Juniper Networks',
  '0000F0|Samsung Electronics Co.,Ltd',
  '0001B3|Shenzhen Fujike Cable co,.Ltd',
  '000255|ASENSARIA CO., LTD.',
  '000272|Hewlett Packard',
  '0003BA|Cisco Systems, Inc',
  '0004AC|Extreme Networks',
  '000569|Intel Corporate',
  '0007EB|Cisco Systems, Inc',
  '000928|Proxim, Inc.',
  '000C29|VMware, Inc.',
  '000E08|Cisco Systems, Inc',
  '000F1F|Cisco Systems, Inc',
  '00104B|Nokia Corporation',
  '001109|Cisco Systems, Inc',
  '0011BB|Gateway 2000',
  '001346|Cisco Systems, Inc',
  '001500|Huawei Technologies Co.,Ltd',
  '00155D|Microsoft Corporation',
  '0017FA|Apple, Inc.',
  '0018DE|Hewlett-Packard Company',
  '001A11|Google, Inc.',
  '001B44|Apple, Inc.',
  '001C23|Apple, Inc.',
  '001CB3|Apple, Inc.',
  '001E52|Cisco Systems, Inc',
  '001FF3|Apple, Inc.',
  '0021E9|Apple, Inc.',
  '00233A|Apple, Inc.',
  '002436|Apple, Inc.',
  '002500|Huawei Technologies Co.,Ltd',
  '00259D|Apple, Inc.',
  '0026B0|Apple, Inc.',
  '002710|Apple, Inc.',
  '002ECC|Apple, Inc.',
  '003065|Apple Computer, Inc.',
  '0050BA|Netgear',
  '00601D|IBM',
  '0071C6|Quanta Computer Inc.',
  '008048|Sony Corporation',
  '009027|Cisco Systems, Inc',
  '00A057|Zyxel Communications Corporation',
  '00C09F|Western Digital',
  '00D0B7|D-Link Corporation',
  '00E018|Netgear',
  '020000|Xerox Corporation',
  '080007|IBM',
  '080009|Hewlett-Packard Company',
  '08002B|Digital Equipment Corporation',
  '08005A|IBM',
  '081F71|Apple, Inc.',
  '0C4DEC|Huawei Device Co., Ltd.',
  '1006A7|Huawei Technologies Co.,Ltd',
  '105BDB|Hon Hai Precision Ind. Co.,Ltd.',
  '10DDB1|Sony Corporation',
  '14CFA5|Xiaomi Communications Co Ltd',
  '1831BF|BEIJING XIAOMI MOBILE SOFTWARE CO.,LTD',
  '18E2C2|Shenzhen Yunlink Technology Co,.Ltd',
  '1C6266|ARRIS Group, Inc.',
  '201605|Xiaomi Communications Co Ltd',
  '2405FF|Huawei Technologies Co.,Ltd',
  '245E1D|Shenzhen Mercury Communication Technologies Co.,Ltd.',
  '286C07|Xiaomi Communications Co Ltd',
  '2CAB00|TP-LINK TECHNOLOGIES CO.,LTD.',
  '30B65C|Apple, Inc.',
  '34237C|Huawei Technologies Co.,Ltd',
  '38F8D7|Shenzhen Skyworth Digital Technology Co., Ltd.',
  '3C22FB|Apple, Inc.',
  '403188|Xiaomi Communications Co Ltd',
  '44D8F2|Hon Hai Precision Ind. Co.,Ltd.',
  '485A3F|HUAWEI TECHNOLOGIES CO.,LTD',
  '4C1E81|Huawei Technologies Co.,Ltd',
  '502B73|Huawei Technologies Co.,Ltd',
  '5404A6|Apple, Inc.',
  '58442B|Shenzhen Skyworth Digital Technology Co., Ltd.',
  '5C6A80|Hon Hai Precision Ind. Co.,Ltd.',
  '6045BD|Apple, Inc.',
  '640980|Apple, Inc.',
  '68A86D|Apple, Inc.',
  '6C19C0|Intel Corporate',
  '70B3D5|IEEE Registration Authority',
  '747548|Apple, Inc.',
  '7811DC|TP-LINK TECHNOLOGIES CO.,LTD.',
  '7CB2A4|TP-LINK TECHNOLOGIES CO.,LTD.',
  '80E82D|Huawei Technologies Co.,Ltd',
  '84A8E4|Apple, Inc.',
  '8853D4|Apple, Inc.',
  '8C161D|Hangzhou Hikvision Digital Technology Co.,Ltd.',
  '90671B|Xiaomi Communications Co Ltd',
  '94B10C|Apple, Inc.',
  '9822EF|Hon Hai Precision Ind. Co.,Ltd.',
  '9C207B|Apple, Inc.',
  'A400C1|Apple, Inc.',
  'A4B197|Apple, Inc.',
  'A4C361|Apple, Inc.',
  'A4D18C|Apple, Inc.',
  'ACDE48000|IEEE Registration Authority',
  'B00CD6|Intel Corporate',
  'B0487A|TP-LINK TECHNOLOGIES CO.,LTD.',
  'B47C9C|Huawei Technologies Co.,Ltd',
  'B86714|HUAWEI TECHNOLOGIES CO.,LTD',
  'BC52B7|Apple, Inc.',
  'C0E7D0|Shenzhen Yunlink Technology Co,.Ltd',
  'C81479|Apple, Inc.',
  'CC08E0|Apple, Inc.',
  'D022BE|Apple, Inc.',
  'D4909C|Apple, Inc.',
  'DCEC7D|Apple, Inc.',
  'E0469A|Intel Corporate',
  'E0F847|Hangzhou Hikvision Digital Technology Co.,Ltd.',
  'E42B9C|Apple, Inc.',
  'E4CD0D|Huawei Technologies Co.,Ltd',
  'E8508B|Apple, Inc.',
  'EC102C|Huawei Technologies Co.,Ltd',
  'F0B47B|Huawei Technologies Co.,Ltd',
  'F4CE38|Xiaomi Communications Co Ltd',
  'F81EDF|HUAWEI TECHNOLOGIES CO.,LTD',
  'FC4596|Apple, Inc.',
  'FCC233|Amazon Technologies Inc.'
];

export class MacOuiStore {
  private static instance: MacOuiStore | null = null;
  private entries: Map<string, string> = new Map();
  private loaded: boolean = false;
  private loading: Promise<boolean> | null = null;

  static getInstance(): MacOuiStore {
    if (MacOuiStore.instance === null) {
      MacOuiStore.instance = new MacOuiStore();
    }
    return MacOuiStore.instance;
  }

  isLoaded(): boolean {
    return this.loaded;
  }

  async ensureLoaded(context: common.Context): Promise<boolean> {
    if (this.loaded) {
      return true;
    }
    if (this.loading === null) {
      this.loading = this.load(context);
    }
    return this.loading;
  }

  private async load(context: common.Context): Promise<boolean> {
    let text: string = '';
    try {
      const content: Uint8Array = await context.resourceManager.getRawFileContent('oui.txt');
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
      text = decoder.decodeWithStream(content);
    } catch (error) {
      text = '';
    }
    const lines: string[] = text.length > 0 ? text.split('\n') : FALLBACK_ENTRIES;
    let parsedCount: number = 0;
    for (let i: number = 0; i < lines.length; i++) {
      const line: string = lines[i].trim();
      if (line.length === 0) {
        continue;
      }
      const sep: number = line.indexOf('|');
      if (sep <= 0) {
        continue;
      }
      const prefix: string = line.substring(0, sep).toUpperCase();
      const vendor: string = line.substring(sep + 1).trim();
      const validLength: boolean = prefix.length === 6 || prefix.length === 7 || prefix.length === 9;
      if (!validLength || vendor.length === 0) {
        continue;
      }
      this.entries.set(prefix, vendor);
      parsedCount++;
    }
    this.loaded = parsedCount > 0;
    return this.loaded;
  }

  lookup(macText: string): MacLookupResult | null {
    let hex: string = '';
    for (let i: number = 0; i < macText.length; i++) {
      const ch: string = macText.charAt(i);
      if (ch === ':' || ch === '-' || ch === '.') {
        continue;
      }
      if ('0123456789abcdefABCDEF'.indexOf(ch) < 0) {
        return null;
      }
      hex += ch;
    }
    if (hex.length < 6) {
      return null;
    }
    hex = hex.toUpperCase();
    const tryLengths: number[] = [9, 7, 6];
    const typeLabels: string[] = ['MA-S（36 位）', 'MA-M（28 位）', 'MA-L（24 位）'];
    for (let i: number = 0; i < tryLengths.length; i++) {
      const length: number = tryLengths[i];
      if (hex.length < length) {
        continue;
      }
      const vendor: string | undefined = this.entries.get(hex.substring(0, length));
      if (vendor !== undefined) {
        return new MacLookupResult(vendor, typeLabels[i]);
      }
    }
    return null;
  }
}
