import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/**
 * 运行时可切换主题调色板。
 * 所有界面颜色通过 appColor('资源名') 获取，AppStorage 中的 theme_id 决定当前主题。
 * 主题切换时由 Index 根节点按 theme_id 重建子树，保证整棵树重新读取颜色。
 */
export interface ThemeColors {
  id: string;
  name: string;
  tagline: string;
  isDark: boolean;
  previewStart: string;
  previewEnd: string;
  primary: string;
  onPrimary: string;
  logoStart: string;
  logoEnd: string;
  logoText: string;
  onError: string;
  heroBorder: string;
  pageBg: string;
  pageBgTop: string;
  cardBg: string;
  cardBorder: string;
  textPrimary: string;
  textSecondary: string;
  inputBg: string;
  sliderTrack: string;
  sliderStart: string;
  sliderEnd: string;
  divider: string;
  errorBg: string;
  errorText: string;
  gradientStart: string;
  gradientEnd: string;
  cardShadow: string;
  buttonShadow: string;
  primarySoft: string;
  primarySoftEnd: string;
  frostedTint: string;
  vendorAction: string;
  successText: string;
  warnText: string;
  successSoft: string;
  warnSoft: string;
  dangerSoft: string;
  neutralSoft: string;
}

export const THEME_KEY: string = 'theme_id';
const THEME_PREFS_NAME: string = 'app_settings';
let themePrefs: preferences.Preferences | undefined = undefined;

/** 启动时从本地 Preferences 恢复上次选择的主题 */
export function initThemeStorage(context: common.Context): void {
  try {
    themePrefs = preferences.getPreferencesSync(context, { name: THEME_PREFS_NAME });
    const saved: string = themePrefs.getSync(THEME_KEY, DEFAULT_THEME_ID) as string;
    AppStorage.setOrCreate(THEME_KEY, getThemeById(saved).id);
  } catch (e) {
    AppStorage.setOrCreate(THEME_KEY, DEFAULT_THEME_ID);
  }
}
export const DEFAULT_THEME_ID: string = 'tech_blue';

export const THEMES: ThemeColors[] = [
  {
    id: 'tech_blue', name: '科技蓝', tagline: '默认 · 沉稳工程感', isDark: false,
    previewStart: '#3D6BFF', previewEnd: '#131C3F',
    primary: '#3D6BFF', onPrimary: '#FFFFFF', logoStart: '#3D6BFF', logoEnd: '#131C3F', logoText: '#FFFFFF', onError: '#FFFFFF', heroBorder: '#00000000', pageBg: '#F4F6FB', pageBgTop: '#E9EEFC', cardBg: '#FFFFFF',
    cardBorder: '#140F172A', textPrimary: '#0F172A', textSecondary: '#64748B',
    inputBg: '#F1F4FA', sliderTrack: '#E2E8F0', sliderStart: '#3D6BFF', sliderEnd: '#22B8E6', divider: '#E8EDF5',
    errorBg: '#FEE2E2', errorText: '#EF4444',
    gradientStart: '#3D6BFF', gradientEnd: '#131C3F',
    cardShadow: '#1A3D6BFF', buttonShadow: '#400B1530',
    primarySoft: '#143D6BFF', primarySoftEnd: '#1422B8E6',
    frostedTint: '#59FFFFFF', vendorAction: '#0D9488',
    successText: '#059669', warnText: '#D97706',
    successSoft: '#1410B981', warnSoft: '#14F59E0B',
    dangerSoft: '#14EF4444', neutralSoft: '#1464748B'
  },
  {
    id: 'aurora_teal', name: '极光青', tagline: '清爽 · 网络数据感', isDark: false,
    previewStart: '#34D3E8', previewEnd: '#0B2430',
    primary: '#0AA6B5', onPrimary: '#FFFFFF', logoStart: '#0AA6B5', logoEnd: '#0B2430', logoText: '#FFFFFF', onError: '#FFFFFF', heroBorder: '#00000000', pageBg: '#F2F8F9', pageBgTop: '#E2F4F7', cardBg: '#FFFFFF',
    cardBorder: '#140B2430', textPrimary: '#0F172A', textSecondary: '#5B7A82',
    inputBg: '#EFF6F7', sliderTrack: '#D9EBEE', sliderStart: '#0AA6B5', sliderEnd: '#34D3E8', divider: '#E2EEF0',
    errorBg: '#FEE2E2', errorText: '#EF4444',
    gradientStart: '#0AA6B5', gradientEnd: '#0B2430',
    cardShadow: '#1A0AA6B5', buttonShadow: '#400B2430',
    primarySoft: '#140AA6B5', primarySoftEnd: '#1434D3E8',
    frostedTint: '#59FFFFFF', vendorAction: '#0D9488',
    successText: '#059669', warnText: '#D97706',
    successSoft: '#1410B981', warnSoft: '#14F59E0B',
    dangerSoft: '#14EF4444', neutralSoft: '#145B7A82'
  },
  {
    id: 'dusk_violet', name: '霞光紫', tagline: '年轻 · 渐变灵动', isDark: false,
    previewStart: '#6E5BFF', previewEnd: '#F472B6',
    primary: '#6E5BFF', onPrimary: '#FFFFFF', logoStart: '#6E5BFF', logoEnd: '#231A4D', logoText: '#FFFFFF', onError: '#FFFFFF', heroBorder: '#00000000', pageBg: '#F5F4FC', pageBgTop: '#ECE9FB', cardBg: '#FFFFFF',
    cardBorder: '#14231A4D', textPrimary: '#141230', textSecondary: '#6B688F',
    inputBg: '#F3F2FA', sliderTrack: '#E3E0F5', sliderStart: '#6E5BFF', sliderEnd: '#F472B6', divider: '#E9E7F4',
    errorBg: '#FEE2E2', errorText: '#EF4444',
    gradientStart: '#6E5BFF', gradientEnd: '#231A4D',
    cardShadow: '#1A6E5BFF', buttonShadow: '#40231A4D',
    primarySoft: '#146E5BFF', primarySoftEnd: '#14F472B6',
    frostedTint: '#59FFFFFF', vendorAction: '#0D9488',
    successText: '#059669', warnText: '#D97706',
    successSoft: '#1410B981', warnSoft: '#14F59E0B',
    dangerSoft: '#14EF4444', neutralSoft: '#146B688F'
  },
  {
    id: 'midnight_gold', name: '暗夜黑金', tagline: '曜石 · 香槟金', isDark: true,
    previewStart: '#D6B981', previewEnd: '#14151A',
    primary: '#D6B981', onPrimary: '#18140D', logoStart: '#E2C58F', logoEnd: '#BF9D62', logoText: '#18140D', onError: '#2A1111', heroBorder: '#3DD6B981',
    pageBg: '#0A0B0E', pageBgTop: '#13151A', cardBg: '#15171C',
    cardBorder: '#1FFFFFFF', textPrimary: '#F4F2EC', textSecondary: '#979BA6',
    inputBg: '#1D2027', sliderTrack: '#30343D', sliderStart: '#BF9D62', sliderEnd: '#F0D9A8', divider: '#252932',
    errorBg: '#2D1919', errorText: '#FF9B8F',
    gradientStart: '#2A2219', gradientEnd: '#0E1014',
    cardShadow: '#66000000', buttonShadow: '#80000000',
    primarySoft: '#21C8A96F', primarySoftEnd: '#12D6B981',
    frostedTint: '#E614161B', vendorAction: '#3B3022',
    successText: '#65D6A7', warnText: '#D8BA84',
    successSoft: '#1F65D6A7', warnSoft: '#1FD8BA84',
    dangerSoft: '#26FF9B8F', neutralSoft: '#26979BA6'
  }
];

export function getThemeById(id: string): ThemeColors {
  for (let i: number = 0; i < THEMES.length; i++) {
    if (THEMES[i].id === id) {
      return THEMES[i];
    }
  }
  return THEMES[0];
}

export function currentTheme(): ThemeColors {
  let id: string | undefined = undefined;
  try {
    id = AppStorage.get<string>(THEME_KEY);
  } catch (e) {
    id = undefined;
  }
  return getThemeById(id === undefined || id === null || id.length === 0 ? DEFAULT_THEME_ID : id);
}

export function applyTheme(id: string): void {
  const targetId: string = getThemeById(id).id;
  AppStorage.setOrCreate(THEME_KEY, targetId);
  if (themePrefs !== undefined) {
    try {
      themePrefs.putSync(THEME_KEY, targetId);
      themePrefs.flush();
    } catch (e) {
      // 忽略写入失败，当前会话主题仍生效
    }
  }
}

export function themeColor(theme: ThemeColors, name: string): string {
  switch (name) {
    case 'primary_color': return theme.primary;
    case 'on_primary_color': return theme.onPrimary;
    case 'logo_start_color': return theme.logoStart;
    case 'logo_end_color': return theme.logoEnd;
    case 'logo_text_color': return theme.logoText;
    case 'on_error_color': return theme.onError;
    case 'hero_border_color': return theme.heroBorder;
    case 'page_bg_color': return theme.pageBg;
    case 'page_bg_top_color': return theme.pageBgTop;
    case 'card_bg_color': return theme.cardBg;
    case 'card_border_color': return theme.cardBorder;
    case 'text_primary_color': return theme.textPrimary;
    case 'text_secondary_color': return theme.textSecondary;
    case 'input_bg_color': return theme.inputBg;
    case 'slider_track_color': return theme.sliderTrack;
    case 'slider_start_color': return theme.sliderStart;
    case 'slider_end_color': return theme.sliderEnd;
    case 'divider_color': return theme.divider;
    case 'error_bg_color': return theme.errorBg;
    case 'error_text_color': return theme.errorText;
    case 'gradient_start_color': return theme.gradientStart;
    case 'gradient_end_color': return theme.gradientEnd;
    case 'card_shadow_color': return theme.cardShadow;
    case 'button_shadow_color': return theme.buttonShadow;
    case 'primary_soft_color': return theme.primarySoft;
    case 'primary_soft_end_color': return theme.primarySoftEnd;
    case 'frosted_tint_color': return theme.frostedTint;
    case 'vendor_action_color': return theme.vendorAction;
    case 'success_text_color': return theme.successText;
    case 'warn_text_color': return theme.warnText;
    case 'success_soft_color': return theme.successSoft;
    case 'warn_soft_color': return theme.warnSoft;
    case 'danger_soft_color': return theme.dangerSoft;
    case 'neutral_soft_color': return theme.neutralSoft;
    case 'start_window_background': return theme.pageBg;
    default: return theme.primary;
  }
}

/** 读取当前主题下的颜色值（字符串色值，ArkUI 可直接使用） */
export function appColor(name: string): string {
  return themeColor(currentTheme(), name);
}