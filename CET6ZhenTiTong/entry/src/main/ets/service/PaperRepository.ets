import { util } from '@kit.ArkTS';
import { Paper, createEmptyPaper, formatPaperFile } from '../model/Paper';

/**
 * 试卷数据仓库：从 rawfile/papers 目录加载 JSON 数据。
 */
class PaperRepositoryImpl {
  private cache: Map<string, Paper> = new Map();

  loadPaper(year: number, month: number, volume: number): Paper {
    const key: string = formatPaperFile(year, month, volume);
    const cached: Paper | undefined = this.cache.get(key);
    if (cached !== undefined) {
      return cached;
    }
    try {
      const bytes: Uint8Array = getContext().resourceManager.getRawFileContentSync(`papers/${key}.json`);
      const text: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
      const paper: Paper = JSON.parse(text) as Paper;
      paper.year = year;
      paper.month = month;
      paper.volume = volume;
      this.cache.set(key, paper);
      return paper;
    } catch (e) {
      const empty: Paper = createEmptyPaper();
      empty.year = year;
      empty.month = month;
      empty.volume = volume;
      return empty;
    }
  }
}

export const PaperRepository: PaperRepositoryImpl = new PaperRepositoryImpl();