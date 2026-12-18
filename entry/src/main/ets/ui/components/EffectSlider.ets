import { appColor } from '../../theme/ThemeManager';

/**
 * 渐变进度条滑块：轨道从主题起始色渐变到结束色，拖点简洁无光晕。
 * 通过触摸位置直接换算数值，保持与原生 Slider 一致的连续回调。
 */
@Component
export struct EffectSlider {
  @Prop value: number = 0;
  @Prop min: number = 0;
  @Prop max: number = 32;
  @Prop step: number = 1;
  @Prop trackThickness: number = 4;
  @Prop showSteps: boolean = false;
  @Prop tipText: string = '';
  @Prop topMargin: number = 0;
  @State sliderWidth: number = 0;
  onValueChange: (value: number, mode: SliderChangeMode) => void = () => {};
  onDragChange: (dragging: boolean) => void = () => {};

  private readonly thumbSize: number = 16;
  private readonly barHeight: number = 44;

  private ratio(): number {
    const span: number = this.max - this.min;
    if (span <= 0) {
      return 0;
    }
    let r: number = (this.value - this.min) / span;
    if (r < 0) {
      r = 0;
    } else if (r > 1) {
      r = 1;
    }
    return r;
  }

  private usableWidth(): number {
    return Math.max(0, this.sliderWidth - this.thumbSize);
  }

  private knobOffset(): number {
    return this.usableWidth() * this.ratio();
  }

  private tickList(): number[] {
    const result: number[] = [];
    if (!this.showSteps || this.step <= 0) {
      return result;
    }
    const count: number = Math.round((this.max - this.min) / this.step);
    if (count <= 0 || count > 24) {
      return result;
    }
    for (let i = 0; i <= count; i++) {
      result.push(i);
    }
    return result;
  }

  private tickX(index: number): number {
    const count: number = Math.round((this.max - this.min) / this.step);
    if (count <= 0) {
      return 0;
    }
    return this.thumbSize / 2 + this.usableWidth() * (index / count) - 1.5;
  }


  private mixColor(a: string, b: string, t: number): string {
    const pa: string = a.startsWith('#') ? a.substring(1) : a;
    const pb: string = b.startsWith('#') ? b.substring(1) : b;
    if (pa.length < 6 || pb.length < 6) {
      return a;
    }
    const ra: number = parseInt(pa.substring(0, 2), 16);
    const ga: number = parseInt(pa.substring(2, 4), 16);
    const ba: number = parseInt(pa.substring(4, 6), 16);
    const rb: number = parseInt(pb.substring(0, 2), 16);
    const gb: number = parseInt(pb.substring(2, 4), 16);
    const bb: number = parseInt(pb.substring(4, 6), 16);
    const r: number = Math.round(ra + (rb - ra) * t);
    const g: number = Math.round(ga + (gb - ga) * t);
    const bl: number = Math.round(ba + (bb - ba) * t);
    const toHex = (v: number): string => {
      const h: string = Math.max(0, Math.min(255, v)).toString(16).toUpperCase();
      return h.length === 1 ? '0' + h : h;
    };
    return '#' + toHex(r) + toHex(g) + toHex(bl);
  }

  private thumbColor(): string {
    return this.mixColor(appColor('slider_start_color'), appColor('slider_end_color'), this.ratio());
  }

  private applyTouch(x: number, mode: SliderChangeMode): void {
    const usable: number = this.usableWidth();
    if (usable <= 0) {
      return;
    }
    const local: number = Math.max(0, Math.min(usable, x - this.thumbSize / 2));
    const raw: number = this.min + (local / usable) * (this.max - this.min);
    let next: number = this.step > 0 ? this.min + Math.round((raw - this.min) / this.step) * this.step : raw;
    if (next < this.min) {
      next = this.min;
    } else if (next > this.max) {
      next = this.max;
    }
    if (next !== this.value || mode === SliderChangeMode.Begin) {
      this.onValueChange(next, mode);
    }
  }

  build() {
    Stack({ alignContent: Alignment.Start }) {
      Row()
        .width(this.usableWidth())
        .height(this.trackThickness)
        .borderRadius(this.trackThickness / 2)
        .backgroundColor(appColor('slider_track_color'))
        .position({ x: this.thumbSize / 2, y: (this.barHeight - this.trackThickness) / 2 })
        .hitTestBehavior(HitTestMode.None)

      Row()
        .width(this.usableWidth() * this.ratio())
        .height(this.trackThickness)
        .borderRadius(this.trackThickness / 2)
        .linearGradient({
          angle: 90,
          colors: [[appColor('slider_start_color'), 0], [appColor('slider_end_color'), 1]]
        })
        .position({ x: this.thumbSize / 2, y: (this.barHeight - this.trackThickness) / 2 })
        .hitTestBehavior(HitTestMode.None)

      ForEach(this.tickList(), (index: number) => {
        Row()
          .width(3)
          .height(3)
          .borderRadius(1.5)
          .backgroundColor(appColor('primary_color'))
          .opacity(0.45)
          .position({ x: this.tickX(index), y: this.barHeight / 2 - 1.5 })
          .hitTestBehavior(HitTestMode.None)
      }, (index: number) => index.toString())

      Circle({ width: this.thumbSize, height: this.thumbSize })
        .fill(this.thumbColor())
        .position({ x: this.knobOffset(), y: (this.barHeight - this.thumbSize) / 2 })
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .height(this.barHeight)
    .margin({ top: this.topMargin })
    .hitTestBehavior(HitTestMode.Block)
    .onAreaChange((oldValue: Area, newValue: Area) => {
      this.sliderWidth = Number.parseFloat(newValue.width.toString());
    })
    .onTouch((event: TouchEvent) => {
      if (event.touches.length === 0) {
        return;
      }
      const x: number = event.touches[0].x;
      if (event.type === TouchType.Down) {
        this.onDragChange(true);
        this.applyTouch(x, SliderChangeMode.Begin);
      } else if (event.type === TouchType.Move) {
        this.applyTouch(x, SliderChangeMode.Moving);
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.onValueChange(this.value, SliderChangeMode.End);
        this.onDragChange(false);
      }
    })
  }
}
