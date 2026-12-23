import { promptAction } from '@kit.ArkUI';
import { DictEntry } from '../model/DictEntry';
import { WordBookItemData } from '../model/WordBookItem';
import { DictService } from '../service/DictService';
import { WordBookService } from '../service/WordBookService';
import { SpeechService } from '../service/SpeechService';
import { AppColors, StorageKeys } from '../common/Constants';

/**
 * 查词弹窗内容：展示单词、音标、中文释义、近义词，支持发音与加入生词本。
 * 通过 AppStorage 读取当前查询词，由被点击单词的 bindPopup 承载。
 */
@Component
export struct WordPopup {
  @StorageLink(StorageKeys.CURRENT_QUERY_WORD) @Watch('onQueryWordChange') queryWord: string = '';
  @StorageLink(StorageKeys.CURRENT_WORD_CONTEXT) wordContext: string = '';
  @StorageLink(StorageKeys.CURRENT_WORD_SOURCE) wordSource: string = '';
  @StorageLink(StorageKeys.WORD_BOOK_VERSION) @Watch('onBookVersionChange') bookVersion: number = 0;
  @State entry: DictEntry | null = null;
  @State notFound: boolean = false;
  @State speaking: boolean = false;
  @State inBook: boolean = false;

  aboutToAppear(): void {
    this.reload();
  }

  onQueryWordChange(): void {
    this.reload();
  }

  onBookVersionChange(): void {
    this.inBook = WordBookService.contains(this.queryWord);
  }

  private reload(): void {
    const found: DictEntry | undefined = DictService.lookup(this.queryWord);
    if (found === undefined) {
      this.entry = null;
      this.notFound = true;
    } else {
      this.entry = found;
      this.notFound = false;
    }
    this.inBook = WordBookService.contains(this.queryWord);
  }

  private displayWord(): string {
    return this.entry !== null ? this.entry.word : this.queryWord;
  }

  private displayTranslation(): string {
    if (this.entry === null) {
      return '';
    }
    return this.entry.translation.split(';').join('\n');
  }

  private displaySynonyms(): string {
    if (this.entry === null || this.entry.synonyms.length === 0) {
      return '';
    }
    return this.entry.synonyms.join(', ');
  }

  private toggleBook(): void {
    if (this.queryWord.length === 0) {
      return;
    }
    if (WordBookService.contains(this.queryWord)) {
      WordBookService.removeWord(this.queryWord);
      this.inBook = false;
      promptAction.showToast({ message: '已从生词本移除', duration: 1500 });
    } else {
      const item: WordBookItemData = {
        word: this.queryWord,
        phonetic: this.entry !== null ? this.entry.phonetic : '',
        translation: this.entry !== null ? this.entry.translation : '',
        context: this.wordContext,
        source: this.wordSource,
        addedAt: Date.now()
      };
      const ok: boolean = WordBookService.addWord(item);
      if (ok) {
        this.inBook = true;
        promptAction.showToast({ message: '已加入生词本', duration: 1500 });
      }
    }
  }

  private async speak(): Promise<void> {
    if (this.speaking || this.queryWord.length === 0) {
      return;
    }
    this.speaking = true;
    const ok: boolean = await SpeechService.speak(this.queryWord);
    this.speaking = false;
    if (!ok) {
      promptAction.showToast({ message: '发音失败', duration: 1500 });
    }
  }

  build() {
    Column() {
      Row() {
        Text(this.displayWord())
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.POPUP_TEXT)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
        Text(this.inBook ? '★' : '☆')
          .fontSize(22)
          .fontColor(this.inBook ? AppColors.STAR : AppColors.POPUP_SECOND)
          .padding({ left: 8, right: 2, top: 2, bottom: 2 })
          .onClick(() => {
            this.toggleBook();
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      if (this.entry !== null && this.entry.phonetic.length > 0) {
        Text(`/${this.entry.phonetic}/`)
          .fontSize(13)
          .fontColor(AppColors.POPUP_SECOND)
          .margin({ top: 2 })
          .width('100%')
      }

      if (this.notFound) {
        Text('未收录该词')
          .fontSize(14)
          .fontColor(AppColors.POPUP_SECOND)
          .margin({ top: 12 })
          .width('100%')
      } else {
        Text(this.displayTranslation())
          .fontSize(14)
          .fontColor(AppColors.POPUP_TEXT)
          .lineHeight(21)
          .margin({ top: 10 })
          .width('100%')
        if (this.displaySynonyms().length > 0) {
          Text(`近义词：${this.displaySynonyms()}`)
            .fontSize(12)
            .fontColor(AppColors.POPUP_SECOND)
            .lineHeight(18)
            .margin({ top: 8 })
            .width('100%')
        }
      }

      Divider()
        .color('#4A4E5A')
        .margin({ top: 12, bottom: 8 })

      Row() {
        Text(this.speaking ? '朗读中…' : '🔊 朗读')
          .fontSize(14)
          .fontColor(AppColors.POPUP_TEXT)
          .padding({ top: 4, bottom: 4, left: 4, right: 12 })
          .onClick(() => {
            this.speak();
          })
        Blank()
        Text(this.inBook ? '已在生词本' : '点★收藏')
          .fontSize(12)
          .fontColor(AppColors.POPUP_SECOND)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width(280)
    .padding(16)
    .backgroundColor(AppColors.POPUP_BG)
    .borderRadius(12)
  }
}