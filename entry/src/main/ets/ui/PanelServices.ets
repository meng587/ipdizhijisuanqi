export class PanelServices {
  // 由 Index 实现
  showFuncPage: (targetPage: number) => void = () => {};
  closeFuncPage: () => void = () => {};
  triggerBurst: (tapX: number, tapY: number) => void = () => {};
  handleScrollOffset: (yOffset: number) => void = () => {};
  showTabBar: () => void = () => {};

  // 由目标面板在 aboutToAppear 中实现（跨面板跳转）
  openScanWith: (host: string) => void = () => {};
  openTelnetWith: (host: string, port: string, autoConnect: boolean) => void = () => {};
  openPingWith: (host: string, port: string, autoStart: boolean) => void = () => {};
  openWolAddWith: (host: string, mac: string) => void = () => {};
  openMacLookupWith: (mac: string) => void = () => {};

  private readonly cancelHandlers: Map<number, () => void> = new Map();
  private readonly openHandlers: Map<number, () => void> = new Map();
  private readonly backHandlers: Map<number, () => boolean> = new Map();

  setCancelHandler(page: number, handler: () => void): void {
    this.cancelHandlers.set(page, handler);
  }

  cancelPanelTask(page: number): void {
    const handler: (() => void) | undefined = this.cancelHandlers.get(page);
    if (handler !== undefined) {
      handler();
    }
  }

  cancelAll(): void {
    this.cancelHandlers.forEach((handler: () => void) => {
      handler();
    });
  }

  setOpenHandler(page: number, handler: () => void): void {
    this.openHandlers.set(page, handler);
  }

  notifyOpen(page: number): void {
    const handler: (() => void) | undefined = this.openHandlers.get(page);
    if (handler !== undefined) {
      handler();
    }
  }

  setBackHandler(page: number, handler: () => boolean): void {
    this.backHandlers.set(page, handler);
  }

  handlePanelBack(page: number): boolean {
    const handler: (() => boolean) | undefined = this.backHandlers.get(page);
    if (handler !== undefined) {
      return handler();
    }
    return false;
  }
}
