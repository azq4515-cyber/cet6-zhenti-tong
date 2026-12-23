import { AppColors, StorageKeys } from '../../common/Constants';
import { OptionItem, Passage, Question, ReadingData, ReadingSection } from '../../model/Paper';
import { WordText } from '../WordText';
import { TranslationBlock } from '../TranslationBlock';
import { QuestionItem } from '../QuestionItem';

/**
 * 阅读模块：选词填空、段落匹配、仔细阅读三部分。
 */
@Component
export struct ReadingView {
  @Prop reading: ReadingData = { sections: [] };
  @Prop source: string = '';
  @Prop practiceMode: boolean = false;
  @Prop submitted: boolean = false;
  @Prop answers: string[] = [];
  onSelectAnswer: (number: number, label: string) => void = () => {
  };
  @StorageLink(StorageKeys.SHOW_TRANSLATION) showTranslation: boolean = false;

  private selectedOf(number: number): string {
    return this.answers.length > number ? this.answers[number] : '';
  }

  private buildAnswerLine(questions: Question[]): string {
    const parts: string[] = [];
    questions.forEach((q: Question) => {
      if (q.answer.length > 0) {
        parts.push(`${q.number} ${q.answer}`);
      }
    });
    return parts.join('    ');
  }

  private sectionSubtitle(type: string): string {
    if (type === 'bankedCloze') {
      return '选词填空';
    }
    if (type === 'matching') {
      return '段落匹配';
    }
    return '仔细阅读';
  }

  build() {
    Column() {
      if (this.reading.sections.length === 0) {
        Text('暂无阅读内容')
          .fontSize(14)
          .fontColor(AppColors.TEXT_GRAY)
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 30, bottom: 30 })
      }
      ForEach(this.reading.sections, (section: ReadingSection, sIndex: number) => {
        Column() {
          Row() {
            Text(section.title)
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.TEXT_MAIN)
            Text(this.sectionSubtitle(section.type))
              .fontSize(12)
              .fontColor(AppColors.PRIMARY)
              .padding({ left: 8, right: 8, top: 2, bottom: 2 })
              .backgroundColor(AppColors.TAG_BG)
              .borderRadius(4)
              .margin({ left: 10 })
          }
          .alignItems(VerticalAlign.Center)
          .width('100%')

          if (section.direction.length > 0) {
            Column() {
              WordText({
                text: section.direction,
                paragraphId: `${this.source}-read-dir-${sIndex}`,
                source: this.source
              })
              TranslationBlock({ text: section.directionZh ?? '' })
            }
            .width('100%')
            .margin({ top: 8 })
          }

          // 选词填空：备选词库
          if (section.type === 'bankedCloze' && section.wordBank !== undefined) {
            Text('备选词')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.TEXT_MAIN)
              .width('100%')
              .margin({ top: 14, bottom: 6 })
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(section.wordBank, (word: OptionItem, wIndex: number) => {
                Column() {
                  Row() {
                    Text(`${word.label})`)
                      .fontSize(14)
                      .fontColor(AppColors.TEXT_SECOND)
                      .margin({ right: 2 })
                    WordText({
                      text: word.text,
                      paragraphId: `${this.source}-read-${sIndex}-wb-${wIndex}`,
                      source: this.source
                    })
                      .layoutWeight(1)
                  }
                  .alignItems(VerticalAlign.Top)

                  if (this.showTranslation && word.textZh !== undefined && word.textZh.length > 0) {
                    Text(word.textZh)
                      .fontSize(12)
                      .fontColor(AppColors.TEXT_GRAY)
                      .lineHeight(17)
                      .margin({ top: 2 })
                  }
                }
                .width('33%')
                .padding({ top: 4, bottom: 4, right: 4 })
                .alignItems(HorizontalAlign.Start)
              }, (word: OptionItem) => `${section.type}-${word.label}`)
            }
            .width('100%')
          }

          // 文章标题（段落匹配）
          if (section.passageTitle !== undefined && section.passageTitle.length > 0) {
            Text(section.passageTitle)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.TEXT_MAIN)
              .width('100%')
              .margin({ top: 14, bottom: 4 })
          }

          // 正文段落
          ForEach(section.passages, (passage: Passage, pIndex: number) => {
            Column() {
              if (passage.title !== undefined && passage.title.length > 0) {
                Text(passage.title)
                  .fontSize(15)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppColors.TEXT_MAIN)
                  .width('100%')
                  .margin({ bottom: 6 })
              }
              WordText({
                text: passage.text,
                paragraphId: `${this.source}-read-${sIndex}-p-${pIndex}`,
                source: this.source
              })
              TranslationBlock({ text: passage.textZh ?? '' })
            }
            .width('100%')
            .margin({ top: 10 })
            .alignItems(HorizontalAlign.Start)
          }, (passage: Passage, pIndex: number) => `${sIndex}-${pIndex}`)

          // 选词填空 / 段落匹配：答案合并一行
          if (section.type !== 'carefulReading') {
            if (this.buildAnswerLine(section.questions).length > 0) {
              Column() {
                Text('参考答案')
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppColors.TEXT_MAIN)
                  .width('100%')
                  .margin({ bottom: 6 })
                Text(this.buildAnswerLine(section.questions))
                  .fontSize(14)
                  .fontColor(AppColors.ANSWER_RED)
                  .lineHeight(22)
                  .width('100%')
              }
              .width('100%')
              .padding(10)
              .backgroundColor('#FFF8F8')
              .borderRadius(8)
              .margin({ top: 14 })
              .alignItems(HorizontalAlign.Start)
            }
          }

          // 段落匹配题干 / 仔细阅读题目
          if (section.type === 'matching') {
            Text('题目')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.TEXT_MAIN)
              .width('100%')
              .margin({ top: 16, bottom: 2 })
            ForEach(section.questions, (question: Question) => {
              Column() {
                Row() {
                  Text(`${question.number}.`)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(AppColors.TEXT_MAIN)
                    .margin({ right: 6 })
                  WordText({
                    text: question.stem,
                    paragraphId: `${this.source}-read-${sIndex}-q-${question.number}`,
                    source: this.source
                  })
                    .layoutWeight(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Top)
                TranslationBlock({ text: question.stemZh ?? '' })
              }
              .width('100%')
              .padding({ top: 8, bottom: 8 })
            }, (question: Question) => `${sIndex}-mq-${question.number}`)
          }

          if (section.type === 'carefulReading') {
            ForEach(section.questions, (question: Question) => {
              QuestionItem({
                question: question,
                paragraphId: `${this.source}-read-${sIndex}-q-${question.number}`,
                source: this.source,
                practiceMode: this.practiceMode,
                submitted: this.submitted,
                selected: this.selectedOf(question.number),
                onSelectAnswer: (label: string) => {
                  this.onSelectAnswer(question.number, label);
                }
              })
            }, (question: Question) => `${sIndex}-cq-${question.number}`)
          }
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .margin({ top: 12 })
        .alignItems(HorizontalAlign.Start)
      }, (section: ReadingSection, sIndex: number) => `${sIndex}-${section.type}`)
    }
    .width('100%')
  }
}