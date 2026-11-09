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

let storage = new LocalStorage();

const DIMENSION_1_2: string = 'Dimension_1_2';
const DIMENSION_2_4: string = 'Dimension_2_4';
const CARD_HOME_TARGET: number = -1;

/**
 * 卡片按钮数据（formBindingData 下发的 btnList 数组元素形状，
 * 与 model/CardFuncConfigStore.ets 的 CardButton 保持一致）。
 */
interface CardButtonItem {
  label: string;
  func: number;
}

/**
 * btnList 缺失时的防御默认值：与 1.6.0 版 2x2 卡片默认 4 按钮一致，避免空白卡。
 */
const DEFAULT_BTN_LIST: CardButtonItem[] = [
  { label: 'IP 计算', func: -1 },
  { label: '子网划分', func: 1 },
  { label: 'Ping 测试', func: 5 },
  { label: 'MAC 查询', func: 9 }
];

@Entry(storage)
@Component
struct QuickEntryCard {
  @LocalStorageProp('dimension') dimension: string = 'Dimension_2_2';
  @LocalStorageProp('btnList') btnList: CardButtonItem[] = DEFAULT_BTN_LIST;

  launchFunc(target: number): void {
    postCardAction(this, {
      'action': 'router',
      'abilityName': 'EntryAbility',
      'params': { 'funcPage': target }
    });
  }

  @Builder
  CardGridButton(label: string, target: number) {
    Button(label, { type: ButtonType.Normal, stateEffect: true })
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.primary_soft_color'))
      .fontColor($r('app.color.primary_color'))
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .borderRadius(10)
      .padding({ left: 2, right: 2 })
      .onClick(() => {
        this.launchFunc(target);
      })
  }

  @Builder
  CardHeader(iconSize: number) {
    Row({ space: 6 }) {
      Image($r('app.media.startIcon'))
        .width(iconSize)
        .height(iconSize)
        .borderRadius(6)
      Text($r('app.string.app_name'))
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.text_primary_color'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  build() {
    if (this.dimension === DIMENSION_1_2) {
      // 1x2：图标 + 应用名，整卡可点，直达主页（不消费 btnList）
      Column() {
        Row({ space: 8 }) {
          Image($r('app.media.startIcon'))
            .width(28)
            .height(28)
            .borderRadius(7)
          Text($r('app.string.app_name'))
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.text_primary_color'))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        .height('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .padding(12)
      .onClick(() => {
        this.launchFunc(CARD_HOME_TARGET);
      })
    } else if (this.dimension === DIMENSION_2_4) {
      // 2x4：头部 + Flex 宫格渲染 btnList（3 列 x 2 行，最多 6 个，未满留白）
      Column() {
        this.CardHeader(22)
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.btnList, (item: CardButtonItem) => {
            Column() {
              this.CardGridButton(item.label, item.func)
            }
            .width('33.3%')
            .height('50%')
            .padding(3)
          }, (item: CardButtonItem) => `card_btn_${item.func}`)
        }
        .layoutWeight(1)
        .width('100%')
        .margin({ top: 8 })
      }
      .width('100%')
      .height('100%')
      .padding(12)
    } else {
      // 2x2：头部 + Flex 宫格渲染 btnList（2 列 x 2 行，最多 4 个，未满留白）
      Column() {
        this.CardHeader(24)
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.btnList, (item: CardButtonItem) => {
            Column() {
              this.CardGridButton(item.label, item.func)
            }
            .width('50%')
            .height('50%')
            .padding(3)
          }, (item: CardButtonItem) => `card_btn_${item.func}`)
        }
        .layoutWeight(1)
        .width('100%')
        .margin({ top: 8 })
      }
      .width('100%')
      .height('100%')
      .padding(12)
    }
  }
}
