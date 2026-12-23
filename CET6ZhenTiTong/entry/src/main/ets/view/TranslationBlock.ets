import { AppColors, StorageKeys } from '../common/Constants';

/**
 * 译文块：受全局“译文”开关控制，开启且译文非空时显示。
 */
@Component
export struct TranslationBlock {
  @StorageLink(StorageKeys.SHOW_TRANSLATION) showTranslation: boolean = false;
  @Prop text: string = '';

  build() {
    if (this.showTranslation && this.text.length > 0) {
      Column() {
        Text(this.text)
          .fontSize(14)
          .fontColor(AppColors.TEXT_SECOND)
          .lineHeight(22)
          .width('100%')
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 10, bottom: 10 })
      .backgroundColor('#F0F2F5')
      .borderRadius(8)
      .margin({ top: 8 })
    }
  }
}