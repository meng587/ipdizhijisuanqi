import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

const STORE_NAME = 'func_settings';
const KEY_CARD_ORDER = 'card_order';

export class FuncOrderStore {
  static async loadOrder(context: common.Context): Promise<number[]> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    const rawValue: preferences.ValueType = store.getSync(KEY_CARD_ORDER, '');
    const raw: string = typeof rawValue === 'string' ? rawValue : '';
    if (raw.length === 0) {
      return [];
    }
    const order: number[] = [];
    const parts: string[] = raw.split(',');
    for (let i: number = 0; i < parts.length; i++) {
      const value: number = parseInt(parts[i], 10);
      if (!isNaN(value)) {
        order.push(value);
      }
    }
    return order;
  }

  static async saveOrder(context: common.Context, order: number[]): Promise<void> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    await store.put(KEY_CARD_ORDER, order.join(','));
    await store.flush();
  }
}
