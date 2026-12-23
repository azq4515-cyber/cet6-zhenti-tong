import { AppColors } from '../common/Constants';
import { WordBookPanel } from '../view/WordBookPanel';

/**
 * 生词本独立页面：顶部栏 + 生词本列表组件。
 */
@Component
export struct WordBookPage {
  pageStack: NavPathStack = new NavPathStack();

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
      Text('生词本')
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

  build() {
    NavDestination() {
      Column() {
        this.topBar()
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
    .hideTitleBar(true)
    .backgroundColor(AppColors.PAGE_BG)
  }
}