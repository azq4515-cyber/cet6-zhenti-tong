import { preferences } from '@kit.ArkData';
import { PaperConstants, StorageKeys } from '../common/Constants';

/**
 * 首页试卷选择 ViewModel：保存年/月/卷选择到 Preferences，并管理可选月份。
 */
class PaperViewModelImpl {
  selectedYear: number = 2026;
  selectedMonth: number = 6;
  selectedVolume: number = 1;
  private loaded: boolean = false;

  init(): void {
    if (this.loaded) {
      return;
    }
    this.loaded = true;
    try {
      const store: preferences.Preferences =
        preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
      const year: number = store.getSync('sel_year', 2026) as number;
      const month: number = store.getSync('sel_month', 6) as number;
      const volume: number = store.getSync('sel_volume', 1) as number;
      if (PaperConstants.YEARS.indexOf(year) >= 0) {
        this.selectedYear = year;
      }
      if (this.isMonthValid(year, month)) {
        this.selectedMonth = month;
      } else {
        this.selectedMonth = 6;
      }
      if (volume >= 1 && volume <= 3) {
        this.selectedVolume = volume;
      }
    } catch (e) {
      // 使用默认值
    }
  }

  isMonthValid(year: number, month: number): boolean {
    if (PaperConstants.MONTHS.indexOf(month) < 0) {
      return false;
    }
    // 当前时间 2026 年 12 月，2026 年 12 月真题尚未发布
    if (year === 2026 && month === 12) {
      return false;
    }
    return true;
  }

  select(year: number, month: number, volume: number): void {
    this.selectedYear = year;
    if (this.isMonthValid(year, month)) {
      this.selectedMonth = month;
    } else {
      this.selectedMonth = 6;
    }
    this.selectedVolume = volume;
    try {
      const store: preferences.Preferences =
        preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
      store.putSync('sel_year', this.selectedYear);
      store.putSync('sel_month', this.selectedMonth);
      store.putSync('sel_volume', this.selectedVolume);
      store.flush();
    } catch (e) {
      // 忽略持久化异常
    }
  }
}

export const PaperViewModel: PaperViewModelImpl = new PaperViewModelImpl();