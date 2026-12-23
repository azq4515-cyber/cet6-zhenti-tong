/** 词典词条（ECDICT 精简版） */
export interface DictEntry {
  word: string;
  phonetic: string;
  translation: string;
  synonyms: string[];
}