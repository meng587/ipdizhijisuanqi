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

import { FormExtensionAbility, formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { CardButton, CardFuncConfigStore } from '../model/CardFuncConfigStore';

const DOMAIN = 0x0001;
const TAG = 'EntryFormAbility';
const DIMENSION_1_2: string = 'Dimension_1_2';
const DIMENSION_2_2: string = 'Dimension_2_2';
const DIMENSION_2_4: string = 'Dimension_2_4';

export default class EntryFormAbility extends FormExtensionAbility {
  onAddForm(want: Want): formBindingData.FormBindingData {
    const dimension: string = this.resolveDimensionText(want);
    const formId: string = this.resolveFormId(want);
    hilog.info(DOMAIN, TAG, 'onAddForm, formId: %{public}s, dimension: %{public}s', formId, dimension);
    const formData: Record<string, Object> = { 'dimension': dimension };
    // preferences 为异步 API，onAddForm 需同步返回：先下发 dimension，
    // 随后异步注册 formId 并补发按钮数据（btnList）。
    if (formId.length > 0) {
      this.bootstrapCardData(formId, dimension);
    }
    return formBindingData.createFormBindingData(formData);
  }

  onRemoveForm(formId: string): void {
    hilog.info(DOMAIN, TAG, 'onRemoveForm, formId: %{public}s', formId);
    CardFuncConfigStore.removeForm(this.context, formId).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'removeForm failed, formId: %{public}s, code: %{public}d, message: %{public}s',
        formId, error.code, error.message);
    });
  }

  onUpdateForm(formId: string): void {
    hilog.info(DOMAIN, TAG, 'onUpdateForm, formId: %{public}s', formId);
    const context = this.context;
    CardFuncConfigStore.listForms(context).then((registry: Record<string, string>) => {
      const dimension: string | undefined = registry[formId];
      if (dimension === undefined) {
        hilog.warn(DOMAIN, TAG, 'onUpdateForm: form not registered, skip, formId: %{public}s', formId);
        return;
      }
      return CardFuncConfigStore.loadConfig(context).then((ids: number[]) => {
        const buttons: CardButton[] = CardFuncConfigStore.buildButtons(ids, dimension);
        const formData: Record<string, Object> = { 'btnList': buttons };
        return formProvider.updateForm(formId, formBindingData.createFormBindingData(formData));
      });
    }).catch((error: BusinessError) => {
      hilog.error(DOMAIN, TAG, 'onUpdateForm failed, formId: %{public}s, code: %{public}d, message: %{public}s',
        formId, error.code, error.message);
    });
  }

  private bootstrapCardData(formId: string, dimension: string): void {
    const context = this.context;
    CardFuncConfigStore.registerForm(context, formId, dimension)
      .then((): Promise<number[]> => CardFuncConfigStore.loadConfig(context))
      .then((ids: number[]): Promise<void> => {
        const buttons: CardButton[] = CardFuncConfigStore.buildButtons(ids, dimension);
        const formData: Record<string, Object> = { 'dimension': dimension, 'btnList': buttons };
        return formProvider.updateForm(formId, formBindingData.createFormBindingData(formData));
      })
      .then((): void => {
        hilog.info(DOMAIN, TAG, 'bootstrapCardData done, formId: %{public}s', formId);
      })
      .catch((error: BusinessError) => {
        hilog.error(DOMAIN, TAG, 'bootstrapCardData failed, formId: %{public}s, code: %{public}d, message: %{public}s',
          formId, error.code, error.message);
      });
  }

  private resolveFormId(want: Want): string {
    const wantParams: Record<string, Object> | undefined = want.parameters;
    if (wantParams === undefined) {
      return '';
    }
    const rawFormId: Object | undefined = wantParams[formInfo.FormParam.IDENTITY_KEY];
    if (rawFormId === undefined) {
      return '';
    }
    return String(rawFormId);
  }

  private resolveDimensionText(want: Want): string {
    const wantParams: Record<string, Object> | undefined = want.parameters;
    if (wantParams === undefined) {
      return DIMENSION_2_2;
    }
    const rawDimension: Object | undefined = wantParams[formInfo.FormParam.DIMENSION_KEY];
    if (rawDimension === undefined) {
      return DIMENSION_2_2;
    }
    const dimensionValue: number = Number(rawDimension);
    if (Number.isNaN(dimensionValue)) {
      return DIMENSION_2_2;
    }
    if (dimensionValue === formInfo.FormDimension.Dimension_1_2) {
      return DIMENSION_1_2;
    }
    if (dimensionValue === formInfo.FormDimension.Dimension_2_4) {
      return DIMENSION_2_4;
    }
    return DIMENSION_2_2;
  }
}
