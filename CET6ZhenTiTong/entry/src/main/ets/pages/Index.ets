import { promptAction } from '@kit.ArkUI';
import { AppColors, PaperConstants, StorageKeys } from '../common/Constants';
import { formatPaperFile, formatPaperTitle, PaperRouteParam } from '../model/Paper';
import { PaperProgressEntry } from '../model/StudyModels';
import { PaperViewModel } from '../viewmodel/PaperViewModel';
import { BasicDataSource } from '../viewmodel/BasicDataSource';
import { LocationService } from '../service/LocationService';
import { WordBookService } from '../service/WordBookService';
import { StudyService } from '../service/StudyService';
import { DropdownBox, DropdownOption } from '../view/PaperSelector';
import { PaperCard } from '../view/PaperCard';
import { WordBookPanel } from '../view/WordBookPanel';
import { PaperDetailPage } from './PaperDetail';
import { WordBookPage } from './WordBook';
import { CityPickerPage } from './CityPicker';
import { WrongBookPage } from './WrongBook';
import { ReviewPlanPage } from './ReviewPlan';

interface PaperCell {
  year: number;
  month: number;
  volume: number;
  title: string;
  latest: boolean;
  favorite: boolean;
  progressText: string;
}

/**
 * 首页：标题栏、城市定位栏、年/月/卷下拉选择、15 套试卷卡片列表。
 */
@Entry
@Component
struct Index {
  pageStack: NavPathStack = new NavPathStack();
  @StorageLink(StorageKeys.CITY_NAME) cityName: string = '北京';
  @StorageLink(StorageKeys.SHOW_TRANSLATION) showTranslation: boolean = false;
  @StorageLink(StorageKeys.WORD_BOOK_VERSION) @Watch('onBookVersionChange') bookVersion: number = 0;
  @StorageLink(StorageKeys.STUDY_VERSION) @Watch('onStudyVersionChange') studyVersion: number = 0;
  @State selectedYear: number = 2026;
  @State selectedMonth: number = 6;
  @State selectedVolume: number = 1;
  @State filterYear: number = 0;
  @State filterMonth: number = 0;
  @State filterVolume: number = 0;
  @State searchText: string = '';
  @State currentList: PaperCell[] = [];
  @State highlightKey: string = '';
  @State locating: boolean = false;
  @State scrollRatio: number = 0;
  @State isRefreshing: boolean = false;
  @State showBackTop: boolean = false;
  @State bottomTab: number = 0;
  @State wordCount: number = 0;
  @State wrongCount: number = 0;
  @State visitedCount: number = 0;
  private listHeight: number = 500;
  private dragStartRatio: number = 0;
  private paperSource: BasicDataSource<PaperCell> = new BasicDataSource<PaperCell>();
  private listScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    PaperViewModel.init();
    this.selectedYear = PaperViewModel.selectedYear;
    this.selectedMonth = PaperViewModel.selectedMonth;
    this.selectedVolume = PaperViewModel.selectedVolume;
    const savedCity: string = LocationService.getSavedCity();
    this.cityName = savedCity;
    this.highlightKey = this.selectedKey();
    this.wordCount = WordBookService.getCount();
    this.refreshStats();
    this.refreshList();
    if (!LocationService.hasSavedCity()) {
      setTimeout(() => {
        this.autoLocateCity();
      }, 300);
    }
  }

  onBookVersionChange(): void {
    this.wordCount = WordBookService.getCount();
    this.refreshStats();
  }

  onStudyVersionChange(): void {
    this.syncListFromStudy();
    this.refreshStats();
  }

  private refreshStats(): void {
    this.wrongCount = StudyService.getWrongCount();
    this.visitedCount = StudyService.getAllProgress().filter((item: PaperProgressEntry) => item.visited).length;
  }

  /** 从学习数据服务同步卡片上的收藏与进度（不重置滚动位置） */
  private syncListFromStudy(): void {
    const list: PaperCell[] = this.buildPaperList(this.searchText);
    this.currentList = list;
    this.paperSource.setData(list);
  }

  private progressLabel(entry: PaperProgressEntry): string {
    if (!entry.visited) {
      return '';
    }
    if (entry.submitted) {
      return `已完成 · 答对 ${entry.correct}/${entry.total} 题`;
    }
    if (entry.answered > 0) {
      return `练习中 · 已答 ${entry.answered}/${entry.total} 题`;
    }
    return '已学习';
  }

  private toggleFavorite(cell: PaperCell): void {
    const favorite: boolean = StudyService.toggleFavorite(cell.year, cell.month, cell.volume);
    promptAction.showToast({ message: favorite ? '已收藏该试卷' : '已取消收藏', duration: 1200 });
  }

  private async autoLocateCity(): Promise<void> {
    if (this.locating) {
      return;
    }
    this.locating = true;
    await LocationService.ensurePermission();
    const city: string = await LocationService.locateCity();
    this.locating = false;
    if (city.length > 0) {
      LocationService.saveCity(city);
      this.cityName = city;
    }
  }

  private buildPaperList(keyword: string = ''): PaperCell[] {
    const list: PaperCell[] = [];
    const key: string = keyword.trim().toLowerCase();
    const cnNums: string[] = ['一', '二', '三'];
    const tokens: string[] = key.length > 0 ? key.split(/\s+/) : [];
    const progressList: PaperProgressEntry[] = StudyService.getAllProgress();
    PaperConstants.YEARS.forEach((year: number) => {
      PaperConstants.MONTHS.forEach((month: number) => {
        if (!PaperViewModel.isMonthValid(year, month)) {
          return;
        }
        PaperConstants.VOLUMES.forEach((volume: number) => {
          if (this.filterYear > 0 && year !== this.filterYear) {
            return;
          }
          if (this.filterMonth > 0 && month !== this.filterMonth) {
            return;
          }
          if (this.filterVolume > 0 && volume !== this.filterVolume) {
            return;
          }
          const progressKey: string = formatPaperFile(year, month, volume);
          const entry: PaperProgressEntry | undefined =
            progressList.find((item: PaperProgressEntry) => item.key === progressKey);
          const cell: PaperCell = {
            year: year,
            month: month,
            volume: volume,
            title: formatPaperTitle(year, month, volume),
            latest: year === 2026 && month === 6,
            favorite: entry !== undefined ? entry.favorite : false,
            progressText: entry !== undefined ? this.progressLabel(entry) : ''
          };
          const haystack: string = `${year} ${year}年 ${month} ${month}月 卷${cnNums[volume - 1]} ` +
            `卷${volume} ${year}-${month}-${volume} ${year}.${month}.${volume} ${year}.${month}第${volume}套`;
          let matched: boolean = true;
          tokens.forEach((token: string) => {
            if (haystack.indexOf(token) < 0) {
              matched = false;
            }
          });
          if (matched) {
            list.push(cell);
          }
        });
      });
    });
    return list;
  }

  private refreshList(): void {
    this.currentList = this.buildPaperList(this.searchText);
    this.paperSource.setData(this.currentList);
    this.scrollRatio = 0;
    this.showBackTop = false;
    if (this.currentList.length === 0) {
      this.highlightKey = '';
    } else if (this.highlightKey.length === 0) {
      this.highlightKey = this.cellKey(this.currentList[0]);
    }
  }

  private cellKey(cell: PaperCell): string {
    return `${cell.year}-${cell.month}-${cell.volume}`;
  }

  private selectedKey(): string {
    return `${this.selectedYear}-${this.selectedMonth}-${this.selectedVolume}`;
  }

  private hasActiveFilter(): boolean {
    return this.searchText.trim().length > 0 || this.filterYear > 0 ||
      this.filterMonth > 0 || this.filterVolume > 0;
  }

  private scrollToTop(): void {
    this.scrollRatio = 0;
    this.showBackTop = false;
    setTimeout(() => {
      this.listScroller.scrollToIndex(0, false, ScrollAlign.START);
    }, 40);
  }

  private backToTop(): void {
    this.scrollRatio = 0;
    this.showBackTop = false;
    this.listScroller.scrollEdge(Edge.Top);
  }

  private handleRefresh(): void {
    setTimeout(() => {
      this.refreshList();
      this.isRefreshing = false;
      promptAction.showToast({ message: '已刷新试卷列表', duration: 1500 });
    }, 600);
  }

  private yearOptions(): DropdownOption[] {
    const opts: DropdownOption[] = [{ label: '全部年份', enabled: true }];
    PaperConstants.YEARS.forEach((year: number) => {
      opts.push({ label: `${year} 年`, enabled: true });
    });
    return opts;
  }

  private monthOptions(): DropdownOption[] {
    const opts: DropdownOption[] = [{ label: '全部月份', enabled: true }];
    PaperConstants.MONTHS.forEach((month: number) => {
      const valid: boolean = this.filterYear === 0 || PaperViewModel.isMonthValid(this.filterYear, month);
      opts.push({ label: `${month} 月`, enabled: valid });
    });
    return opts;
  }

  private volumeOptions(): DropdownOption[] {
    const names: string[] = ['卷一', '卷二', '卷三'];
    const opts: DropdownOption[] = [{ label: '全部卷别', enabled: true }];
    names.forEach((name: string) => {
      opts.push({ label: name, enabled: true });
    });
    return opts;
  }

  private yearIndex(): number {
    return this.filterYear === 0 ? 0 : PaperConstants.YEARS.indexOf(this.filterYear) + 1;
  }

  private monthIndex(): number {
    return this.filterMonth === 0 ? 0 : PaperConstants.MONTHS.indexOf(this.filterMonth) + 1;
  }

  private volumeIndex(): number {
    return this.filterVolume === 0 ? 0 : PaperConstants.VOLUMES.indexOf(this.filterVolume) + 1;
  }

  private applyFilters(year: number, month: number, volume: number): void {
    this.filterYear = year;
    this.filterMonth = month;
    this.filterVolume = volume;
    this.refreshList();
    if (this.currentList.length > 0) {
      this.highlightKey = this.cellKey(this.currentList[0]);
      this.scrollToTop();
    } else {
      promptAction.showToast({ message: '没有符合条件的试卷', duration: 1500 });
    }
  }

  private resetFilters(): void {
    this.searchText = '';
    this.filterYear = 0;
    this.filterMonth = 0;
    this.filterVolume = 0;
    this.highlightKey = this.selectedKey();
    this.refreshList();
    if (this.highlightKey.length === 0 && this.currentList.length > 0) {
      this.highlightKey = this.cellKey(this.currentList[0]);
    }
    this.scrollToTop();
  }

  private listThumbHeight(): number {
    const viewH: number = Math.max(100, this.listHeight - 12);
    const total: number = Math.max(1, this.currentList.length);
    const visible: number = Math.max(1, Math.floor(viewH / 98));
    return Math.min(viewH, Math.max(40, viewH * visible / total));
  }

  private listThumbTop(): number {
    const travel: number = Math.max(1, this.listHeight - 12 - this.listThumbHeight());
    return 6 + this.scrollRatio * travel;
  }

  private updateScrollRatio(offset: number): void {
    const contentH: number = Math.max(this.listHeight, this.currentList.length * 98);
    const max: number = Math.max(1, contentH - this.listHeight);
    this.scrollRatio = Math.max(0, Math.min(1, offset / max));
  }

  @Builder
  scrollBarOverlay(): void {
    Stack({ alignContent: Alignment.Top }) {
      Row()
        .width(10)
        .height('100%')
        .backgroundColor('#00000008')
        .borderRadius(5)
      Row()
        .width(10)
        .height(this.listThumbHeight())
        .backgroundColor(AppColors.PRIMARY)
        .opacity(0.75)
        .borderRadius(5)
        .margin({ top: this.listThumbTop() })
        .gesture(
          PanGesture({ direction: PanDirection.Vertical })
            .onActionStart(() => {
              this.dragStartRatio = this.scrollRatio;
            })
            .onActionUpdate((event: GestureEvent) => {
              const travel: number = Math.max(1, this.listHeight - 12 - this.listThumbHeight());
              let ratio: number = this.dragStartRatio + event.offsetY / travel;
              ratio = Math.max(0, Math.min(1, ratio));
              this.scrollRatio = ratio;
              if (this.currentList.length > 0) {
                const index: number = Math.round(ratio * (this.currentList.length - 1));
                this.listScroller.scrollToIndex(index, false, ScrollAlign.START);
              }
            })
        )
    }
    .width(16)
    .height('100%')
    .margin({ right: 2 })
  }

  private openPaper(cell: PaperCell): void {
    const param: PaperRouteParam = { year: cell.year, month: cell.month, volume: cell.volume };
    this.pageStack.pushPath({ name: 'PaperDetail', param: param });
  }

  private handleCityClick(): void {
    // 城市页会自动申请权限并定位，避免在首页等待定位超时
    this.pageStack.pushPath({ name: 'CityPicker' });
  }

  @Builder
  routeMap(name: string, param: Object): void {
    if (name === 'PaperDetail') {
      PaperDetailPage({ route: param as PaperRouteParam, pageStack: this.pageStack })
    } else if (name === 'WordBook') {
      WordBookPage({ pageStack: this.pageStack })
    } else if (name === 'CityPicker') {
      CityPickerPage({ pageStack: this.pageStack })
    } else if (name === 'WrongBook') {
      WrongBookPage({ pageStack: this.pageStack })
    } else if (name === 'ReviewPlan') {
      ReviewPlanPage({ pageStack: this.pageStack })
    }
  }

  @Builder
  titleBar(): void {
    Row() {
      Text('六级真题通')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
      Blank()
      Stack({ alignContent: Alignment.TopEnd }) {
        Text('📖')
          .fontSize(24)
          .padding(4)
        if (this.wordCount > 0) {
          Text(this.wordCount > 99 ? '99+' : `${this.wordCount}`)
            .fontSize(10)
            .fontColor(Color.White)
            .backgroundColor(AppColors.ANSWER_RED)
            .borderRadius(8)
            .padding({ left: 4, right: 4, top: 1, bottom: 1 })
        }
      }
      .width(40)
      .height(40)
      .onClick(() => {
        this.bottomTab = 1;
      })
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 12 })
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  locationBar(): void {
    Row() {
      Text('📍')
        .fontSize(15)
        .margin({ right: 4 })
      Text(this.locating ? `${this.cityName} · 定位中…` : this.cityName)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColors.TEXT_MAIN)
      Blank()
      Text('切换 ›')
        .fontSize(13)
        .fontColor(AppColors.TEXT_GRAY)
    }
    .width('100%')
    .height(40)
    .padding({ left: 16, right: 16 })
    .backgroundColor(AppColors.CARD_BG)
    .onClick(() => {
      this.handleCityClick();
    })
  }

  @Builder
  listFooter(): void {
    Row() {
      Text('—  已经到底了  —')
        .fontSize(12)
        .fontColor(AppColors.TEXT_LIGHT)
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: 4, bottom: 20 })
  }

  @Builder
  backTopButton(): void {
    Text('↑')
      .fontSize(20)
      .fontColor(Color.White)
      .width(44)
      .height(44)
      .textAlign(TextAlign.Center)
      .backgroundColor(AppColors.PRIMARY)
      .borderRadius(22)
      .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 3 })
      .margin({ right: 22, bottom: 18 })
      .transition(TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut }))
      .onClick(() => {
        this.backToTop();
      })
  }

  @Builder
  bottomTabItem(title: string, icon: string, index: number): void {
    Column() {
      Text(icon)
        .fontSize(22)
        .scale({
          x: this.bottomTab === index ? 1.2 : 1,
          y: this.bottomTab === index ? 1.2 : 1
        })
        .animation({ duration: 220, curve: Curve.EaseOut })
      Text(title)
        .fontSize(11)
        .fontWeight(this.bottomTab === index ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.bottomTab === index ? AppColors.PRIMARY : AppColors.TEXT_GRAY)
        .margin({ top: 2 })
        .animation({ duration: 220, curve: Curve.EaseOut })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  homeTab(): void {
    Column() {
      this.titleBar()
      this.locationBar()
        // 试卷筛选框
        Row() {
          Row() {
            Text('筛选')
              .fontSize(12)
              .fontColor(AppColors.PRIMARY)
              .backgroundColor(AppColors.TAG_BG)
              .borderRadius(6)
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .margin({ right: 8 })
            TextInput({ text: this.searchText, placeholder: '输入年份 / 月份 / 卷别筛选，如 2025 12 卷二' })
              .fontSize(14)
              .placeholderColor(AppColors.TEXT_LIGHT)
              .backgroundColor(Color.Transparent)
              .layoutWeight(1)
              .height(38)
              .padding(0)
              .enterKeyType(EnterKeyType.Search)
              .onChange((value: string) => {
                this.searchText = value;
                this.refreshList();
                if (this.currentList.length > 0) {
                  this.highlightKey = this.cellKey(this.currentList[0]);
                  this.scrollToTop();
                } else {
                  this.highlightKey = '';
                }
              })
            if (this.searchText.length > 0) {
              Text('✕')
                .fontSize(14)
                .fontColor(AppColors.TEXT_GRAY)
                .padding({ left: 8, right: 2, top: 6, bottom: 6 })
                .onClick(() => {
                  this.searchText = '';
                  this.refreshList();
                  if (this.currentList.length > 0) {
                    this.highlightKey = this.cellKey(this.currentList[0]);
                    this.scrollToTop();
                  } else {
                    this.highlightKey = '';
                  }
                })
            }
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 10, right: 10 })
          .backgroundColor(AppColors.CARD_BG)
          .borderRadius(19)
          .border({ width: 1, color: AppColors.DIVIDER })
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10 })
        .alignItems(VerticalAlign.Center)

        Row({ space: 8 }) {
          DropdownBox({
            options: this.yearOptions(),
            selectedIndex: this.yearIndex(),
            onPick: (index: number) => {
              const year: number = index === 0 ? 0 : PaperConstants.YEARS[index - 1];
              let month: number = this.filterMonth;
              if (year > 0 && month > 0 && !PaperViewModel.isMonthValid(year, month)) {
                month = 0;
              }
              this.applyFilters(year, month, this.filterVolume);
            }
          })
          DropdownBox({
            options: this.monthOptions(),
            selectedIndex: this.monthIndex(),
            onPick: (index: number) => {
              const month: number = index === 0 ? 0 : PaperConstants.MONTHS[index - 1];
              if (month > 0 && this.filterYear > 0 && !PaperViewModel.isMonthValid(this.filterYear, month)) {
                promptAction.showToast({ message: '该月份真题尚未发布', duration: 1500 });
                return;
              }
              this.applyFilters(this.filterYear, month, this.filterVolume);
            }
          })
          DropdownBox({
            options: this.volumeOptions(),
            selectedIndex: this.volumeIndex(),
            onPick: (index: number) => {
              const volume: number = index === 0 ? 0 : PaperConstants.VOLUMES[index - 1];
              this.applyFilters(this.filterYear, this.filterMonth, volume);
            }
          })
          Blank()
          Text('重置')
            .fontSize(13)
            .fontColor(AppColors.PRIMARY)
            .padding({ left: 8, right: 4, top: 8, bottom: 8 })
            .onClick(() => {
              this.resetFilters();
            })
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 10, bottom: 6 })
        .alignItems(VerticalAlign.Center)

        Text(`筛选结果：${this.currentList.length} 套试卷`)
          .fontSize(12)
          .fontColor(AppColors.TEXT_GRAY)
          .width('100%')
          .padding({ left: 18, right: 16, bottom: 4 })

        if (this.currentList.length === 0) {
          Column() {
            Text('🔍')
              .fontSize(42)
            Text('没有符合条件的试卷')
              .fontSize(15)
              .fontColor(AppColors.TEXT_SECOND)
              .margin({ top: 12 })
            Text('可调整年份、月份、卷别，或点击“重置”显示全部试卷')
              .fontSize(12)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 6 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else {
          Refresh({ refreshing: $$this.isRefreshing }) {
            Stack({ alignContent: Alignment.BottomEnd }) {
              Stack({ alignContent: Alignment.End }) {
                List({ space: 12, scroller: this.listScroller }) {
                  LazyForEach(this.paperSource, (cell: PaperCell) => {
                    ListItem() {
                      PaperCard({
                        title: cell.title,
                        subtitle: '大学英语六级真题',
                        isLatest: cell.latest,
                        selected: this.highlightKey === this.cellKey(cell),
                        favorite: cell.favorite,
                        progressText: cell.progressText,
                        onToggleFavorite: () => {
                          this.toggleFavorite(cell);
                        },
                        onTap: () => {
                          this.openPaper(cell);
                        }
                      })
                    }
                  }, (cell: PaperCell) => `${cell.year}-${cell.month}-${cell.volume}`)
                  ListItem() {
                    this.listFooter()
                  }
                }
                .width('100%')
                .height('100%')
                .padding({ left: 16, right: 26, top: 4, bottom: 8 })
                .scrollBar(BarState.Off)
                .edgeEffect(EdgeEffect.Spring)
                .onDidScroll(() => {
                  const offset: number = this.listScroller.currentOffset().yOffset;
                  this.updateScrollRatio(offset);
                  const visible: boolean = offset > 240;
                  if (visible !== this.showBackTop) {
                    this.showBackTop = visible;
                  }
                })
                if (this.currentList.length > 4) {
                  this.scrollBarOverlay()
                }
              }
              .width('100%')
              .height('100%')

              if (this.showBackTop) {
                this.backTopButton()
              }
            }
            .width('100%')
            .height('100%')
          }
          .layoutWeight(1)
          .width('100%')
          .onRefreshing(() => {
            this.handleRefresh();
          })
          .onAreaChange((oldValue: Area, newValue: Area) => {
            const h: number = Number(newValue.height);
            if (h > 100) {
              this.listHeight = h;
            }
          })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.PAGE_BG)
  }

  @Builder
  wordBookTab(): void {
    Column() {
      Row() {
        Text('生词本')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .alignItems(VerticalAlign.Center)

      Column() {
        WordBookPanel()
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.PAGE_BG)
  }

  @Builder
  mineTab(): void {
    Column() {
      Row() {
        Text('我的')
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
      }
      .width('100%')
      .height(56)
      .padding({ left: 16, right: 16 })
      .alignItems(VerticalAlign.Center)

      Column({ space: 12 }) {
        // 学习概览
        Row() {
          Column() {
            Text(`${this.visitedCount}/${PaperConstants.PAPER_TOTAL}`)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.PRIMARY)
            Text('已学习试卷')
              .fontSize(11)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 4 })
          }
          .layoutWeight(1)

          Column() {
            Text(`${this.wrongCount}`)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.ANSWER_RED)
            Text('错题数')
              .fontSize(11)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 4 })
          }
          .layoutWeight(1)

          Column() {
            Text(`${this.wordCount}`)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.SUCCESS)
            Text('生词数')
              .fontSize(11)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 4 })
          }
          .layoutWeight(1)
        }
        .width('100%')
        .padding({ top: 16, bottom: 16 })
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .alignItems(VerticalAlign.Center)

        Row() {
          Text('🧠')
            .fontSize(18)
            .margin({ right: 10 })
          Column() {
            Text('今日复习清单')
              .fontSize(15)
              .fontColor(AppColors.TEXT_MAIN)
            Text('本地智能助手 · 错题 / 生词 / 推荐练习')
              .fontSize(11)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Text('查看 ›')
            .fontSize(13)
            .fontColor(AppColors.TEXT_GRAY)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.pageStack.pushPath({ name: 'ReviewPlan' });
        })

        Row() {
          Text('📕')
            .fontSize(18)
            .margin({ right: 10 })
          Column() {
            Text('错题本')
              .fontSize(15)
              .fontColor(AppColors.TEXT_MAIN)
            Text('交卷答错的题目自动收录，附本地讲评')
              .fontSize(11)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Text(`${this.wrongCount} 道 ›`)
            .fontSize(13)
            .fontColor(AppColors.TEXT_GRAY)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.pageStack.pushPath({ name: 'WrongBook' });
        })

        Row() {
          Text('📍')
            .fontSize(18)
            .margin({ right: 10 })
          Column() {
            Text('当前使用城市')
              .fontSize(15)
              .fontColor(AppColors.TEXT_MAIN)
            Text(this.cityName)
              .fontSize(12)
              .fontColor(AppColors.TEXT_GRAY)
              .margin({ top: 3 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Text('切换 ›')
            .fontSize(13)
            .fontColor(AppColors.TEXT_GRAY)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.handleCityClick();
        })

        Row() {
          Text('📖')
            .fontSize(18)
            .margin({ right: 10 })
          Text('生词本')
            .fontSize(15)
            .fontColor(AppColors.TEXT_MAIN)
            .layoutWeight(1)
          Text(`${this.wordCount} 词 ›`)
            .fontSize(13)
            .fontColor(AppColors.TEXT_GRAY)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .alignItems(VerticalAlign.Center)
        .onClick(() => {
          this.bottomTab = 1;
        })

        Row() {
          Text('📝')
            .fontSize(18)
            .margin({ right: 10 })
          Text('默认展开译文')
            .fontSize(15)
            .fontColor(AppColors.TEXT_MAIN)
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.showTranslation })
            .onChange((isOn: boolean) => {
              this.showTranslation = isOn;
            })
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .alignItems(VerticalAlign.Center)

        Column() {
          Text('六级真题通')
            .fontSize(13)
            .fontColor(AppColors.TEXT_SECOND)
          Text('HarmonyOS NEXT · ArkTS 课程大作业')
            .fontSize(12)
            .fontColor(AppColors.TEXT_LIGHT)
            .margin({ top: 4 })
        }
        .width('100%')
        .padding({ left: 4, top: 12 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 4, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.PAGE_BG)
  }

  build() {
    Navigation(this.pageStack) {
      Tabs({ barPosition: BarPosition.End, index: this.bottomTab }) {
        TabContent() {
          this.homeTab()
        }
        .tabBar(this.bottomTabItem('首页', '🏠', 0))

        TabContent() {
          this.wordBookTab()
        }
        .tabBar(this.bottomTabItem('生词本', '📖', 1))

        TabContent() {
          this.mineTab()
        }
        .tabBar(this.bottomTabItem('我的', '👤', 2))
      }
      .barMode(BarMode.Fixed)
      .barHeight(58)
      .barBackgroundColor(AppColors.CARD_BG)
      .scrollable(false)
      .animationDuration(200)
      .onChange((index: number) => {
        this.bottomTab = index;
      })
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.PAGE_BG)
    }
    .navDestination(this.routeMap)
    .mode(NavigationMode.Stack)
    .hideTitleBar(true)
    .width('100%')
    .height('100%')
  }
}