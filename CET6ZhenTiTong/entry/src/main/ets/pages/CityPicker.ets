import { promptAction } from '@kit.ArkUI';
import { AppColors, StorageKeys } from '../common/Constants';
import { CityData, CityGroup } from '../model/City';
import { LocationService } from '../service/LocationService';
import { BasicDataSource } from '../viewmodel/BasicDataSource';

interface CityRowItem {
  type: string; // 'header' | 'pair' | 'single'
  letter: string;
  left?: CityData;
  right?: CityData;
}

/**
 * 城市选择页：搜索、当前定位卡片、按拼音首字母分组的城市列表与字母索引条。
 */
@Component
export struct CityPickerPage {
  pageStack: NavPathStack = new NavPathStack();
  @StorageLink(StorageKeys.CITY_NAME) currentCity: string = '北京';
  @State groups: CityGroup[] = [];
  @State letters: string[] = [];
  @State searchText: string = '';
  @State searching: boolean = false;
  @State locating: boolean = false;
  @State locatedCity: string = '';
  @State selectedLetter: number = 0;
  @State scrollRatio: number = 0;
  private listHeight: number = 500;
  private dragStartRatio: number = 0;
  private rowCount: number = 0;
  private allCities: CityData[] = [];
  private headerIndexes: number[] = [];
  private listScroller: Scroller = new Scroller();
  private source: BasicDataSource<CityRowItem> = new BasicDataSource<CityRowItem>();

  aboutToAppear(): void {
    this.groups = LocationService.loadCities();
    this.letters = this.groups.map((g: CityGroup) => g.letter);
    this.allCities = [];
    this.groups.forEach((g: CityGroup) => {
      g.cities.forEach((c: CityData) => {
        this.allCities.push(c);
      });
    });
    this.showNormalList();
    this.autoLocate();
  }

  private showNormalList(): void {
    const rows: CityRowItem[] = [];
    const indexes: number[] = [];
    this.groups.forEach((group: CityGroup) => {
      indexes.push(rows.length);
      rows.push({ type: 'header', letter: group.letter });
      let i: number = 0;
      while (i < group.cities.length) {
        const left: CityData = group.cities[i];
        if (i + 1 < group.cities.length) {
          rows.push({ type: 'pair', letter: group.letter, left: left, right: group.cities[i + 1] });
        } else {
          rows.push({ type: 'pair', letter: group.letter, left: left });
        }
        i += 2;
      }
    });
    this.headerIndexes = indexes;
    this.rowCount = rows.length;
    this.scrollRatio = 0;
    this.source.setData(rows);
    this.listScroller.scrollEdge(Edge.Top);
  }

  private applyFilter(): void {
    const key: string = this.searchText.trim().toLowerCase();
    if (key.length === 0) {
      this.searching = false;
      this.showNormalList();
      return;
    }
    this.searching = true;
    const rows: CityRowItem[] = [];
    this.allCities.forEach((city: CityData) => {
      if (city.name.toLowerCase().indexOf(key) >= 0 || city.pinyin.indexOf(key) >= 0) {
        rows.push({ type: 'single', letter: city.pinyin.charAt(0).toUpperCase(), left: city });
      }
    });
    this.rowCount = rows.length;
    this.scrollRatio = 0;
    this.source.setData(rows);
    this.listScroller.scrollEdge(Edge.Top);
  }

  private async autoLocate(): Promise<void> {
    if (this.locating) {
      return;
    }
    // 即使未授予系统定位权限，也继续尝试网络 IP 定位
    await LocationService.ensurePermission();
    await this.locate();
  }

  private async retryLocate(): Promise<void> {
    if (this.locating) {
      return;
    }
    await LocationService.ensurePermission();
    await this.locate();
  }

  private async locate(): Promise<void> {
    if (this.locating) {
      return;
    }
    this.locating = true;
    this.locatedCity = await LocationService.locateCity();
    this.locating = false;
    if (this.locatedCity.length === 0) {
      const reason: string = LocationService.lastError.length > 0 ? LocationService.lastError : '请检查系统定位开关';
      promptAction.showToast({ message: `定位失败：${reason}，也可直接筛选城市`, duration: 2400 });
    }
  }

  private rowThumbHeight(): number {
    const viewH: number = Math.max(100, this.listHeight - 12);
    const total: number = Math.max(1, this.rowCount);
    const visible: number = Math.max(1, Math.floor(viewH / 52));
    return Math.min(viewH, Math.max(40, viewH * visible / total));
  }

  private rowThumbTop(): number {
    const travel: number = Math.max(1, this.listHeight - 12 - this.rowThumbHeight());
    return 6 + this.scrollRatio * travel;
  }

  private updateScrollRatio(offset: number): void {
    const contentH: number = Math.max(this.listHeight, this.rowCount * 52);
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
        .height(this.rowThumbHeight())
        .backgroundColor(AppColors.PRIMARY)
        .opacity(0.75)
        .borderRadius(5)
        .margin({ top: this.rowThumbTop() })
        .gesture(
          PanGesture({ direction: PanDirection.Vertical })
            .onActionStart(() => {
              this.dragStartRatio = this.scrollRatio;
            })
            .onActionUpdate((event: GestureEvent) => {
              const travel: number = Math.max(1, this.listHeight - 12 - this.rowThumbHeight());
              let ratio: number = this.dragStartRatio + event.offsetY / travel;
              ratio = Math.max(0, Math.min(1, ratio));
              this.scrollRatio = ratio;
              if (this.rowCount > 0) {
                const index: number = Math.round(ratio * (this.rowCount - 1));
                this.listScroller.scrollToIndex(index);
              }
            })
        )
    }
    .width(16)
    .height('100%')
    .margin({ right: this.searching ? 2 : 24 })
  }

  private locationText(): string {
    if (this.locating) {
      return '定位中…';
    }
    if (this.locatedCity.length > 0) {
      return this.locatedCity;
    }
    return '未获取到定位，点击重试';
  }

  private setCity(city: string): void {
    LocationService.saveCity(city);
    promptAction.showToast({ message: `已切换到${city}`, duration: 1500 });
    this.pageStack.pop();
  }

  private rowKey(item: CityRowItem, index: number): string {
    const leftName: string = item.left !== undefined ? item.left.name : '';
    const rightName: string = item.right !== undefined ? item.right.name : '';
    return `${item.type}-${item.letter}-${leftName}-${rightName}-${index}`;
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
      Text('选择城市')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
      Blank()
    }
    .width('100%')
    .height(56)
    .padding({ left: 4, right: 16 })
    .backgroundColor(AppColors.CARD_BG)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  cityCell(city: CityData): void {
    Column() {
      Text(city.name)
        .fontSize(15)
        .fontColor(AppColors.TEXT_MAIN)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(city.pinyin)
        .fontSize(11)
        .fontColor(AppColors.TEXT_LIGHT)
        .margin({ top: 2 })
    }
    .width('100%')
    .padding({ top: 10, bottom: 10, left: 8, right: 8 })
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.setCity(city.name);
    })
  }

  build() {
    NavDestination() {
      Column() {
        this.topBar()

        Row() {
          Text('🔍')
            .fontSize(15)
            .margin({ right: 6 })
          TextInput({ text: this.searchText, placeholder: '筛选城市名或拼音' })
            .fontSize(14)
            .placeholderColor(AppColors.TEXT_LIGHT)
            .backgroundColor(Color.Transparent)
            .layoutWeight(1)
            .height(38)
            .padding(0)
            .onChange((value: string) => {
              this.searchText = value;
              this.applyFilter();
            })
        }
        .width('100%')
        .padding({ left: 12, right: 12 })
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(19)
        .border({ width: 1, color: AppColors.DIVIDER })
        .alignItems(VerticalAlign.Center)

        if (!this.searching) {
          Column() {
            Row() {
              Text('📍')
                .fontSize(16)
                .margin({ right: 6 })
              Column() {
                Text(`当前定位：${this.locationText()}`)
                  .fontSize(14)
                  .fontColor(AppColors.TEXT_MAIN)
                Text(`当前使用城市：${this.currentCity}`)
                  .fontSize(12)
                  .fontColor(AppColors.TEXT_GRAY)
                  .margin({ top: 3 })
                if (this.locatedCity.length === 0 && !this.locating) {
                  Text('可直接在上方筛选框输入城市名或拼音')
                    .fontSize(11)
                    .fontColor(AppColors.PRIMARY)
                    .margin({ top: 3 })
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              if (this.locatedCity.length > 0 && this.locatedCity !== this.currentCity) {
                Text('设为当前城市')
                  .fontSize(13)
                  .fontColor(AppColors.PRIMARY)
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .backgroundColor(AppColors.TAG_BG)
                  .borderRadius(6)
                  .onClick(() => {
                    this.setCity(this.locatedCity);
                  })
              } else if (this.locatedCity.length === 0 && !this.locating) {
                Text('重试')
                  .fontSize(13)
                  .fontColor(AppColors.PRIMARY)
                  .padding({ left: 10, right: 10, top: 6, bottom: 6 })
                  .backgroundColor(AppColors.TAG_BG)
                  .borderRadius(6)
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .padding(14)
          .backgroundColor(AppColors.CARD_BG)
          .borderRadius(12)
          .margin({ top: 12 })
          .onClick(() => {
            this.retryLocate();
          })
        }

        Stack({ alignContent: Alignment.End }) {
          if (this.source.totalCount() === 0) {
            Column() {
              Text('没有找到匹配的城市')
                .fontSize(14)
                .fontColor(AppColors.TEXT_GRAY)
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          } else {
            List({ scroller: this.listScroller }) {
              LazyForEach(this.source, (item: CityRowItem, index: number) => {
                ListItem() {
                  if (item.type === 'header') {
                    Text(item.letter)
                      .fontSize(13)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(AppColors.TEXT_SECOND)
                      .width('100%')
                      .padding({ left: 8, top: 12, bottom: 6 })
                      .backgroundColor(AppColors.PAGE_BG)
                  } else if (item.type === 'pair') {
                    Row() {
                      if (item.left !== undefined) {
                        this.cityCell(item.left)
                      }
                      if (item.right !== undefined) {
                        this.cityCell(item.right)
                      }
                    }
                    .width('100%')
                  } else {
                    Row() {
                      if (item.left !== undefined) {
                        this.cityCell(item.left)
                      }
                    }
                    .width('100%')
                    .backgroundColor(AppColors.CARD_BG)
                    .padding({ left: 8, right: 8 })
                  }
                }
              }, (item: CityRowItem, index: number) => this.rowKey(item, index))
            }
            .width('100%')
            .height('100%')
            .padding({ left: 12, right: this.searching ? 24 : 48 })
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
            .onScroll((offset: number) => {
              this.updateScrollRatio(offset);
            })

            if (!this.searching) {
              AlphabetIndexer({ arrayValue: this.letters, selected: this.selectedLetter })
                .color(AppColors.TEXT_GRAY)
                .selectedColor(Color.White)
                .selectedBackgroundColor(AppColors.PRIMARY)
                .popupColor(AppColors.PRIMARY)
                .font({ size: 11 })
                .selectedFont({ size: 11, weight: FontWeight.Bold })
                .itemSize(18)
                .margin({ right: 2, top: 8, bottom: 8 })
                .onSelect((index: number) => {
                  this.selectedLetter = index;
                  if (index >= 0 && index < this.headerIndexes.length) {
                    this.listScroller.scrollToIndex(this.headerIndexes[index]);
                    this.scrollRatio = this.rowCount > 0 ? this.headerIndexes[index] / Math.max(1, this.rowCount - 1) : 0;
                  }
                })
            }
            if (!this.searching && this.rowCount > 4) {
              this.scrollBarOverlay()
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
        .margin({ top: 8 })
        .onAreaChange((oldValue: Area, newValue: Area) => {
          const h: number = Number(newValue.height);
          if (h > 100) {
            this.listHeight = h;
          }
        })
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16 })
      .backgroundColor(AppColors.PAGE_BG)
    }
    .hideTitleBar(true)
    .backgroundColor(AppColors.PAGE_BG)
  }
}