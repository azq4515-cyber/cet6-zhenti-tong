import { promptAction } from '@kit.ArkUI';
import { AppColors, StorageKeys } from '../common/Constants';
import { OptionItem, PaperRouteParam } from '../model/Paper';
import { WrongQuestionItem } from '../model/StudyModels';
import { StudyService } from '../service/StudyService';

/**
 * 错题本页面：展示练习交卷后收录的错题，附本地拼装的错题讲评；
 * 点击题目可回到对应试卷与模块页签，也可移出错题本。
 */
@Component
export struct WrongBookPage {
  pageStack: NavPathStack = new NavPathStack();
  @StorageLink(StorageKeys.STUDY_VERSION) @Watch('reload') studyVersion: number = 0;
  @State items: WrongQuestionItem[] = [];

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    this.items = StudyService.getWrongList();
  }

  private openItem(item: WrongQuestionItem): void {
    const param: PaperRouteParam = {
      year: item.year,
      month: item.month,
      volume: item.volume,
      tab: item.module === '听力' ? 1 : 2
    };
    this.pageStack.pushPath({ name: 'PaperDetail', param: param });
  }

  private removeItem(item: WrongQuestionItem): void {
    StudyService.removeWrong(item.paperKey, item.number);
    this.reload();
    promptAction.showToast({ message: '已移出错题本', duration: 1200 });
  }

  private displayStem(item: WrongQuestionItem): string {
    if (item.stem.length > 0) {
      return item.stem;
    }
    return '（听力选择题）';
  }

  private optionText(item: WrongQuestionItem, label: string): string {
    const opt: OptionItem | undefined = item.options.find((o: OptionItem) => o.label === label);
    return opt !== undefined ? opt.text : '';
  }

  private selectedLine(item: WrongQuestionItem): string {
    if (item.selected.length === 0) {
      return '你的作答：未作答';
    }
    const text: string = this.optionText(item, item.selected);
    return text.length > 0 ? `你的作答：${item.selected}. ${text}` : `你的作答：${item.selected}`;
  }

  private answerLine(item: WrongQuestionItem): string {
    const text: string = this.optionText(item, item.answer);
    return text.length > 0 ? `正确答案：${item.answer}. ${text}` : `正确答案：${item.answer}`;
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
      Text('错题本')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
      Blank()
      Text(`共 ${this.items.length} 道`)
        .fontSize(13)
        .fontColor(AppColors.TEXT_GRAY)
        .padding({ right: 8 })
    }
    .width('100%')
    .height(56)
    .padding({ left: 4, right: 12 })
    .backgroundColor(AppColors.CARD_BG)
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  wrongCard(item: WrongQuestionItem): void {
    Column() {
      Row() {
        Text(item.module)
          .fontSize(11)
          .fontColor(AppColors.PRIMARY)
          .backgroundColor(AppColors.TAG_BG)
          .borderRadius(4)
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
        Text(`${item.paperTitle} · 第 ${item.number} 题`)
          .fontSize(13)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
          .margin({ left: 8 })
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('移除')
          .fontSize(12)
          .fontColor(AppColors.ANSWER_RED)
          .padding({ left: 8, right: 2, top: 4, bottom: 4 })
          .onClick(() => {
            this.removeItem(item);
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      Text(item.sectionTitle)
        .fontSize(11)
        .fontColor(AppColors.TEXT_LIGHT)
        .width('100%')
        .margin({ top: 4 })

      Text(this.displayStem(item))
        .fontSize(15)
        .fontColor(AppColors.TEXT_MAIN)
        .lineHeight(23)
        .width('100%')
        .margin({ top: 8 })

      Text(this.selectedLine(item))
        .fontSize(13)
        .fontColor(AppColors.ANSWER_RED)
        .lineHeight(20)
        .width('100%')
        .margin({ top: 8 })

      Text(this.answerLine(item))
        .fontSize(13)
        .fontColor(AppColors.SUCCESS)
        .lineHeight(20)
        .width('100%')
        .margin({ top: 2 })

      Column() {
        Text('本地讲评')
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.PRIMARY)
          .width('100%')
        Text(StudyService.buildComment(item))
          .fontSize(12)
          .fontColor(AppColors.TEXT_SECOND)
          .lineHeight(19)
          .width('100%')
          .margin({ top: 4 })
      }
      .width('100%')
      .padding(10)
      .backgroundColor('#F6F8FC')
      .borderRadius(8)
      .margin({ top: 10 })
      .alignItems(HorizontalAlign.Start)

      Text('查看原题 ›')
        .fontSize(12)
        .fontColor(AppColors.PRIMARY)
        .width('100%')
        .textAlign(TextAlign.End)
        .margin({ top: 8 })
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppColors.CARD_BG)
    .borderRadius(12)
    .alignItems(HorizontalAlign.Start)
    .onClick(() => {
      this.openItem(item);
    })
  }

  build() {
    NavDestination() {
      Column() {
        this.topBar()
        if (this.items.length === 0) {
          Column() {
            Text('📕')
              .fontSize(52)
            Text('错题本还是空的')
              .fontSize(16)
              .fontColor(AppColors.TEXT_SECOND)
              .margin({ top: 16 })
            Text('在试卷详情页切换到“练习模式”作答并交卷，答错的题目会自动收录到这里')
              .fontSize(13)
              .fontColor(AppColors.TEXT_GRAY)
              .lineHeight(20)
              .textAlign(TextAlign.Center)
              .width('80%')
              .margin({ top: 8 })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
        } else {
          List({ space: 12 }) {
            ForEach(this.items, (item: WrongQuestionItem) => {
              ListItem() {
                this.wrongCard(item)
              }
            }, (item: WrongQuestionItem) => `${item.paperKey}-${item.number}-${item.addedAt}`)
          }
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 16, right: 16, top: 12, bottom: 24 })
          .scrollBar(BarState.Off)
          .edgeEffect(EdgeEffect.Spring)
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.PAGE_BG)
    }
    .hideTitleBar(true)
    .backgroundColor(AppColors.PAGE_BG)
  }
}