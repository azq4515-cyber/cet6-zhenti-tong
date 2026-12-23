import { AppColors, StorageKeys } from '../common/Constants';
import { WordPopup } from './WordPopup';

interface TextToken {
  content: string;
  isWord: boolean;
  start: number;
}

/**
 * 英文分词渲染组件：可点击查词的正文文本，支持自动换行。
 * 使用单个 Text + Span 渲染，避免长文章拆成大量独立组件导致布局卡顿。
 */
@Component
export struct WordText {
  @Prop @Watch('onTextChange') text: string = '';
  @Prop paragraphId: string = '';
  @Prop source: string = '';
  @StorageLink(StorageKeys.CURRENT_WORD_KEY) currentKey: string = '';
  @State tokens: TextToken[] = [];

  aboutToAppear(): void {
    this.tokenize();
  }

  onTextChange(): void {
    this.tokenize();
  }

  private tokenize(): void {
    const src: string = this.text;
    const re: RegExp = /[A-Za-z]+(?:['\u2019-][A-Za-z]+)*/g;
    const full: TextToken[] = [];
    let cursor: number = 0;
    let m: RegExpExecArray | null = re.exec(src);
    while (m !== null) {
      const s: number = m.index;
      if (s > cursor) {
        full.push({ content: src.substring(cursor, s), isWord: false, start: cursor });
      }
      full.push({ content: m[0], isWord: true, start: s });
      cursor = s + m[0].length;
      m = re.exec(src);
    }
    if (cursor < src.length) {
      full.push({ content: src.substring(cursor), isWord: false, start: cursor });
    }
    this.tokens = full;
  }

  private getSentence(start: number, length: number): string {
    const src: string = this.text;
    let left: number = start;
    while (left > 0) {
      const ch: string = src.charAt(left - 1);
      if (ch === '.' || ch === '!' || ch === '?' || ch === '\n') {
        break;
      }
      left--;
    }
    let right: number = start + length;
    while (right < src.length) {
      const ch: string = src.charAt(right);
      if (ch === '.' || ch === '!' || ch === '?' || ch === '\n') {
        right++;
        break;
      }
      right++;
    }
    return src.substring(left, right).trim();
  }

  private cleanWord(word: string): string {
    return word.replace(/\u2019/g, "'");
  }

  private isPopupOpen(): boolean {
    return this.currentKey.startsWith(this.paragraphId + '#') && this.paragraphId.length > 0;
  }

  private onWordClick(token: TextToken, index: number): void {
    const tokenKey: string = `${this.paragraphId}#${index}`;
    AppStorage.setOrCreate(StorageKeys.CURRENT_WORD_KEY, tokenKey);
    AppStorage.setOrCreate(StorageKeys.CURRENT_QUERY_WORD, this.cleanWord(token.content));
    AppStorage.setOrCreate(StorageKeys.CURRENT_WORD_CONTEXT, this.getSentence(token.start, token.content.length));
    AppStorage.setOrCreate(StorageKeys.CURRENT_WORD_SOURCE, this.source);
  }

  @Builder
  popupBuilder(): void {
    WordPopup();
  }

  build() {
    Text() {
      ForEach(this.tokens, (token: TextToken, index: number) => {
        if (token.isWord) {
          Span(this.cleanWord(token.content))
            .fontSize(16)
            .fontColor(this.currentKey === `${this.paragraphId}#${index}` ? AppColors.PRIMARY : AppColors.TEXT_MAIN)
            .fontWeight(this.currentKey === `${this.paragraphId}#${index}` ? FontWeight.Bold : FontWeight.Normal)
            .onClick(() => {
              this.onWordClick(token, index);
            })
        } else {
          Span(token.content)
            .fontSize(16)
            .fontColor(AppColors.TEXT_MAIN)
        }
      }, (token: TextToken, index: number) => `${this.paragraphId}#${index}#${token.content}`)
    }
    .fontSize(16)
    .fontColor(AppColors.TEXT_MAIN)
    .lineHeight(26)
    .width('100%')
    .bindPopup(this.isPopupOpen(), {
      builder: this.popupBuilder,
      placement: Placement.Bottom,
      popupColor: AppColors.POPUP_BG,
      enableArrow: true,
      onStateChange: (e: PopupStateChangeParam) => {
        if (!e.isVisible) {
          const current: string = AppStorage.get<string>(StorageKeys.CURRENT_WORD_KEY) ?? '';
          if (current.startsWith(this.paragraphId + '#')) {
            AppStorage.setOrCreate(StorageKeys.CURRENT_WORD_KEY, '');
          }
        }
      }
    })
  }
}