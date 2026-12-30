/**
 * Screen Wake Lock controller (spec §8b.3):
 * - Uses native `navigator.wakeLock.request("screen")` only (zero silent-video hacks)
 * - Re-acquires automatically on `visibilitychange` inside try/catch
 * - Cleanly reports unsupported browsers
 */
export class WakeLockController {
  private sentinel: WakeLockSentinel | null = null;
  private desired = false;
  private readonly onChange: (active: boolean) => void;

  constructor(onChange: (active: boolean) => void) {
    this.onChange = onChange;
    document.addEventListener("visibilitychange", this.handleVisibility);
  }

  public get isSupported(): boolean {
    return typeof navigator !== "undefined" && "wakeLock" in navigator;
  }

  public get isActive(): boolean {
    return this.sentinel !== null && !this.sentinel.released;
  }

  public async toggle(): Promise<"acquired" | "released" | "unsupported" | "blocked"> {
    if (!this.isSupported) return "unsupported";
    if (this.desired || this.isActive) {
      this.desired = false;
      await this.sentinel?.release().catch(() => {});
      this.sentinel = null;
      this.onChange(false);
      return "released";
    }
    this.desired = true;
    const ok = await this.acquire();
    return ok ? "acquired" : "blocked";
  }

  public async retryIfDesired(): Promise<void> {
    if (this.desired && !this.isActive && this.isSupported) {
      await this.acquire();
    }
  }

  private async acquire(): Promise<boolean> {
    try {
      this.sentinel = await navigator.wakeLock.request("screen");
      this.sentinel.addEventListener("release", () => {
        this.sentinel = null;
        this.onChange(false);
      });
      this.onChange(true);
      return true;
    } catch {
      this.onChange(false);
      return false;
    }
  }

  private readonly handleVisibility = (): void => {
    if (document.visibilityState === "visible" && this.desired && !this.isActive) {
      void this.acquire();
    }
  };

  public destroy(): void {
    document.removeEventListener("visibilitychange", this.handleVisibility);
    void this.sentinel?.release().catch(() => {});
    this.sentinel = null;
  }
}
