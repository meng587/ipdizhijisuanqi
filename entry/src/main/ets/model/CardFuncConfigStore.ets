import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const STORE_NAME = 'func_settings';
const KEY_CARD_FUNC_CONFIG = 'card_func_config';
const KEY_CARD_FORM_REGISTRY = 'card_form_registry';
const DOMAIN = 0x0002;
const TAG = 'CardFuncConfig';

const CARD_FUNC_MIN = -1;
const CARD_FUNC_MAX = 14;
const CARD_CONFIG_MIN_COUNT = 1;
const CARD_CONFIG_MAX_COUNT = 6;
const DEFAULT_CARD_FUNC_CONFIG: number[] = [-1, 1, 5, 9, 14, 8];
const DIMENSION_2_2: string = 'Dimension_2_2';
const DIMENSION_2_4: string = 'Dimension_2_4';
const CAPACITY_2_2: number = 4;
const CAPACITY_2_4: number = 6;

/**
 * 卡片按钮数据（formBindingData 下发的 btnList 数组元素）。
 */
export interface CardButton {
  label: string;
  func: number;
}

/**
 * 共享功能名表：-1（IP 计算/主页）与 0~14（功能面板）→ 中文名。
 * 键为功能 ID 的字符串形式，与 preferences CSV、卡片下发数据共用同一数据源。
 */
export const FUNC_LABELS: Record<string, string> = {
  '-1': 'IP 计算',
  '0': '进制转换',
  '1': '子网划分',
  '2': '域名解析',
  '3': '端口扫描',
  '4': 'Telnet',
  '5': 'Ping 测试',
  '6': 'WoL 唤醒',
  '7': 'IP 查询',
  '8': '局域网扫描',
  '9': 'MAC 厂商查询',
  '10': 'Whois 查询',
  '11': 'UDP 测试',
  '12': 'HTTP 测试',
  '13': '数值转换',
  '14': '证书查询'
};

export function getFuncLabel(funcId: number): string {
  const label: string | undefined = FUNC_LABELS[funcId.toString()];
  return label !== undefined ? label : `功能 ${funcId}`;
}

export class CardFuncConfigStore {
  /**
   * 默认卡片功能配置（与 1.6.0 卡片硬编码现状一致）。
   */
  static getDefaultConfig(): number[] {
    return DEFAULT_CARD_FUNC_CONFIG.slice(0);
  }

  /**
   * 读取卡片功能配置：CSV 解析，过滤非法值（仅保留 -1 与 0~14，去重），
   * 空/损坏时回退默认配置 [-1,1,5,9,14,8]。
   */
  static async loadConfig(context: common.Context): Promise<number[]> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    const rawValue: preferences.ValueType = store.getSync(KEY_CARD_FUNC_CONFIG, '');
    const raw: string = typeof rawValue === 'string' ? rawValue : '';
    if (raw.length === 0) {
      return DEFAULT_CARD_FUNC_CONFIG.slice(0);
    }
    const ids: number[] = [];
    const parts: string[] = raw.split(',');
    for (let i = 0; i < parts.length; i++) {
      const part: string = parts[i].trim();
      if (part.length === 0 || !/^-?\d+$/.test(part)) {
        continue;
      }
      const value: number = parseInt(part, 10);
      if (!isNaN(value) && value >= CARD_FUNC_MIN && value <= CARD_FUNC_MAX && ids.indexOf(value) < 0) {
        ids.push(value);
      }
    }
    if (ids.length === 0) {
      hilog.warn(DOMAIN, TAG, 'loadConfig: corrupted config "%{public}s", fallback to default', raw);
      return DEFAULT_CARD_FUNC_CONFIG.slice(0);
    }
    return ids;
  }

  /**
   * 保存卡片功能配置：校验 1 ≤ ids.length ≤ 6，CSV 写入 + flush。
   * 长度非法时仅记录日志不写入（调用方 UI 已阻止该状态）。
   */
  static async saveConfig(context: common.Context, ids: number[]): Promise<void> {
    if (ids.length < CARD_CONFIG_MIN_COUNT || ids.length > CARD_CONFIG_MAX_COUNT) {
      hilog.warn(DOMAIN, TAG, 'saveConfig rejected, invalid length: %{public}d', ids.length);
      return;
    }
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    await store.put(KEY_CARD_FUNC_CONFIG, ids.join(','));
    await store.flush();
  }

  /**
   * 注册桌面卡片实例（formId → dimension），保存配置后按注册表逐个刷新。
   */
  static async registerForm(context: common.Context, formId: string, dimension: string): Promise<void> {
    if (formId.length === 0) {
      hilog.warn(DOMAIN, TAG, 'registerForm rejected, empty formId');
      return;
    }
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    const registry: Record<string, string> = CardFuncConfigStore.readRegistry(store);
    registry[formId] = dimension;
    await store.put(KEY_CARD_FORM_REGISTRY, JSON.stringify(registry));
    await store.flush();
  }

  /**
   * 注销桌面卡片实例（不存在时静默成功）。
   */
  static async removeForm(context: common.Context, formId: string): Promise<void> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    const registry: Record<string, string> = CardFuncConfigStore.readRegistry(store);
    if (registry[formId] === undefined) {
      return;
    }
    const next: Record<string, string> = {};
    const formIds: string[] = Object.keys(registry);
    for (let i = 0; i < formIds.length; i++) {
      if (formIds[i] !== formId) {
        next[formIds[i]] = registry[formIds[i]];
      }
    }
    await store.put(KEY_CARD_FORM_REGISTRY, JSON.stringify(next));
    await store.flush();
  }

  /**
   * 列出当前已注册的全部卡片实例（formId → dimension），解析失败返回空 Record。
   */
  static async listForms(context: common.Context): Promise<Record<string, string>> {
    const store: preferences.Preferences = await preferences.getPreferences(context, STORE_NAME);
    return CardFuncConfigStore.readRegistry(store);
  }

  /**
   * 按卡片尺寸容量裁剪配置并组装按钮数据：
   * Dimension_2_2 → 前 4 项，Dimension_2_4 → 前 6 项，其余（含 1x2）→ 0 项。
   */
  static buildButtons(ids: number[], dimension: string): CardButton[] {
    let capacity: number = 0;
    if (dimension === DIMENSION_2_2) {
      capacity = CAPACITY_2_2;
    } else if (dimension === DIMENSION_2_4) {
      capacity = CAPACITY_2_4;
    }
    const buttons: CardButton[] = [];
    for (let i = 0; i < ids.length && buttons.length < capacity; i++) {
      const funcId: number = ids[i];
      if (funcId >= CARD_FUNC_MIN && funcId <= CARD_FUNC_MAX) {
        buttons.push({ label: getFuncLabel(funcId), func: funcId });
      }
    }
    return buttons;
  }

  private static readRegistry(store: preferences.Preferences): Record<string, string> {
    const rawValue: preferences.ValueType = store.getSync(KEY_CARD_FORM_REGISTRY, '');
    const raw: string = typeof rawValue === 'string' ? rawValue : '';
    if (raw.length === 0) {
      return {};
    }
    try {
      const parsed: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
      const registry: Record<string, string> = {};
      const formIds: string[] = Object.keys(parsed);
      for (let i = 0; i < formIds.length; i++) {
        const dimension: Object = parsed[formIds[i]];
        if (typeof dimension === 'string') {
          registry[formIds[i]] = dimension;
        }
      }
      return registry;
    } catch (error) {
      hilog.warn(DOMAIN, TAG, 'readRegistry: corrupted registry, cause: %{public}s', JSON.stringify(error));
      return {};
    }
  }
}
