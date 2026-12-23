import { preferences } from '@kit.ArkData';
import { WordBookItemData } from '../model/WordBookItem';
import { StorageKeys } from '../common/Constants';

/**
 * 生词本服务：基于 Preferences 持久化，按添加时间倒序排列。同一单词只保留一条。
 */
class WordBookServiceImpl {
  private getStore(): preferences.Preferences {
    return preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
  }

  private bumpVersion(): void {
    const current: number = AppStorage.get<number>(StorageKeys.WORD_BOOK_VERSION) ?? 0;
    AppStorage.setOrCreate(StorageKeys.WORD_BOOK_VERSION, current + 1);
  }

  getWords(): WordBookItemData[] {
    try {
      const raw: string = this.getStore().getSync('word_book', '[]') as string;
      const list: WordBookItemData[] = JSON.parse(raw) as WordBookItemData[];
      list.sort((a: WordBookItemData, b: WordBookItemData) => b.addedAt - a.addedAt);
      return list;
    } catch (e) {
      return [];
    }
  }

  getCount(): number {
    return this.getWords().length;
  }

  contains(word: string): boolean {
    const target: string = word.toLowerCase();
    return this.getWords().some((item: WordBookItemData) => item.word.toLowerCase() === target);
  }

  addWord(item: WordBookItemData): boolean {
    const list: WordBookItemData[] = this.getWords();
    const target: string = item.word.toLowerCase();
    if (list.some((w: WordBookItemData) => w.word.toLowerCase() === target)) {
      return false;
    }
    list.unshift(item);
    try {
      this.getStore().putSync('word_book', JSON.stringify(list));
      this.getStore().flush();
      this.bumpVersion();
      return true;
    } catch (e) {
      return false;
    }
  }

  removeWord(word: string): void {
    const target: string = word.toLowerCase();
    const list: WordBookItemData[] = this.getWords().filter((item: WordBookItemData) => item.word.toLowerCase() !== target);
    try {
      this.getStore().putSync('word_book', JSON.stringify(list));
      this.getStore().flush();
      this.bumpVersion();
    } catch (e) {
      // 忽略持久化异常
    }
  }
}

export const WordBookService: WordBookServiceImpl = new WordBookServiceImpl();