/** 全局主题色与存储键 */
export class AppColors {
  static readonly PRIMARY: string = '#2F6BFF';
  static readonly PAGE_BG: string = '#F5F6F8';
  static readonly CARD_BG: string = '#FFFFFF';
  static readonly TEXT_MAIN: string = '#1A1A1A';
  static readonly TEXT_SECOND: string = '#555555';
  static readonly TEXT_GRAY: string = '#888888';
  static readonly TEXT_LIGHT: string = '#9AA1A9';
  static readonly DIVIDER: string = '#E8EAED';
  static readonly HIGHLIGHT: string = '#FFE58F';
  static readonly TAG_BG: string = '#EAF0FF';
  static readonly ANSWER_RED: string = '#E5484D';
  static readonly POPUP_BG: string = '#2C2F3A';
  static readonly POPUP_TEXT: string = '#FFFFFF';
  static readonly POPUP_SECOND: string = '#C9CDD4';
  static readonly STAR: string = '#F5A623';
  static readonly SCROLL_BAR: string = '#88AAB4C3';
  static readonly SUCCESS: string = '#2BA471';
  static readonly WARN: string = '#F5A623';
}

export class StorageKeys {
  static readonly SHOW_TRANSLATION: string = 'showTranslation';
  static readonly CURRENT_WORD_KEY: string = 'currentWordKey';
  static readonly CURRENT_QUERY_WORD: string = 'currentQueryWord';
  static readonly CURRENT_WORD_CONTEXT: string = 'currentWordContext';
  static readonly CURRENT_WORD_SOURCE: string = 'currentWordSource';
  static readonly WORD_BOOK_VERSION: string = 'wordBookVersion';
  static readonly CITY_NAME: string = 'cityName';
  static readonly PREF_STORE: string = 'cet6_store';
  static readonly STUDY_VERSION: string = 'studyVersion';
}

export class ExamConstants {
  /** 练习模式模拟考试总时长：130 分钟（秒） */
  static readonly TOTAL_SECONDS: number = 130 * 60;
  /** 听力片段循环时长：30 秒（毫秒） */
  static readonly LOOP_DURATION_MS: number = 30000;
}

export class PaperConstants {
  static readonly YEARS: number[] = [2026, 2025, 2024];
  static readonly MONTHS: number[] = [6, 12];
  static readonly VOLUMES: number[] = [1, 2, 3];
  static readonly PAPER_TOTAL: number = 15;
}