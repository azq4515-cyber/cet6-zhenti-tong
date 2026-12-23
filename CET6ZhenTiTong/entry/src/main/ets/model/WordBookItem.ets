/** 生词本词条 */
export interface WordBookItemData {
  word: string;
  phonetic: string;
  translation: string;
  context: string;
  source: string;
  addedAt: number;
}