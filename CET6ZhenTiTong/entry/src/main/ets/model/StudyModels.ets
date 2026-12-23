import { OptionItem } from './Paper';

/** 单套试卷的学习进度与收藏状态 */
export interface PaperProgressEntry {
  key: string;
  favorite: boolean;
  visited: boolean;
  lastTab: number;
  lastTime: number;
  answered: number;
  total: number;
  correct: number;
  submitted: boolean;
  timeSpent: number;
}

/** 练习模式下的一道题的作答记录 */
export interface AnswerRecord {
  number: number;
  selected: string;
}

/** 错题本条目：保存题目快照，离线即可展示题干、选项与本地讲评 */
export interface WrongQuestionItem {
  paperKey: string;
  paperTitle: string;
  year: number;
  month: number;
  volume: number;
  number: number;
  module: string;
  sectionTitle: string;
  stem: string;
  stemZh: string;
  options: OptionItem[];
  answer: string;
  selected: string;
  addedAt: number;
}

/** 生词掌握度：level 0 生疏 / 1 模糊 / 2 掌握 */
export interface WordMasteryEntry {
  word: string;
  level: number;
  updatedAt: number;
}

/** 默认空进度 */
export function createEmptyProgress(key: string): PaperProgressEntry {
  return {
    key: key,
    favorite: false,
    visited: false,
    lastTab: 0,
    lastTime: 0,
    answered: 0,
    total: 0,
    correct: 0,
    submitted: false,
    timeSpent: 0
  };
}