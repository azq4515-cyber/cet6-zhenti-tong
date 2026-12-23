import { preferences } from '@kit.ArkData';
import { StorageKeys } from '../common/Constants';
import { formatPaperFile, formatPaperTitle, OptionItem } from '../model/Paper';
import {
  AnswerRecord,
  createEmptyProgress,
  PaperProgressEntry,
  WordMasteryEntry,
  WrongQuestionItem
} from '../model/StudyModels';

const KEY_PROGRESS: string = 'study_progress';
const KEY_WRONG_BOOK: string = 'wrong_book';
const KEY_WORD_MASTERY: string = 'word_mastery';
const PREFIX_ANSWERS: string = 'answers_';

/**
 * 学习数据服务：基于 Preferences 持久化收藏、学习进度、练习作答、错题本与生词掌握度。
 * 任何写操作都会递增 AppStorage 中的 STUDY_VERSION，驱动首页卡片、我的页签与复习清单刷新。
 */
class StudyServiceImpl {
  private getStore(): preferences.Preferences {
    return preferences.getPreferencesSync(getContext(), { name: StorageKeys.PREF_STORE });
  }

  private bumpVersion(): void {
    const current: number = AppStorage.get<number>(StorageKeys.STUDY_VERSION) ?? 0;
    AppStorage.setOrCreate(StorageKeys.STUDY_VERSION, current + 1);
  }

  // ==================== 学习进度与收藏 ====================

  getAllProgress(): PaperProgressEntry[] {
    try {
      const raw: string = this.getStore().getSync(KEY_PROGRESS, '[]') as string;
      return JSON.parse(raw) as PaperProgressEntry[];
    } catch (e) {
      return [];
    }
  }

  getProgress(year: number, month: number, volume: number): PaperProgressEntry {
    const key: string = formatPaperFile(year, month, volume);
    const list: PaperProgressEntry[] = this.getAllProgress();
    const found: PaperProgressEntry | undefined =
      list.find((item: PaperProgressEntry) => item.key === key);
    return found !== undefined ? found : createEmptyProgress(key);
  }

  private writeProgressList(list: PaperProgressEntry[], bump: boolean): void {
    try {
      this.getStore().putSync(KEY_PROGRESS, JSON.stringify(list));
      this.getStore().flush();
      if (bump) {
        this.bumpVersion();
      }
    } catch (e) {
      // 忽略持久化异常
    }
  }

  /** 保存单套试卷的进度（不存在则新增），并通知界面刷新 */
  saveProgress(entry: PaperProgressEntry): void {
    const list: PaperProgressEntry[] = this.getAllProgress();
    const index: number = list.findIndex((item: PaperProgressEntry) => item.key === entry.key);
    if (index >= 0) {
      list[index] = entry;
    } else {
      list.push(entry);
    }
    this.writeProgressList(list, true);
  }

  /** 进入试卷详情页时记录访问与可作答总题数 */
  markVisited(year: number, month: number, volume: number, tab: number, total: number): PaperProgressEntry {
    const entry: PaperProgressEntry = this.getProgress(year, month, volume);
    entry.visited = true;
    entry.lastTab = tab;
    entry.lastTime = Date.now();
    entry.total = total;
    this.saveProgress(entry);
    return entry;
  }

  /** 仅记录上次停留的页签（切换页签时调用，不触发版本刷新） */
  saveLastTab(year: number, month: number, volume: number, tab: number): void {
    const key: string = formatPaperFile(year, month, volume);
    const list: PaperProgressEntry[] = this.getAllProgress();
    const found: PaperProgressEntry | undefined =
      list.find((item: PaperProgressEntry) => item.key === key);
    if (found !== undefined && found.visited) {
      found.lastTab = tab;
      found.lastTime = Date.now();
      this.writeProgressList(list, false);
    }
  }

  /** 切换收藏状态，返回切换后的状态 */
  toggleFavorite(year: number, month: number, volume: number): boolean {
    const entry: PaperProgressEntry = this.getProgress(year, month, volume);
    entry.favorite = !entry.favorite;
    entry.lastTime = Date.now();
    this.saveProgress(entry);
    return entry.favorite;
  }

  // ==================== 练习作答记录 ====================

  getAnswers(paperKey: string): AnswerRecord[] {
    try {
      const raw: string = this.getStore().getSync(PREFIX_ANSWERS + paperKey, '[]') as string;
      return JSON.parse(raw) as AnswerRecord[];
    } catch (e) {
      return [];
    }
  }

  saveAnswers(paperKey: string, list: AnswerRecord[]): void {
    try {
      this.getStore().putSync(PREFIX_ANSWERS + paperKey, JSON.stringify(list));
      this.getStore().flush();
    } catch (e) {
      // 忽略持久化异常
    }
  }

  clearAnswers(paperKey: string): void {
    this.saveAnswers(paperKey, []);
  }

  // ==================== 错题本 ====================

  getWrongList(): WrongQuestionItem[] {
    try {
      const raw: string = this.getStore().getSync(KEY_WRONG_BOOK, '[]') as string;
      const list: WrongQuestionItem[] = JSON.parse(raw) as WrongQuestionItem[];
      list.sort((a: WrongQuestionItem, b: WrongQuestionItem) => b.addedAt - a.addedAt);
      return list;
    } catch (e) {
      return [];
    }
  }

  getWrongCount(): number {
    return this.getWrongList().length;
  }

  /** 用某套试卷最新一次交卷的错题替换该卷旧错题 */
  replaceWrongByPaper(paperKey: string, items: WrongQuestionItem[]): void {
    const list: WrongQuestionItem[] = this.getWrongList().filter(
      (item: WrongQuestionItem) => item.paperKey !== paperKey
    );
    items.forEach((item: WrongQuestionItem) => {
      list.push(item);
    });
    list.sort((a: WrongQuestionItem, b: WrongQuestionItem) => b.addedAt - a.addedAt);
    try {
      this.getStore().putSync(KEY_WRONG_BOOK, JSON.stringify(list));
      this.getStore().flush();
      this.bumpVersion();
    } catch (e) {
      // 忽略持久化异常
    }
  }

  removeWrong(paperKey: string, number: number): void {
    const list: WrongQuestionItem[] = this.getWrongList().filter(
      (item: WrongQuestionItem) => !(item.paperKey === paperKey && item.number === number)
    );
    try {
      this.getStore().putSync(KEY_WRONG_BOOK, JSON.stringify(list));
      this.getStore().flush();
      this.bumpVersion();
    } catch (e) {
      // 忽略持久化异常
    }
  }

  removeWrongByPaper(paperKey: string): void {
    this.replaceWrongByPaper(paperKey, []);
  }

  /** 本地“错题讲评”：用已有题干译文、选项译文与正确答案拼装讲评文本，不调用外部接口 */
  buildComment(item: WrongQuestionItem): string {
    const lines: string[] = [];
    if (item.selected.length === 0) {
      lines.push(`本题未作答，正确答案是 ${item.answer}。`);
    } else {
      lines.push(`你选择了 ${item.selected}，正确答案是 ${item.answer}。`);
    }
    const rightOpt: OptionItem | undefined =
      item.options.find((opt: OptionItem) => opt.label === item.answer);
    if (rightOpt !== undefined) {
      let line: string = `正确项 ${rightOpt.label}：${rightOpt.text}`;
      if (rightOpt.textZh !== undefined && rightOpt.textZh.length > 0) {
        line += `（${rightOpt.textZh}）`;
      }
      lines.push(line);
    }
    const selectedOpt: OptionItem | undefined =
      item.options.find((opt: OptionItem) => opt.label === item.selected);
    if (selectedOpt !== undefined && selectedOpt.textZh !== undefined && selectedOpt.textZh.length > 0) {
      lines.push(`你选的 ${selectedOpt.label} 项含义：${selectedOpt.textZh}`);
    }
    if (item.stemZh.length > 0) {
      lines.push(`题干译文：${item.stemZh}`);
    }
    lines.push(`复习建议：回到「${item.module} · ${item.sectionTitle}」对照上下文与译文，确认正确项在原文中的依据。`);
    return lines.join('\n');
  }

  // ==================== 生词掌握度 ====================

  getAllMastery(): WordMasteryEntry[] {
    try {
      const raw: string = this.getStore().getSync(KEY_WORD_MASTERY, '[]') as string;
      return JSON.parse(raw) as WordMasteryEntry[];
    } catch (e) {
      return [];
    }
  }

  /** 获取单词掌握度，未标记过的单词视为 0（生疏） */
  getWordLevel(word: string): number {
    const target: string = word.toLowerCase();
    const found: WordMasteryEntry | undefined =
      this.getAllMastery().find((item: WordMasteryEntry) => item.word === target);
    return found !== undefined ? found.level : 0;
  }

  setWordLevel(word: string, level: number): void {
    const target: string = word.toLowerCase();
    const list: WordMasteryEntry[] = this.getAllMastery();
    const found: WordMasteryEntry | undefined =
      list.find((item: WordMasteryEntry) => item.word === target);
    if (found !== undefined) {
      found.level = level;
      found.updatedAt = Date.now();
    } else {
      list.push({ word: target, level: level, updatedAt: Date.now() });
    }
    try {
      this.getStore().putSync(KEY_WORD_MASTERY, JSON.stringify(list));
      this.getStore().flush();
      this.bumpVersion();
    } catch (e) {
      // 忽略持久化异常
    }
  }
}

export const StudyService: StudyServiceImpl = new StudyServiceImpl();

/** 生成试卷默认标题的辅助方法（供其他模块按年/月/卷快速取标题） */
export function paperTitleOf(year: number, month: number, volume: number): string {
  return formatPaperTitle(year, month, volume);
}