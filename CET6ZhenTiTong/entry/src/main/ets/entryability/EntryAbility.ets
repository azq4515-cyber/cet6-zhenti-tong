import { hilog } from '@kit.PerformanceAnalysisKit';
import { UIAbility } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { StorageKeys } from '../common/Constants';

export default class EntryAbility extends UIAbility {
  onCreate(): void {
    PersistentStorage.persistProp(StorageKeys.SHOW_TRANSLATION, false);
    AppStorage.setOrCreate(StorageKeys.WORD_BOOK_VERSION, 0);
    AppStorage.setOrCreate(StorageKeys.CURRENT_WORD_KEY, '');
    AppStorage.setOrCreate(StorageKeys.CURRENT_QUERY_WORD, '');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(0x0000, 'CET6', 'Failed to load Index: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(0x0000, 'CET6', 'Index loaded');
    });
  }
}