import { AppColors } from '../../common/Constants';
import { WritingData } from '../../model/Paper';
import { WordText } from '../WordText';
import { TranslationBlock } from '../TranslationBlock';

/**
 * 写作模块：题目要求、作文题目、参考范文，均支持查词与译文。
 */
@Component
export struct WritingView {
  @Prop writing: WritingData = { direction: '', topic: '', sample: '' };
  @Prop source: string = '';

  build() {
    Column() {
      Text('题目要求')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
        .width('100%')
        .margin({ bottom: 8 })
      WordText({
        text: this.writing.direction,
        paragraphId: `${this.source}-writing-direction`,
        source: this.source
      })
      TranslationBlock({ text: this.writing.directionZh ?? '' })

      Text('作文题目')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.TEXT_MAIN)
        .width('100%')
        .margin({ top: 20, bottom: 8 })
      WordText({
        text: this.writing.topic,
        paragraphId: `${this.source}-writing-topic`,
        source: this.source
      })
      TranslationBlock({ text: this.writing.topicZh ?? '' })

      if (this.writing.sample.length > 0) {
        Text('参考范文')
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
          .width('100%')
          .margin({ top: 20, bottom: 8 })
        WordText({
          text: this.writing.sample,
          paragraphId: `${this.source}-writing-sample`,
          source: this.source
        })
        TranslationBlock({ text: this.writing.sampleZh ?? '' })
        if (this.writing.sampleSource === 'public') {
          Text('范文来源：公开参考范文')
            .fontSize(12)
            .fontColor(AppColors.TEXT_LIGHT)
            .width('100%')
            .margin({ top: 8 })
        }
      }
    }
    .width('100%')
    .padding(16)
    .backgroundColor(AppColors.CARD_BG)
    .borderRadius(12)
    .alignItems(HorizontalAlign.Start)
  }
}