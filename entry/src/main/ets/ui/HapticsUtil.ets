import { vibrator } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';

export function tickHaptic(): void {
  try {
    vibrator.startVibration({
      type: 'preset',
      effectId: 'haptic.clock.timer',
      count: 1
    }, {
      usage: 'touch'
    }).catch((error: BusinessError) => {
    });
  } catch (error) {
  }
}

export function successHaptic(): void {
  try {
    vibrator.startVibration({
      type: 'preset',
      effectId: 'haptic.notice.success',
      count: 1
    }, {
      usage: 'touch'
    }).catch((error: BusinessError) => {
    });
  } catch (error) {
  }
}
