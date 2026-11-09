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
import { formInfo } from '@kit.FormKit';
import { CardFuncConfigStore } from '../model/CardFuncConfigStore';

const DOMAIN = 0x0004;
const TAG = 'EntryEditAbility';
const DIMENSION_1_2: string = 'Dimension_1_2';
const DIMENSION_2_2: string = 'Dimension_2_2';
const DIMENSION_2_4: string = 'Dimension_2_4';

/**
 * 全屏卡片编辑 UIAbility：桌面长按卡片「编辑」经 formConfigAbility 拉起，
 * 直接加载 pages/CardSettings（冷启动 onCreate / 热启动 onNewWant 均携带 formId）。
 * 配置为全局配置，不依赖单卡上下文；若 want 携带 dimension 则顺手补注册，
 * 兜底 1.6.0 升级前已添加、注册表中缺失的旧卡片实例。
 */
export default class EntryEditAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'onCreate');
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.error(DOMAIN, TAG, 'Failed to set colorMode. Cause: %{public}s', JSON.stringify(err));
    }
    this.reconcileFormFromWant(want);
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'onNewWant');
    this.reconcileFormFromWant(want);
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageCreate');
    windowStage.getMainWindow().then((mainWindow: window.Window) => {
      mainWindow.setWindowLayoutFullScreen(true).then(() => {
        hilog.info(DOMAIN, TAG, 'Succeeded in setting the window layout to full-screen mode.');
      }).catch((e: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'Failed to set the window layout to full-screen mode. Cause: %{public}s', JSON.stringify(e));
      });
    }).catch((err: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'Failed to obtain the main window. Cause: %{public}s', JSON.stringify(err));
    });

    windowStage.loadContent('pages/CardSettings', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load the content. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'onBackground');
  }

  private reconcileFormFromWant(want: Want): void {
    const wantParams: Record<string, Object> | undefined = want.parameters;
    if (wantParams === undefined) {
      hilog.info(DOMAIN, TAG, 'reconcileFormFromWant: no parameters');
      return;
    }
    // 全屏卡片编辑场景官方文档键为字面量 'formId'，IDENTITY_KEY 为 onAddForm 场景键，双读兼容。
    let rawFormId: Object | undefined = wantParams['formId'];
    if (rawFormId === undefined) {
      rawFormId = wantParams[formInfo.FormParam.IDENTITY_KEY];
    }
    if (rawFormId === undefined) {
      hilog.info(DOMAIN, TAG, 'reconcileFormFromWant: no formId, skip');
      return;
    }
    const formId: string = String(rawFormId);
    const dimension: string = this.resolveDimensionText(wantParams);
    hilog.info(DOMAIN, TAG, 'reconcileFormFromWant, formId: %{public}s, dimension: %{public}s', formId, dimension);
    if (dimension.length === 0) {
      return;
    }
    CardFuncConfigStore.registerForm(this.context, formId, dimension).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'registerForm failed, formId: %{public}s, code: %{public}d, message: %{public}s',
        formId, error.code, error.message);
    });
  }

  private resolveDimensionText(wantParams: Record<string, Object>): string {
    let rawDimension: Object | undefined = wantParams['dimension'];
    if (rawDimension === undefined) {
      rawDimension = wantParams[formInfo.FormParam.DIMENSION_KEY];
    }
    if (rawDimension === undefined) {
      return '';
    }
    const dimensionValue: number = Number(rawDimension);
    if (Number.isNaN(dimensionValue)) {
      return '';
    }
    if (dimensionValue === formInfo.FormDimension.Dimension_1_2) {
      return DIMENSION_1_2;
    }
    if (dimensionValue === formInfo.FormDimension.Dimension_2_4) {
      return DIMENSION_2_4;
    }
    if (dimensionValue === formInfo.FormDimension.Dimension_2_2) {
      return DIMENSION_2_2;
    }
    return '';
  }
}
