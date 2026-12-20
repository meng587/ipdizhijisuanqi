/*
 * Copyright (c) 2026 Huawei Device Co., Ltd.
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { initThemeStorage } from '../theme/ThemeManager';

const DOMAIN = 0x0000;
const CARD_TARGET_KEY: string = 'card_target_func';
const CARD_FUNC_PAGE_HOME: number = -1;
const CARD_FUNC_PAGE_MAX: number = 14;

interface CardLaunchParams {
  funcPage?: number | string;
}

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      initThemeStorage(this.context);
    } catch (e) {
      hilog.error(DOMAIN, 'testTag', 'Failed to restore theme id: %{public}s', JSON.stringify(e));
    }
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, 'testTag', 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onCreate');
    this.handleCardLaunchParams(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onNewWant');
    this.handleCardLaunchParams(want);
  }

  private handleCardLaunchParams(want: Want): void {
    const wantParams: Record<string, Object> | undefined = want.parameters;
    if (wantParams === undefined) {
      return;
    }
    const rawParams: Object | undefined = wantParams.params;
    if (rawParams === undefined) {
      return;
    }
    let funcPage: number = Number.NaN;
    if (typeof rawParams === 'string') {
      const paramsText: string = rawParams as string;
      if (paramsText.trim().length === 0) {
        return;
      }
      try {
        const parsed: CardLaunchParams = JSON.parse(paramsText) as CardLaunchParams;
        funcPage = this.normalizeFuncPage(parsed.funcPage);
      } catch (err) {
        hilog.warn(DOMAIN, 'testTag', 'Failed to parse card params. Cause: %{public}s', JSON.stringify(err));
        return;
      }
    } else {
      funcPage = this.normalizeFuncPage((rawParams as CardLaunchParams).funcPage);
    }
    if (!EntryAbility.isValidFuncPage(funcPage)) {
      hilog.warn(DOMAIN, 'testTag', 'Invalid card funcPage: %{public}f', funcPage);
      return;
    }
    AppStorage.setOrCreate(CARD_TARGET_KEY, funcPage);
    hilog.info(DOMAIN, 'testTag', 'Card target saved, funcPage: %{public}d', funcPage);
  }

  private normalizeFuncPage(rawValue: number | string | undefined): number {
    if (rawValue === undefined) {
      return Number.NaN;
    }
    if (typeof rawValue === 'string') {
      const text: string = rawValue;
      if (text.trim().length === 0) {
        return Number.NaN;
      }
      const parsedNum: number = Number(text.trim());
      if (Number.isNaN(parsedNum)) {
        return Number.NaN;
      }
      return parsedNum;
    }
    return rawValue;
  }

  private static isValidFuncPage(funcPage: number): boolean {
    return Number.isInteger(funcPage) && funcPage >= CARD_FUNC_PAGE_HOME && funcPage <= CARD_FUNC_PAGE_MAX;
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // Main window is created, set main page for this ability
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageCreate');

    windowStage.getMainWindow().then((mainWindow: window.Window) => {
      mainWindow.setWindowLayoutFullScreen(true).then(() => {
        hilog.info(DOMAIN, 'testTag', 'Succeeded in setting the window layout to full-screen mode.');
      }).catch((e: BusinessError) => {
        hilog.error(DOMAIN, 'testTag', 'Failed to set the window layout to full-screen mode. Cause: %{public}s', JSON.stringify(e));
      });
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, 'testTag', 'Failed to obtain the main window. Cause: %{public}s', JSON.stringify(err));
    });

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'testTag', 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'testTag', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    // Main window is destroyed, release UI related resources
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    // Ability has brought to foreground
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    // Ability has back to background
    hilog.info(DOMAIN, 'testTag', '%{public}s', 'Ability onBackground');
  }
}