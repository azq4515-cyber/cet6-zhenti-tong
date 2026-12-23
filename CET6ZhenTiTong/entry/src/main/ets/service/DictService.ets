import { util } from '@kit.ArkTS';
import { DictEntry } from '../model/DictEntry';

/**
 * 离线词典服务：按首字母分片加载 ECDICT 精简词库（rawfile/dict/a-z.json）。
 */
class DictServiceImpl {
  private shardCache: Map<string, Map<string, DictEntry>> = new Map();
  private lastShard: string = '';
  private lastMap: Map<string, DictEntry> | null = null;

  private getShard(letter: string): Map<string, DictEntry> {
    const cached: Map<string, DictEntry> | undefined = this.shardCache.get(letter);
    if (cached !== undefined) {
      return cached;
    }
    const map: Map<string, DictEntry> = new Map();
    try {
      const bytes: Uint8Array = getContext().resourceManager.getRawFileContentSync(`dict/${letter}.json`);
      const text: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
      const arr: DictEntry[] = JSON.parse(text) as DictEntry[];
      arr.forEach((item: DictEntry) => {
        map.set(item.word, item);
      });
    } catch (e) {
      // 分片不存在时返回空表
    }
    this.shardCache.set(letter, map);
    return map;
  }

  private candidateWords(raw: string): string[] {
    const word: string = raw.toLowerCase().replace(/[^a-z'-]/g, '');
    const result: string[] = [];
    const push = (w: string): void => {
      if (w.length >= 2 && result.indexOf(w) < 0) {
        result.push(w);
      }
    };
    push(word);
    if (word.endsWith("'s")) {
      push(word.substring(0, word.length - 2));
    }
    if (word.endsWith('ies') && word.length > 4) {
      push(word.substring(0, word.length - 3) + 'y');
    }
    if (word.endsWith('ied') && word.length > 4) {
      push(word.substring(0, word.length - 3) + 'y');
    }
    if (word.endsWith('es') && word.length > 3) {
      push(word.substring(0, word.length - 2));
      push(word.substring(0, word.length - 1));
    }
    if (word.endsWith('s') && word.length > 2) {
      push(word.substring(0, word.length - 1));
    }
    if (word.endsWith('ed') && word.length > 3) {
      const base: string = word.substring(0, word.length - 2);
      push(base);
      push(base + 'e');
      if (base.length > 2 && base.charAt(base.length - 1) === base.charAt(base.length - 2)) {
        push(base.substring(0, base.length - 1));
      }
    }
    if (word.endsWith('ing') && word.length > 4) {
      const base: string = word.substring(0, word.length - 3);
      push(base);
      push(base + 'e');
      if (base.length > 2 && base.charAt(base.length - 1) === base.charAt(base.length - 2)) {
        push(base.substring(0, base.length - 1));
      }
    }
    if (word.endsWith('er') && word.length > 3) {
      const base: string = word.substring(0, word.length - 2);
      push(base);
      push(base + 'e');
    }
    if (word.endsWith('est') && word.length > 4) {
      const base: string = word.substring(0, word.length - 3);
      push(base);
      push(base + 'e');
    }
    if (word.endsWith('ly') && word.length > 3) {
      push(word.substring(0, word.length - 2));
    }
    return result;
  }

  lookup(rawWord: string): DictEntry | undefined {
    const candidates: string[] = this.candidateWords(rawWord);
    if (candidates.length === 0) {
      return undefined;
    }
    for (let i = 0; i < candidates.length; i++) {
      const word: string = candidates[i];
      const first: string = word.charAt(0);
      if (first < 'a' || first > 'z') {
        continue;
      }
      const map: Map<string, DictEntry> = this.getShard(first);
      const entry: DictEntry | undefined = map.get(word);
      if (entry !== undefined) {
        return entry;
      }
    }
    return undefined;
  }
}

export const DictService: DictServiceImpl = new DictServiceImpl();