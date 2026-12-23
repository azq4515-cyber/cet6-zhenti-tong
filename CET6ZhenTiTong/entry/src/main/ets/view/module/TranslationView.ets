import { AppColors, StorageKeys } from '../../common/Constants';
import { TranslationData } from '../../model/Paper';
import { WordText } from '../WordText';
import { TranslationBlock } from '../TranslationBlock';

/**
 * 翻译模块：题目要求、中文原文（不可点词）、英文参考译文（可点词，随译文开关显示）。
 */
@Component
export struct TranslationView {
  @Prop translation: TranslationData = { direction: '', source: '', target: '' };
  @Prop source: string = '';
  @StorageLink(StorageKeys.SHOW_TRANSLATION) showTranslation: boolean = false;

  build() {
    Column() {
      Text('题目要求')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
        .width('100%')
        .margin({ bottom: 8 })
      WordText({
        text: this.translation.direction,
        paragraphId: `${this.source}-trans-direction`,
        source: this.source
      })
      TranslationBlock({ text: this.translation.directionZh ?? '' })

      Text('中文原文')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
        .width('100%')
        .margin({ top: 20, bottom: 8 })
      Text(this.translation.source)
        .fontSize(16)
        .fontColor(AppColors.TEXT_MAIN)
        .lineHeight(28)
        .width('100%')

      if (this.showTranslation && this.translation.target.length > 0) {
        Text('英文参考译文')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
          .width('100%')
          .margin({ top: 20, bottom: 8 })
        WordText({
          text: this.translation.target,
          paragraphId: `${this.source}-trans-target`,
          source: this.source
        })
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColors.CARD_BG)
    .borderRadius(12)
    .alignItems(HorizontalAlign.Start)
  }
}