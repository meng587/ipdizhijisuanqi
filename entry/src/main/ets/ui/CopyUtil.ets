import { pasteboard, BusinessError } from '@kit.BasicServicesKit';
import { successHaptic } from './HapticsUtil';

export class CopyFeedback {
  onCopied: (rowId: string) => void = () => {};
  triggerBurst: (tapX: number, tapY: number) => void = () => {};
}

export function performCopy(ui: UIContext, feedback: CopyFeedback, rowId: string, text: string,
  tapX: number, tapY: number): void {
  const pasteData: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
  pasteboard.getSystemPasteboard().setData(pasteData)
    .then(() => {
      ui.getPromptAction().showToast({ message: '已复制', duration: 1200, bottom: '45%' });
      successHaptic();
      feedback.onCopied(rowId);
      if (tapX >= 0 && tapY >= 0) {
        feedback.triggerBurst(tapX, tapY);
      }
    })
    .catch((error: BusinessError) => {
      ui.getPromptAction().showToast({ message: '复制失败', duration: 1200, bottom: '45%' });
    });
}
