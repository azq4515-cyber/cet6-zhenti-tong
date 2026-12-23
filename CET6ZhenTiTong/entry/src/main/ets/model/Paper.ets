/**
 * 试卷数据结构定义，与 rawfile/papers/{year}-{mm}-{volume}.json 一一对应。
 */
export interface OptionItem {
  label: string;
  text: string;
  textZh?: string;
}

export interface Passage {
  title?: string;
  text: string;
  textZh?: string;
}

export interface Question {
  number: number;
  stem: string;
  stemZh?: string;
  options: OptionItem[];
  answer: string;
}

export interface WritingData {
  direction: string;
  directionZh?: string;
  topic: string;
  topicZh?: string;
  sample: string;
  sampleZh?: string;
  sampleSource?: string;
}

export interface ListeningSection {
  type: string;
  title: string;
  direction?: string;
  directionZh?: string;
  passages: Passage[];
  questions: Question[];
}

export interface ListeningData {
  audioUrl: string;
  sections: ListeningSection[];
}

export interface ReadingSection {
  type: string;
  title: string;
  direction: string;
  directionZh?: string;
  passageTitle?: string;
  wordBank?: OptionItem[];
  passages: Passage[];
  questions: Question[];
}

export interface ReadingData {
  sections: ReadingSection[];
}

export interface TranslationData {
  direction: string;
  directionZh?: string;
  source: string;
  target: string;
  targetZh?: string;
}

export interface Paper {
  year: number;
  month: number;
  volume: number;
  writing: WritingData;
  listening: ListeningData;
  reading: ReadingData;
  translation: TranslationData;
}

/** 跳转到试卷详情页时传递的路由参数 */
export interface PaperRouteParam {
  year: number;
  month: number;
  volume: number;
  /** 可选：打开后定位到的模块页签（0 写作 / 1 听力 / 2 阅读 / 3 翻译） */
  tab?: number;
  /** 可选：打开后直接进入练习模式 */
  practice?: boolean;
}

export function createEmptyPaper(): Paper {
  return {
    year: 2024,
    month: 6,
    volume: 1,
    writing: { direction: '', topic: '', sample: '' },
    listening: { audioUrl: '', sections: [] },
    reading: { sections: [] },
    translation: { direction: '', source: '', target: '' }
  };
}

/** 试卷名称，例如 “2025 年 12 月 · 卷一” */
export function formatPaperTitle(year: number, month: number, volume: number): string {
  const volumeName: string = volume === 1 ? '卷一' : (volume === 2 ? '卷二' : '卷三');
  return `${year} 年 ${month} 月 · ${volumeName}`;
}

/** 试卷文件名，例如 2025-12-1 */
export function formatPaperFile(year: number, month: number, volume: number): string {
  const mm: string = month < 10 ? '0' + month.toString() : month.toString();
  return `${year}-${mm}-${volume}`;
}