import { AppColors, PaperConstants, StorageKeys } from '../common/Constants';
import { formatPaperTitle, PaperRouteParam } from '../model/Paper';
import { WordBookItemData } from '../model/WordBookItem';
import { WrongQuestionItem } from '../model/StudyModels';
import { StudyService } from '../service/StudyService';
import { WordBookService } from '../service/WordBookService';
import { PaperViewModel } from '../viewmodel/PaperViewModel';

interface PlanWord {
  word: string;
  translation: string;
  level: number;
}

interface PlanPaper {
  year: number;
  month: number;
  volume: number;
  title: string;
  reason: string;
}

/**
 * 今日复习清单（本地“智能助手”页）：不调用任何外部接口，
 * 依据错题本、生词掌握度与未完成试卷，拼装当天的复习建议与清单。
 */
@Component
export struct ReviewPlanPage {
  pageStack: NavPathStack = new NavPathStack();
  @StorageLink(StorageKeys.STUDY_VERSION) @Watch('reload') studyVersion: number = 0;
  @StorageLink(StorageKeys.WORD_BOOK_VERSION) @Watch('reload') bookVersion: number = 0;
  @State dateText: string = '';
  @State wrongs: WrongQuestionItem[] = [];
  @State totalWrong: number = 0;
  @State words: PlanWord[] = [];
  @State totalWeakWords: number = 0;
  @State recommends: PlanPaper[] = [];
  @State pendingPapers: number = 0;

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    const now: Date = new Date();
    this.dateText = `${now.getFullYear()} 年 ${now.getMonth() + 1} 月 ${now.getDate()} 日`;

    const allWrong: WrongQuestionItem[] = StudyService.getWrongList();
    this.totalWrong = allWrong.length;
    this.wrongs = allWrong.slice(0, 5);

    const weak: PlanWord[] = [];
    WordBookService.getWords().forEach((item: WordBookItemData) => {
      const level: number = StudyService.getWordLevel(item.word);
      if (level < 2) {
        weak.push({ word: item.word, translation: item.translation, level: level });
      }
    });
    // 生疏优先，同掌握度保持按添加时间倒序
    weak.sort((a: PlanWord, b: PlanWord) => a.level - b.level);
    this.totalWeakWords = weak.length;
    this.words = weak.slice(0, 6);

    const pending: PlanPaper[] = [];
    PaperConstants.YEARS.forEach((year: number) => {
      PaperConstants.MONTHS.forEach((month: number) => {
        if (!PaperViewModel.isMonthValid(year, month)) {
          return;
        }
        PaperConstants.VOLUMES.forEach((volume: number) => {
          const entry = StudyService.getProgress(year, month, volume);
          if (entry.submitted) {
            return;
          }
          let reason: string = '尚未开始';
          if (entry.visited) {
            reason = entry.answered > 0 ? `练习中 · 已答 ${entry.answered} 题` : '已打开未练习';
          }
          pending.push({
            year: year,
            month: month,
            volume: volume,
            title: formatPaperTitle(year, month, volume),
            reason: reason
          });
        });
      });
    });
    this.pendingPapers = pending.length;
    this.recommends = pending.slice(0, 2);
  }

  private tipText(): string {
    if (this.totalWrong > 0) {
      return '先弄懂错题：对照讲评回看原文与译文，再重新练习一次。';
    }
    if (this.totalWeakWords > 0) {
      return '错题已清空，接着把“生疏 / 模糊”的单词再过一遍。';
    }
    return '错题和生词都已处理完，挑一套试卷开始模拟练习吧。';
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

  private briefText(translation: string): string {
    if (translation.length === 0) {
      return '暂无释义';
    }
    const parts: string[] = translation.split(';');
    return parts[0].replace(':', '. ');
  }

  private openWrong(item: WrongQuestionItem): void {
    const param: PaperRouteParam = {
      year: item.year,
      month: item.month,
      volume: item.volume,
      tab: item.module === '听力' ? 1 : 2
    };
    this.pageStack.pushPath({ name: 'PaperDetail', param: param });
  }

  private openWordBook(): void {
    this.pageStack.pushPath({ name: 'WordBook' });
  }

  private openPaper(paper: PlanPaper): void {
    const param: PaperRouteParam = {
      year: paper.year,
      month: paper.month,
      volume: paper.volume,
      practice: true
    };
    this.pageStack.pushPath({ name: 'PaperDetail', param: param });
  }

  @Builder
  topBar(): void {
    Row() {
      Text('‹')
        .fontSize(32)
        .fontColor(AppColors.TEXT_MAIN)
        .width(40)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.pageStack.pop();
        })
      Text('今日复习清单')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
      Blank()
      Text('本地智能助手')
        .fontSize(11)
        .fontColor(AppColors.PRIMARY)
        .backgroundColor(AppColors.TAG_BG)
        .borderRadius(4)
        .padding({ left: 6, right: 6, top: 2, bottom: 2 })
        .margin({ right: 8 })
    }
    .width('100%')
    .height(56)
    .padding({ left: 4, right: 8 })
    .backgroundColor(AppColors.CARD_BG)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  summaryCard(): void {
    Column() {
      Row() {
        Text(this.dateText)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
        Blank()
        Text('离线生成 · 不联网')
          .fontSize(11)
          .fontColor(AppColors.TEXT_LIGHT)
      }
      .width('100%')

      Row() {
        Column() {
          Text(`${this.totalWrong}`)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.ANSWER_RED)
          Text('待复习错题')
            .fontSize(11)
            .fontColor(AppColors.TEXT_GRAY)
            .margin({ top: 4 })
        }
        .layoutWeight(1)

        Column() {
          Text(`${this.totalWeakWords}`)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.WARN)
          Text('待巩固生词')
            .fontSize(11)
            .fontColor(AppColors.TEXT_GRAY)
            .margin({ top: 4 })
        }
        .layoutWeight(1)

        Column() {
          Text(`${this.pendingPapers}`)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.PRIMARY)
          Text('未完成试卷')
            .fontSize(11)
            .fontColor(AppColors.TEXT_GRAY)
            .margin({ top: 4 })
        }
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 14 })

      Text(this.tipText())
        .fontSize(13)
        .fontColor(AppColors.TEXT_SECOND)
        .lineHeight(20)
        .width('100%')
        .padding(10)
        .backgroundColor('#F6F8FC')
        .borderRadius(8)
        .margin({ top: 14 })
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColors.CARD_BG)
    .borderRadius(12)
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  sectionTitle(title: string, extra: string, extraTap: () => void): void {
    Row() {
      Text(title)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
      Blank()
      Text(extra)
        .fontSize(12)
        .fontColor(AppColors.PRIMARY)
        .padding({ top: 4, bottom: 4, left: 6 })
        .onClick(() => {
          extraTap();
        })
    }
    .width('100%')
    .padding({ left: 4, right: 4, top: 6, bottom: 2 })
    .alignItems(VerticalAlign.Center)
  }

  build() {
    NavDestination() {
      Column() {
        this.topBar()
        Scroll() {
          Column({ space: 10 }) {
            this.summaryCard()

            this.sectionTitle('一、错题回顾', this.totalWrong > 0 ? `查看全部错题 ›` : '', () => {
              this.pageStack.pushPath({ name: 'WrongBook' });
            })
            if (this.wrongs.length === 0) {
              Text('暂无错题。练习模式交卷后，答错的题目会出现在这里。')
                .fontSize(13)
                .fontColor(AppColors.TEXT_GRAY)
                .width('100%')
                .padding(14)
                .backgroundColor(AppColors.CARD_BG)
                .borderRadius(12)
            } else {
              Column() {
                ForEach(this.wrongs, (item: WrongQuestionItem, index: number) => {
                  Row() {
                    Text(`${index + 1}`)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(Color.White)
                      .width(22)
                      .height(22)
                      .textAlign(TextAlign.Center)
                      .backgroundColor(AppColors.PRIMARY)
                      .borderRadius(11)
                    Column() {
                      Text(`${item.paperTitle} · 第 ${item.number} 题`)
                        .fontSize(14)
                        .fontColor(AppColors.TEXT_MAIN)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(`${item.module} · ${item.sectionTitle} · 你选 ${item.selected.length > 0 ? item.selected : '未答'}，正确 ${item.answer}`)
                        .fontSize(12)
                        .fontColor(AppColors.TEXT_GRAY)
                        .margin({ top: 3 })
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)
                    .margin({ left: 10 })
                    Text('›')
                      .fontSize(18)
                      .fontColor(AppColors.TEXT_LIGHT)
                      .margin({ left: 6 })
                  }
                  .width('100%')
                  .padding({ top: 10, bottom: 10 })
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.openWrong(item);
                  })
                }, (item: WrongQuestionItem, index: number) => `${item.paperKey}-${item.number}-${index}`)
                if (this.totalWrong > this.wrongs.length) {
                  Text(`还有 ${this.totalWrong - this.wrongs.length} 道错题，可前往“我的 → 错题本”查看全部`)
                    .fontSize(12)
                    .fontColor(AppColors.TEXT_LIGHT)
                    .width('100%')
                    .padding({ top: 6, bottom: 4 })
                }
              }
              .width('100%')
              .padding({ left: 14, right: 14 })
              .backgroundColor(AppColors.CARD_BG)
              .borderRadius(12)
              .alignItems(HorizontalAlign.Start)
            }

            this.sectionTitle('二、生词巩固', '去生词本标记掌握度 ›', () => {
              this.openWordBook();
            })
            if (this.words.length === 0) {
              Text(this.totalWeakWords === 0 && WordBookService.getCount() > 0
                ? '生词本中的单词都已标记为“掌握”，太棒了！'
                : '生词本暂无需要巩固的单词，阅读时点单词收藏即可加入。')
                .fontSize(13)
                .fontColor(AppColors.TEXT_GRAY)
                .width('100%')
                .padding(14)
                .backgroundColor(AppColors.CARD_BG)
                .borderRadius(12)
            } else {
              Column() {
                ForEach(this.words, (item: PlanWord) => {
                  Row() {
                    Column() {
                      Text(item.word)
                        .fontSize(15)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(AppColors.TEXT_MAIN)
                      Text(this.briefText(item.translation))
                        .fontSize(12)
                        .fontColor(AppColors.TEXT_SECOND)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .margin({ top: 3 })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)
                    Text(this.levelName(item.level))
                      .fontSize(11)
                      .fontColor(this.levelColor(item.level))
                      .backgroundColor('#F4F5F7')
                      .borderRadius(4)
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  }
                  .width('100%')
                  .padding({ top: 10, bottom: 10 })
                  .alignItems(VerticalAlign.Center)
                }, (item: PlanWord) => `${item.word}-${item.level}`)
                if (this.totalWeakWords > this.words.length) {
                  Text(`还有 ${this.totalWeakWords - this.words.length} 个待巩固生词`)
                    .fontSize(12)
                    .fontColor(AppColors.TEXT_LIGHT)
                    .width('100%')
                    .padding({ top: 6, bottom: 4 })
                }
              }
              .width('100%')
              .padding({ left: 14, right: 14 })
              .backgroundColor(AppColors.CARD_BG)
              .borderRadius(12)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.openWordBook();
              })
            }

            this.sectionTitle('三、推荐练习', '进入后自动开启练习模式', () => {
            })
            if (this.recommends.length === 0) {
              Text('15 套真题已全部完成交卷，可以重做错题或回顾试卷。')
                .fontSize(13)
                .fontColor(AppColors.TEXT_GRAY)
                .width('100%')
                .padding(14)
                .backgroundColor(AppColors.CARD_BG)
                .borderRadius(12)
            } else {
              ForEach(this.recommends, (paper: PlanPaper) => {
                Row() {
                  Text('✍️')
                    .fontSize(18)
                    .margin({ right: 10 })
                  Column() {
                    Text(paper.title)
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(AppColors.TEXT_MAIN)
                    Text(paper.reason)
                      .fontSize(12)
                      .fontColor(AppColors.TEXT_GRAY)
                      .margin({ top: 3 })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)
                  Text('开始练习 ›')
                    .fontSize(13)
                    .fontColor(AppColors.PRIMARY)
                }
                .width('100%')
                .padding(14)
                .backgroundColor(AppColors.CARD_BG)
                .borderRadius(12)
                .alignItems(VerticalAlign.Center)
                .onClick(() => {
                  this.openPaper(paper);
                })
              }, (paper: PlanPaper) => `${paper.year}-${paper.month}-${paper.volume}`)
            }
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 12, bottom: 30 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.PAGE_BG)
    }
    .hideTitleBar(true)
    .backgroundColor(AppColors.PAGE_BG)
  }
}