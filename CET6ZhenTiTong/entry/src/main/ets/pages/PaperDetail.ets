import { promptAction } from '@kit.ArkUI';
import { AppColors, ExamConstants, StorageKeys } from '../common/Constants';
import {
  createEmptyPaper,
  formatPaperFile,
  formatPaperTitle,
  ListeningSection,
  OptionItem,
  Paper,
  PaperRouteParam,
  Passage,
  Question,
  ReadingSection
} from '../model/Paper';
import { AnswerRecord, PaperProgressEntry, WrongQuestionItem } from '../model/StudyModels';
import { PaperRepository } from '../service/PaperRepository';
import { StudyService } from '../service/StudyService';
import { AudioPlayerController } from '../view/AudioPlayer';
import { WritingView } from '../view/module/WritingView';
import { ListeningView } from '../view/module/ListeningView';
import { ReadingView } from '../view/module/ReadingView';
import { TranslationView } from '../view/module/TranslationView';

/** 可作答题目（有选项的听力题与仔细阅读题）及其所属模块信息 */
interface GradableInfo {
  question: Question;
  module: string;
  sectionTitle: string;
}

/** 关键词检索的文本块 */
interface SearchBlock {
  tab: number;
  module: string;
  text: string;
}

/** 关键词检索命中的一条结果 */
interface SearchHit {
  tab: number;
  module: string;
  before: string;
  match: string;
  after: string;
}

/**
 * 试卷详情页：顶部栏（返回、标题、收藏、译文开关、查找、生词本）、
 * 阅读/练习模式切换栏（练习模式含 130 分钟模拟考试倒计时与交卷）、
 * 四个模块 Tab、回到顶部悬浮按钮、真题内关键词查找浮层。
 */
@Component
export struct PaperDetailPage {
  route: PaperRouteParam = { year: 2026, month: 6, volume: 1 };
  pageStack: NavPathStack = new NavPathStack();
  @StorageLink(StorageKeys.SHOW_TRANSLATION) showTranslation: boolean = false;
  @State paper: Paper = createEmptyPaper();
  @State currentTab: number = 0;
  @State showBackTop: boolean = false;
  @State scrollRatio: number = 0;
  @State contentHeight: number = 0;
  @State viewHeight: number = 500;
  @State favorite: boolean = false;
  @State practiceMode: boolean = false;
  @State submitted: boolean = false;
  @State answerList: string[] = [];
  @State correctCount: number = 0;
  @State totalGradable: number = 0;
  @State answeredCount: number = 0;
  @State remainSeconds: number = ExamConstants.TOTAL_SECONDS;
  @State showSearch: boolean = false;
  @State searchKeyword: string = '';
  @State searchHits: SearchHit[] = [];
  private paperKey: string = '';
  private sourceKey: string = '';
  private gradableInfos: GradableInfo[] = [];
  private timerId: number = -1;
  private viewportHeight: number = 600;
  private offsets: number[] = [0, 0, 0, 0];
  private contentHeights: number[] = [0, 0, 0, 0];
  private viewHeights: number[] = [500, 500, 500, 500];
  private tabRatios: number[] = [0, 0, 0, 0];
  private dragStartRatio: number = 0;
  private audioController: AudioPlayerController = new AudioPlayerController();
  private tabsController: TabsController = new TabsController();
  private scroller0: Scroller = new Scroller();
  private scroller1: Scroller = new Scroller();
  private scroller2: Scroller = new Scroller();
  private scroller3: Scroller = new Scroller();

  aboutToAppear(): void {
    this.paper = PaperRepository.loadPaper(this.route.year, this.route.month, this.route.volume);
    this.paperKey = formatPaperFile(this.route.year, this.route.month, this.route.volume);
    this.sourceKey = this.paperKey;
    this.collectGradable();
    this.totalGradable = this.gradableInfos.length;

    const entry: PaperProgressEntry = StudyService.getProgress(this.route.year, this.route.month, this.route.volume);
    this.favorite = entry.favorite;
    this.restoreAnswers(entry);

    // 选择初始页签：优先路由参数，其次上次停留页签
    if (this.route.tab !== undefined && this.route.tab >= 0 && this.route.tab <= 3) {
      this.currentTab = this.route.tab;
    } else if (entry.visited && entry.lastTab >= 0 && entry.lastTab <= 3) {
      this.currentTab = entry.lastTab;
    }

    this.remainSeconds = Math.max(0, ExamConstants.TOTAL_SECONDS - (entry.timeSpent > 0 ? entry.timeSpent : 0));
    if (this.route.practice === true) {
      this.practiceMode = true;
    }

    StudyService.markVisited(this.route.year, this.route.month, this.route.volume, this.currentTab, this.totalGradable);
    if (this.practiceMode && !this.submitted) {
      this.startTimer();
    }
  }

  aboutToDisappear(): void {
    this.stopTimer();
    this.persistState();
    this.audioController.stopAndRelease();
    AppStorage.setOrCreate(StorageKeys.CURRENT_WORD_KEY, '');
  }

  // ==================== 练习模式与计时 ====================

  /** 收集可作答题目：听力全部选择题（1–25）与阅读仔细阅读（46–55） */
  private collectGradable(): void {
    this.gradableInfos = [];
    this.paper.listening.sections.forEach((section: ListeningSection) => {
      section.questions.forEach((question: Question) => {
        if (question.options.length > 0) {
          this.gradableInfos.push({
            question: question,
            module: '听力',
            sectionTitle: section.title
          });
        }
      });
    });
    this.paper.reading.sections.forEach((section: ReadingSection) => {
      section.questions.forEach((question: Question) => {
        if (question.options.length > 0) {
          this.gradableInfos.push({
            question: question,
            module: '阅读',
            sectionTitle: `${section.title} 仔细阅读`
          });
        }
      });
    });
  }

  private restoreAnswers(entry: PaperProgressEntry): void {
    const arr: string[] = [];
    for (let i = 0; i < 60; i++) {
      arr.push('');
    }
    const saved: AnswerRecord[] = StudyService.getAnswers(this.paperKey);
    saved.forEach((record: AnswerRecord) => {
      if (record.number >= 0 && record.number < 60) {
        arr[record.number] = record.selected;
      }
    });
    this.answerList = arr;
    this.submitted = entry.submitted;
    this.recalcAnswered();
    if (this.submitted) {
      this.correctCount = this.countCorrect();
    }
  }

  private answerAt(number: number): string {
    if (number < 0 || number >= this.answerList.length) {
      return '';
    }
    return this.answerList[number];
  }

  private recalcAnswered(): void {
    let count: number = 0;
    this.gradableInfos.forEach((info: GradableInfo) => {
      if (this.answerAt(info.question.number).length > 0) {
        count++;
      }
    });
    this.answeredCount = count;
  }

  private countCorrect(): number {
    let count: number = 0;
    this.gradableInfos.forEach((info: GradableInfo) => {
      if (this.answerAt(info.question.number) === info.question.answer) {
        count++;
      }
    });
    return count;
  }

  private persistState(): void {
    if (this.paperKey.length === 0 || this.route.year <= 0) {
      return;
    }
    const records: AnswerRecord[] = [];
    this.gradableInfos.forEach((info: GradableInfo) => {
      const selected: string = this.answerAt(info.question.number);
      if (selected.length > 0) {
        records.push({ number: info.question.number, selected: selected });
      }
    });
    StudyService.saveAnswers(this.paperKey, records);
    const entry: PaperProgressEntry = StudyService.getProgress(this.route.year, this.route.month, this.route.volume);
    entry.visited = true;
    entry.lastTab = this.currentTab;
    entry.lastTime = Date.now();
    entry.total = this.totalGradable;
    entry.answered = this.answeredCount;
    entry.submitted = this.submitted;
    entry.correct = this.submitted ? this.correctCount : 0;
    entry.timeSpent = Math.max(0, ExamConstants.TOTAL_SECONDS - this.remainSeconds);
    StudyService.saveProgress(entry);
  }

  private selectAnswer(number: number, label: string): void {
    if (!this.practiceMode || this.submitted) {
      return;
    }
    if (number < 0 || number >= this.answerList.length) {
      return;
    }
    const next: string[] = this.answerList.slice();
    next[number] = label;
    this.answerList = next;
    this.recalcAnswered();
    this.persistState();
  }

  private setPracticeMode(on: boolean): void {
    if (on === this.practiceMode) {
      return;
    }
    this.practiceMode = on;
    if (on) {
      if (!this.submitted) {
        this.startTimer();
      }
      promptAction.showToast({ message: '练习模式：点选选项作答，完成后点击“交卷”', duration: 2000 });
    } else {
      this.stopTimer();
    }
  }

  private startTimer(): void {
    this.stopTimer();
    this.timerId = setInterval(() => {
      if (!this.practiceMode || this.submitted) {
        return;
      }
      if (this.remainSeconds <= 1) {
        this.remainSeconds = 0;
        this.submitPractice(true);
      } else {
        this.remainSeconds = this.remainSeconds - 1;
      }
    }, 1000);
  }

  private stopTimer(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private formatExamTime(seconds: number): string {
    const total: number = Math.max(0, Math.floor(seconds));
    const min: number = Math.floor(total / 60);
    const sec: number = total % 60;
    const ss: string = sec < 10 ? '0' + sec.toString() : sec.toString();
    return `${min}:${ss}`;
  }

  private submitLabel(): string {
    if (this.answeredCount > 0) {
      return `交卷(${this.answeredCount})`;
    }
    return '交卷';
  }

  private submitPractice(auto: boolean): void {
    if (this.submitted) {
      return;
    }
    this.stopTimer();
    let correct: number = 0;
    let answered: number = 0;
    const now: number = Date.now();
    const wrongs: WrongQuestionItem[] = [];
    this.gradableInfos.forEach((info: GradableInfo) => {
      const question: Question = info.question;
      const selected: string = this.answerAt(question.number);
      if (selected.length > 0) {
        answered++;
      }
      if (selected === question.answer) {
        correct++;
      } else {
        const options: OptionItem[] = [];
        question.options.forEach((opt: OptionItem) => {
          const copied: OptionItem = { label: opt.label, text: opt.text };
          if (opt.textZh !== undefined) {
            copied.textZh = opt.textZh;
          }
          options.push(copied);
        });
        const wrong: WrongQuestionItem = {
          paperKey: this.paperKey,
          paperTitle: formatPaperTitle(this.route.year, this.route.month, this.route.volume),
          year: this.route.year,
          month: this.route.month,
          volume: this.route.volume,
          number: question.number,
          module: info.module,
          sectionTitle: info.sectionTitle,
          stem: question.stem,
          stemZh: question.stemZh ?? '',
          options: options,
          answer: question.answer,
          selected: selected,
          addedAt: now
        };
        wrongs.push(wrong);
      }
    });
    this.answeredCount = answered;
    this.correctCount = correct;
    this.submitted = true;
    StudyService.replaceWrongByPaper(this.paperKey, wrongs);
    this.persistState();
    const message: string = auto
      ? `考试时间到，已自动交卷：答对 ${correct}/${this.totalGradable} 题`
      : `交卷完成：答对 ${correct}/${this.totalGradable} 题，错题已收入错题本`;
    promptAction.showToast({ message: message, duration: 2500 });
  }

  private resetPractice(): void {
    this.stopTimer();
    this.submitted = false;
    this.correctCount = 0;
    this.answeredCount = 0;
    const arr: string[] = [];
    for (let i = 0; i < 60; i++) {
      arr.push('');
    }
    this.answerList = arr;
    this.remainSeconds = ExamConstants.TOTAL_SECONDS;
    StudyService.removeWrongByPaper(this.paperKey);
    this.persistState();
    if (this.practiceMode) {
      this.startTimer();
    }
    promptAction.showToast({ message: '已重置，可重新作答', duration: 1500 });
  }

  private toggleFavorite(): void {
    this.favorite = StudyService.toggleFavorite(this.route.year, this.route.month, this.route.volume);
    promptAction.showToast({ message: this.favorite ? '已收藏该试卷' : '已取消收藏', duration: 1200 });
  }

  // ==================== 真题内关键词查找 ====================

  private pushBlock(blocks: SearchBlock[], tab: number, module: string, text: string): void {
    if (text !== undefined && text !== null && text.length > 0) {
      blocks.push({ tab: tab, module: module, text: text });
    }
  }

  private collectSearchBlocks(): SearchBlock[] {
    const blocks: SearchBlock[] = [];
    const writing = this.paper.writing;
    this.pushBlock(blocks, 0, '写作', writing.direction);
    this.pushBlock(blocks, 0, '写作', writing.directionZh ?? '');
    this.pushBlock(blocks, 0, '写作', writing.topic);
    this.pushBlock(blocks, 0, '写作', writing.topicZh ?? '');
    this.pushBlock(blocks, 0, '写作', writing.sample);
    this.pushBlock(blocks, 0, '写作', writing.sampleZh ?? '');

    this.paper.listening.sections.forEach((section: ListeningSection) => {
      this.pushBlock(blocks, 1, '听力', section.title);
      this.pushBlock(blocks, 1, '听力', section.direction ?? '');
      this.pushBlock(blocks, 1, '听力', section.directionZh ?? '');
      section.passages.forEach((passage: Passage) => {
        this.pushBlock(blocks, 1, '听力', passage.title ?? '');
        this.pushBlock(blocks, 1, '听力', passage.text);
        this.pushBlock(blocks, 1, '听力', passage.textZh ?? '');
      });
      section.questions.forEach((question: Question) => {
        this.pushBlock(blocks, 1, '听力', question.stem);
        this.pushBlock(blocks, 1, '听力', question.stemZh ?? '');
        question.options.forEach((opt: OptionItem) => {
          this.pushBlock(blocks, 1, '听力', opt.text);
          this.pushBlock(blocks, 1, '听力', opt.textZh ?? '');
        });
      });
    });

    this.paper.reading.sections.forEach((section: ReadingSection) => {
      this.pushBlock(blocks, 2, '阅读', section.title);
      this.pushBlock(blocks, 2, '阅读', section.direction);
      this.pushBlock(blocks, 2, '阅读', section.directionZh ?? '');
      this.pushBlock(blocks, 2, '阅读', section.passageTitle ?? '');
      if (section.wordBank !== undefined) {
        section.wordBank.forEach((word: OptionItem) => {
          this.pushBlock(blocks, 2, '阅读', word.text);
          this.pushBlock(blocks, 2, '阅读', word.textZh ?? '');
        });
      }
      section.passages.forEach((passage: Passage) => {
        this.pushBlock(blocks, 2, '阅读', passage.title ?? '');
        this.pushBlock(blocks, 2, '阅读', passage.text);
        this.pushBlock(blocks, 2, '阅读', passage.textZh ?? '');
      });
      section.questions.forEach((question: Question) => {
        this.pushBlock(blocks, 2, '阅读', question.stem);
        this.pushBlock(blocks, 2, '阅读', question.stemZh ?? '');
        question.options.forEach((opt: OptionItem) => {
          this.pushBlock(blocks, 2, '阅读', opt.text);
          this.pushBlock(blocks, 2, '阅读', opt.textZh ?? '');
        });
      });
    });

    const trans = this.paper.translation;
    this.pushBlock(blocks, 3, '翻译', trans.direction);
    this.pushBlock(blocks, 3, '翻译', trans.directionZh ?? '');
    this.pushBlock(blocks, 3, '翻译', trans.source);
    this.pushBlock(blocks, 3, '翻译', trans.target);
    return blocks;
  }

  private runSearch(keyword: string): void {
    const kw: string = keyword.trim();
    if (kw.length === 0) {
      this.searchHits = [];
      return;
    }
    const kwLower: string = kw.toLowerCase();
    const blocks: SearchBlock[] = this.collectSearchBlocks();
    const hits: SearchHit[] = [];
    const maxHits: number = 60;
    for (let i = 0; i < blocks.length && hits.length < maxHits; i++) {
      const block: SearchBlock = blocks[i];
      const lower: string = block.text.toLowerCase();
      let from: number = 0;
      let perBlock: number = 0;
      while (hits.length < maxHits && perBlock < 3) {
        const idx: number = lower.indexOf(kwLower, from);
        if (idx < 0) {
          break;
        }
        const startBefore: number = Math.max(0, idx - 22);
        const before: string = (startBefore > 0 ? '…' : '') + block.text.substring(startBefore, idx);
        const match: string = block.text.substring(idx, idx + kw.length);
        const endAfter: number = Math.min(block.text.length, idx + kw.length + 36);
        const after: string = block.text.substring(idx + kw.length, endAfter) +
          (endAfter < block.text.length ? '…' : '');
        hits.push({ tab: block.tab, module: block.module, before: before, match: match, after: after });
        from = idx + kw.length;
        perBlock++;
      }
    }
    this.searchHits = hits;
  }

  private openSearch(): void {
    this.searchKeyword = '';
    this.searchHits = [];
    this.showSearch = true;
  }

  private closeSearch(): void {
    this.showSearch = false;
    this.searchKeyword = '';
    this.searchHits = [];
  }

  private searchSummary(): string {
    if (this.searchKeyword.trim().length === 0) {
      return '输入关键词，实时查找本套真题的写作、听力、阅读、翻译内容';
    }
    if (this.searchHits.length >= 60) {
      return `匹配较多，当前显示前 ${this.searchHits.length} 处，可输入更长的关键词缩小范围`;
    }
    return `共找到 ${this.searchHits.length} 处匹配，点击结果可切换到对应页签`;
  }

  // ==================== 滚动与回顶 ====================

  private scrollerFor(index: number): Scroller {
    if (index === 1) {
      return this.scroller1;
    }
    if (index === 2) {
      return this.scroller2;
    }
    if (index === 3) {
      return this.scroller3;
    }
    return this.scroller0;
  }

  private onTabScroll(index: number): void {
    const offset: number = this.scrollerFor(index).currentOffset().yOffset;
    this.offsets[index] = offset;
    const max: number = Math.max(1, this.contentHeights[index] - this.viewHeights[index]);
    const ratio: number = Math.max(0, Math.min(1, offset / max));
    this.tabRatios[index] = ratio;
    if (index === this.currentTab) {
      this.scrollRatio = ratio;
      this.showBackTop = offset > this.viewportHeight;
    }
  }

  private refreshBackTop(): void {
    const offset: number = this.offsets[this.currentTab];
    this.showBackTop = offset > this.viewportHeight;
    this.contentHeight = this.contentHeights[this.currentTab];
    this.viewHeight = this.viewHeights[this.currentTab];
    this.scrollRatio = this.tabRatios[this.currentTab];
  }

  private backToTop(): void {
    this.offsets[this.currentTab] = 0;
    this.tabRatios[this.currentTab] = 0;
    this.scrollRatio = 0;
    this.showBackTop = false;
    this.scrollerFor(this.currentTab).scrollEdge(Edge.Top);
  }

  private onContentArea(index: number, height: number): void {
    if (height > 0 && Math.abs(height - this.contentHeights[index]) > 1) {
      this.contentHeights[index] = height;
      if (index === this.currentTab) {
        this.contentHeight = height;
      }
    }
  }

  private onViewArea(index: number, height: number): void {
    if (height > 50 && Math.abs(height - this.viewHeights[index]) > 1) {
      this.viewHeights[index] = height;
      if (index === this.currentTab) {
        this.viewHeight = height;
      }
    }
  }

  private detailThumbHeight(): number {
    const trackH: number = Math.max(100, this.viewHeight - 12);
    if (this.contentHeight <= this.viewHeight) {
      return trackH;
    }
    const visibleRatio: number = this.viewHeight / Math.max(1, this.contentHeight);
    return Math.min(trackH, Math.max(40, trackH * visibleRatio));
  }

  private detailThumbTop(): number {
    const travel: number = Math.max(1, this.viewHeight - 12 - this.detailThumbHeight());
    return 6 + this.scrollRatio * travel;
  }

  @Builder
  detailScrollBar(index: number): void {
    if (index === this.currentTab && this.contentHeight > this.viewHeight + 1) {
      Stack({ alignContent: Alignment.Top }) {
        Row()
          .width(10)
          .height('100%')
          .backgroundColor('#00000008')
          .borderRadius(5)
        Row()
          .width(10)
          .height(this.detailThumbHeight())
          .backgroundColor(AppColors.PRIMARY)
          .opacity(0.75)
          .borderRadius(5)
          .margin({ top: this.detailThumbTop() })
          .gesture(
            PanGesture({ direction: PanDirection.Vertical })
              .onActionStart(() => {
                this.dragStartRatio = this.scrollRatio;
              })
              .onActionUpdate((event: GestureEvent) => {
                const travel: number = Math.max(1, this.viewHeight - 12 - this.detailThumbHeight());
                let ratio: number = this.dragStartRatio + event.offsetY / travel;
                ratio = Math.max(0, Math.min(1, ratio));
                this.scrollRatio = ratio;
                this.tabRatios[index] = ratio;
                const max: number = Math.max(1, this.contentHeight - this.viewHeight);
                this.scrollerFor(index).scrollTo({ xOffset: 0, yOffset: ratio * max });
                this.offsets[index] = ratio * max;
              })
          )
      }
      .width(16)
      .height('100%')
      .margin({ right: 2 })
    }
  }

  @Builder
  tabBarItem(title: string, index: number): void {
    Column() {
      Text(title)
        .fontSize(15)
        .fontWeight(this.currentTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.currentTab === index ? AppColors.PRIMARY : AppColors.TEXT_SECOND)
      Divider()
        .strokeWidth(2)
        .color(AppColors.PRIMARY)
        .width(24)
        .opacity(this.currentTab === index ? 1 : 0)
        .margin({ top: 6 })
    }
    .height(44)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  topBar(): void {
    Row() {
      Text('‹')
        .fontSize(32)
        .fontColor(AppColors.TEXT_MAIN)
        .width(34)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.pageStack.pop();
        })
      Text(formatPaperTitle(this.route.year, this.route.month, this.route.volume))
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .layoutWeight(1)
        .margin({ left: 2 })
      Text(this.favorite ? '★' : '☆')
        .fontSize(21)
        .fontColor(this.favorite ? AppColors.STAR : AppColors.TEXT_LIGHT)
        .width(30)
        .height(44)
        .textAlign(TextAlign.Center)
        .onClick(() => {
          this.toggleFavorite();
        })
      Text(this.showTranslation ? '收起译文' : '展开译文')
        .fontSize(12)
        .fontColor(AppColors.PRIMARY)
        .padding({ left: 6, right: 6, top: 5, bottom: 5 })
        .borderRadius(6)
        .backgroundColor(AppColors.TAG_BG)
        .onClick(() => {
          this.showTranslation = !this.showTranslation;
        })
      Text('🔍')
        .fontSize(16)
        .padding({ left: 8, right: 4, top: 6, bottom: 6 })
        .onClick(() => {
          this.openSearch();
        })
      Text('📖')
        .fontSize(19)
        .padding({ left: 4, right: 2, top: 6, bottom: 6 })
        .onClick(() => {
          this.pageStack.pushPath({ name: 'WordBook' });
        })
    }
    .width('100%')
    .height(56)
    .padding({ left: 4, right: 8 })
    .backgroundColor(AppColors.CARD_BG)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  modeBar(): void {
    Row() {
      Row() {
        Text('阅读模式')
          .fontSize(12)
          .fontWeight(this.practiceMode ? FontWeight.Normal : FontWeight.Bold)
          .fontColor(this.practiceMode ? AppColors.TEXT_SECOND : AppColors.PRIMARY)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor(this.practiceMode ? '#00000000' : AppColors.CARD_BG)
          .borderRadius(12)
          .onClick(() => {
            this.setPracticeMode(false);
          })
        Text('练习模式')
          .fontSize(12)
          .fontWeight(this.practiceMode ? FontWeight.Bold : FontWeight.Normal)
          .fontColor(this.practiceMode ? AppColors.PRIMARY : AppColors.TEXT_SECOND)
          .padding({ left: 10, right: 10, top: 5, bottom: 5 })
          .backgroundColor(this.practiceMode ? AppColors.CARD_BG : '#00000000')
          .borderRadius(12)
          .onClick(() => {
            this.setPracticeMode(true);
          })
      }
      .backgroundColor('#E9EDF3')
      .borderRadius(14)
      .padding(2)

      Blank()

      if (this.practiceMode) {
        if (!this.submitted) {
          Text(`⏱ ${this.formatExamTime(this.remainSeconds)}`)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.remainSeconds <= 300 ? AppColors.ANSWER_RED : AppColors.TEXT_MAIN)
            .margin({ right: 8 })
          Text(this.submitLabel())
            .fontSize(12)
            .fontColor(Color.White)
            .backgroundColor(AppColors.PRIMARY)
            .borderRadius(14)
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .onClick(() => {
              this.submitPractice(false);
            })
        } else {
          Text(`答对 ${this.correctCount}/${this.totalGradable}`)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.SUCCESS)
            .margin({ right: 8 })
          Text('重做')
            .fontSize(12)
            .fontColor(AppColors.PRIMARY)
            .backgroundColor(AppColors.TAG_BG)
            .borderRadius(14)
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .onClick(() => {
              this.resetPractice();
            })
        }
      } else {
        Text(`可作答 ${this.totalGradable} 题`)
          .fontSize(11)
          .fontColor(AppColors.TEXT_LIGHT)
      }
    }
    .width('100%')
    .height(40)
    .padding({ left: 14, right: 12 })
    .backgroundColor(AppColors.CARD_BG)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  searchOverlay(): void {
    Column() {
      Row() {
        TextInput({ text: this.searchKeyword, placeholder: '输入英文或中文关键词，查找本套真题' })
          .fontSize(14)
          .placeholderColor(AppColors.TEXT_LIGHT)
          .backgroundColor(AppColors.CARD_BG)
          .borderRadius(18)
          .border({ width: 1, color: AppColors.DIVIDER })
          .height(38)
          .layoutWeight(1)
          .padding({ left: 12, right: 12 })
          .onChange((value: string) => {
            this.searchKeyword = value;
            this.runSearch(value);
          })
        Text('取消')
          .fontSize(14)
          .fontColor(AppColors.TEXT_SECOND)
          .padding({ left: 12, right: 4, top: 8, bottom: 8 })
          .onClick(() => {
            this.closeSearch();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 12, top: 10, bottom: 10 })
      .backgroundColor(AppColors.CARD_BG)
      .alignItems(VerticalAlign.Center)

      Text(this.searchSummary())
        .fontSize(12)
        .fontColor(AppColors.TEXT_GRAY)
        .width('100%')
        .padding({ left: 18, right: 16, top: 10, bottom: 6 })

      if (this.searchKeyword.trim().length > 0 && this.searchHits.length === 0) {
        Column() {
          Text('🔍')
            .fontSize(36)
          Text('没有找到匹配内容，换个关键词试试')
            .fontSize(14)
            .fontColor(AppColors.TEXT_SECOND)
            .margin({ top: 10 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(this.searchHits, (hit: SearchHit, index: number) => {
            ListItem() {
              Column() {
                Row() {
                  Text(hit.module)
                    .fontSize(11)
                    .fontColor(AppColors.PRIMARY)
                    .backgroundColor(AppColors.TAG_BG)
                    .borderRadius(4)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                  Blank()
                  Text('定位 ›')
                    .fontSize(12)
                    .fontColor(AppColors.PRIMARY)
                }
                .width('100%')

                Text() {
                  Span(hit.before)
                    .fontColor(AppColors.TEXT_SECOND)
                  Span(hit.match)
                    .fontColor(AppColors.TEXT_MAIN)
                    .fontWeight(FontWeight.Bold)
                    .backgroundColor('#FFE58F')
                  Span(hit.after)
                    .fontColor(AppColors.TEXT_SECOND)
                }
                .fontSize(14)
                .lineHeight(22)
                .margin({ top: 6 })
                .width('100%')
              }
              .width('100%')
              .padding(12)
              .backgroundColor(AppColors.CARD_BG)
              .borderRadius(10)
              .alignItems(HorizontalAlign.Start)
              .onClick(() => {
                this.tabsController.changeIndex(hit.tab);
                this.currentTab = hit.tab;
                this.closeSearch();
                promptAction.showToast({ message: `已定位到“${hit.module}”页签`, duration: 1200 });
              })
            }
          }, (hit: SearchHit, index: number) => `${index}-${hit.tab}-${hit.match}-${hit.before}`)
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ left: 16, right: 16, bottom: 16 })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.PAGE_BG)
    .zIndex(20)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          this.topBar()
          this.modeBar()

          Tabs({ barPosition: BarPosition.Start, index: this.currentTab, controller: this.tabsController }) {
            TabContent() {
              Stack({ alignContent: Alignment.End }) {
                Scroll(this.scroller0) {
                  Column() {
                    WritingView({ writing: this.paper.writing, source: this.sourceKey })
                  }
                  .width('100%')
                  .padding({ left: 16, right: 26, top: 12, bottom: 90 })
                  .onAreaChange((oldValue: Area, newValue: Area) => {
                    this.onContentArea(0, Number(newValue.height));
                  })
                }
                .width('100%')
                .height('100%')
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring)
                .onDidScroll(() => {
                  this.onTabScroll(0);
                })
                .onAreaChange((oldValue: Area, newValue: Area) => {
                  this.onViewArea(0, Number(newValue.height));
                })
                this.detailScrollBar(0)
              }
              .width('100%')
              .height('100%')
            }
            .tabBar(this.tabBarItem('写作', 0))

            TabContent() {
              Stack({ alignContent: Alignment.End }) {
                Scroll(this.scroller1) {
                  Column() {
                    ListeningView({
                      listening: this.paper.listening,
                      source: this.sourceKey,
                      audioController: this.audioController,
                      practiceMode: this.practiceMode,
                      submitted: this.submitted,
                      answers: this.answerList,
                      onSelectAnswer: (number: number, label: string) => {
                        this.selectAnswer(number, label);
                      }
                    })
                  }
                  .width('100%')
                  .padding({ left: 16, right: 26, top: 12, bottom: 90 })
                  .onAreaChange((oldValue: Area, newValue: Area) => {
                    this.onContentArea(1, Number(newValue.height));
                  })
                }
                .width('100%')
                .height('100%')
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring)
                .onDidScroll(() => {
                  this.onTabScroll(1);
                })
                .onAreaChange((oldValue: Area, newValue: Area) => {
                  this.onViewArea(1, Number(newValue.height));
                })
                this.detailScrollBar(1)
              }
              .width('100%')
              .height('100%')
            }
            .tabBar(this.tabBarItem('听力', 1))

            TabContent() {
              Stack({ alignContent: Alignment.End }) {
                Scroll(this.scroller2) {
                  Column() {
                    ReadingView({
                      reading: this.paper.reading,
                      source: this.sourceKey,
                      practiceMode: this.practiceMode,
                      submitted: this.submitted,
                      answers: this.answerList,
                      onSelectAnswer: (number: number, label: string) => {
                        this.selectAnswer(number, label);
                      }
                    })
                  }
                  .width('100%')
                  .padding({ left: 16, right: 26, top: 12, bottom: 90 })
                  .onAreaChange((oldValue: Area, newValue: Area) => {
                    this.onContentArea(2, Number(newValue.height));
                  })
                }
                .width('100%')
                .height('100%')
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring)
                .onDidScroll(() => {
                  this.onTabScroll(2);
                })
                .onAreaChange((oldValue: Area, newValue: Area) => {
                  this.onViewArea(2, Number(newValue.height));
                })
                this.detailScrollBar(2)
              }
              .width('100%')
              .height('100%')
            }
            .tabBar(this.tabBarItem('阅读', 2))

            TabContent() {
              Stack({ alignContent: Alignment.End }) {
                Scroll(this.scroller3) {
                  Column() {
                    TranslationView({ translation: this.paper.translation, source: this.sourceKey })
                  }
                  .width('100%')
                  .padding({ left: 16, right: 26, top: 12, bottom: 90 })
                  .onAreaChange((oldValue: Area, newValue: Area) => {
                    this.onContentArea(3, Number(newValue.height));
                  })
                }
                .width('100%')
                .height('100%')
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring)
                .onDidScroll(() => {
                  this.onTabScroll(3);
                })
                .onAreaChange((oldValue: Area, newValue: Area) => {
                  this.onViewArea(3, Number(newValue.height));
                })
                this.detailScrollBar(3)
              }
              .width('100%')
              .height('100%')
            }
            .tabBar(this.tabBarItem('翻译', 3))
          }
          .barMode(BarMode.Fixed)
          .barHeight(44)
          .barBackgroundColor(AppColors.CARD_BG)
          .scrollable(true)
          .animationDuration(200)
          .layoutWeight(1)
          .onChange((index: number) => {
            this.currentTab = index;
            this.refreshBackTop();
            StudyService.saveLastTab(this.route.year, this.route.month, this.route.volume, index);
          })
          .onAreaChange((oldValue: Area, newValue: Area) => {
            const h: number = parseFloat(newValue.height.toString());
            if (!isNaN(h) && h > 0) {
              this.viewportHeight = h;
            }
          })
        }
        .width('100%')
        .height('100%')
        .backgroundColor(AppColors.PAGE_BG)

        if (this.showBackTop && !this.showSearch) {
          Text('↑')
            .fontSize(20)
            .fontColor(Color.White)
            .width(44)
            .height(44)
            .textAlign(TextAlign.Center)
            .backgroundColor(AppColors.PRIMARY)
            .borderRadius(22)
            .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 3 })
            .margin({ right: 16, bottom: 24 })
            .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))
            .onClick(() => {
              this.backToTop();
            })
        }

        if (this.showSearch) {
          this.searchOverlay()
        }
      }
      .width('100%')
      .height('100%')
    }
    .hideTitleBar(true)
    .backgroundColor(AppColors.PAGE_BG)
  }
}