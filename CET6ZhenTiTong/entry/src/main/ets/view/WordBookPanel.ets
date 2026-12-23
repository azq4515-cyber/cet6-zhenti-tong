import { promptAction } from '@kit.ArkUI';
import { AppColors, StorageKeys } from '../common/Constants';
import { WordBookItemData } from '../model/WordBookItem';
import { StudyService } from '../service/StudyService';
import { WordBookService } from '../service/WordBookService';

interface WordRow {
  item: WordBookItemData;
  level: number;
}

/**
 * 生词本内容组件：空态提示、单词列表、掌握度标记（生疏 / 模糊 / 掌握）与删除操作；
 * 支持按添加时间或按掌握度排序（生疏优先），供“生词本”页签与独立生词本页面复用。
 */
@Component
export struct WordBookPanel {
  @StorageLink(StorageKeys.WORD_BOOK_VERSION) @Watch('onBookVersionChange') bookVersion: number = 0;
  @StorageLink(StorageKeys.STUDY_VERSION) @Watch('onStudyVersionChange') studyVersion: number = 0;
  @State items: WordRow[] = [];
  @State sortByMastery: boolean = false;
  private levels: number[] = [0, 1, 2];

  aboutToAppear(): void {
    this.loadWords();
  }

  onBookVersionChange(): void {
    this.loadWords();
  }

  onStudyVersionChange(): void {
    this.loadWords();
  }

  private loadWords(): void {
    const words: WordBookItemData[] = WordBookService.getWords();
    const rows: WordRow[] = [];
    words.forEach((word: WordBookItemData) => {
      rows.push({ item: word, level: StudyService.getWordLevel(word.word) });
    });
    if (this.sortByMastery) {
      rows.sort((a: WordRow, b: WordRow) => a.level - b.level);
    }
    this.items = rows;
  }

  private briefText(translation: string): string {
    if (translation.length === 0) {
      return '暂无释义';
    }
    const parts: string[] = translation.split(';');
    const first: string = parts[0].replace(':', '. ');
    if (parts.length > 1) {
      return first + '；' + parts[1].replace(':', '. ');
    }
    return first;
  }

  private levelName(level: number): string {
    if (level === 0) {
      return '生疏';
    }
    if (level === 1) {
      return '模糊';
    }
    return '掌握';
  }

  private levelColor(level: number): string {
    if (level === 0) {
      return AppColors.ANSWER_RED;
    }
    if (level === 1) {
      return AppColors.WARN;
    }
    return AppColors.SUCCESS;
  }

  private setLevel(word: string, level: number): void {
    StudyService.setWordLevel(word, level);
    this.loadWords();
    promptAction.showToast({ message: `已标记为“${this.levelName(level)}”`, duration: 1200 });
  }

  private deleteWord(word: string): void {
    WordBookService.removeWord(word);
    this.loadWords();
    promptAction.showToast({ message: '已从生词本移除', duration: 1500 });
  }

  private switchSort(byMastery: boolean): void {
    if (this.sortByMastery === byMastery) {
      return;
    }
    this.sortByMastery = byMastery;
    this.loadWords();
  }

  build() {
    Column() {
      if (this.items.length === 0) {
        Column() {
          Text('📖')
            .fontSize(56)
            .fontColor(AppColors.TEXT_LIGHT)
          Text('生词本还没有单词')
            .fontSize(16)
            .fontColor(AppColors.TEXT_SECOND)
            .margin({ top: 16 })
          Text('阅读时点击单词，点 ★ 即可收藏')
            .fontSize(13)
            .fontColor(AppColors.TEXT_GRAY)
            .margin({ top: 8 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        Row() {
          Text(`共 ${this.items.length} 个单词`)
            .fontSize(12)
            .fontColor(AppColors.TEXT_GRAY)
          Blank()
          Text('按时间')
            .fontSize(12)
            .fontColor(this.sortByMastery ? AppColors.TEXT_SECOND : AppColors.PRIMARY)
            .fontWeight(this.sortByMastery ? FontWeight.Normal : FontWeight.Bold)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor(this.sortByMastery ? '#00000000' : AppColors.TAG_BG)
            .borderRadius(10)
            .onClick(() => {
              this.switchSort(false);
            })
          Text('按掌握度')
            .fontSize(12)
            .fontColor(this.sortByMastery ? AppColors.PRIMARY : AppColors.TEXT_SECOND)
            .fontWeight(this.sortByMastery ? FontWeight.Bold : FontWeight.Normal)
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor(this.sortByMastery ? AppColors.TAG_BG : '#00000000')
            .borderRadius(10)
            .margin({ left: 4 })
            .onClick(() => {
              this.switchSort(true);
            })
        }
        .width('100%')
        .padding({ left: 20, right: 16, top: 6, bottom: 2 })
        .alignItems(VerticalAlign.Center)

        List({ space: 10 }) {
          ForEach(this.items, (row: WordRow) => {
            ListItem() {
              Row() {
                Column() {
                  Row() {
                    Text(row.item.word)
                      .fontSize(17)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(AppColors.TEXT_MAIN)
                    if (row.item.phonetic.length > 0) {
                      Text(` /${row.item.phonetic}/`)
                        .fontSize(12)
                        .fontColor(AppColors.TEXT_GRAY)
                    }
                  }
                  .alignItems(VerticalAlign.Center)
                  Text(this.briefText(row.item.translation))
                    .fontSize(13)
                    .fontColor(AppColors.TEXT_SECOND)
                    .maxLines(2)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .margin({ top: 4 })

                  Row({ space: 6 }) {
                    ForEach(this.levels, (level: number) => {
                      Text(this.levelName(level))
                        .fontSize(11)
                        .fontColor(row.level === level ? Color.White : this.levelColor(level))
                        .backgroundColor(row.level === level ? this.levelColor(level) : '#F1F3F6')
                        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                        .borderRadius(9)
                        .onClick(() => {
                          this.setLevel(row.item.word, level);
                        })
                    }, (level: number) => `${level}`)
                    Text('掌握度')
                      .fontSize(10)
                      .fontColor(AppColors.TEXT_LIGHT)
                      .margin({ left: 2 })
                  }
                  .margin({ top: 8 })
                  .alignItems(VerticalAlign.Center)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text('删除')
                  .fontSize(13)
                  .fontColor(AppColors.ANSWER_RED)
                  .padding({ left: 12, right: 4, top: 8, bottom: 8 })
                  .onClick(() => {
                    this.deleteWord(row.item.word);
                  })
              }
              .width('100%')
              .padding(14)
              .backgroundColor(AppColors.CARD_BG)
              .borderRadius(12)
              .alignItems(VerticalAlign.Center)
            }
          }, (row: WordRow) => `${row.item.word}-${row.item.addedAt}-${row.level}`)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, top: 8, bottom: 24 })
        .scrollBar(BarState.On)
        .scrollBarColor(AppColors.SCROLL_BAR)
        .scrollBarWidth(6)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
  }
}