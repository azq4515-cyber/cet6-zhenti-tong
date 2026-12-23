import { AppColors } from '../../common/Constants';
import { ListeningData, ListeningSection, Passage, Question } from '../../model/Paper';
import { WordText } from '../WordText';
import { TranslationBlock } from '../TranslationBlock';
import { QuestionItem } from '../QuestionItem';
import { AudioPlayer, AudioPlayerController } from '../AudioPlayer';

/**
 * 听力模块：音频播放器 + 各部分题目要求、原文、题目。
 */
@Component
export struct ListeningView {
  @Prop listening: ListeningData = { audioUrl: '', sections: [] };
  @Prop source: string = '';
  @Prop audioController: AudioPlayerController = new AudioPlayerController();
  @Prop practiceMode: boolean = false;
  @Prop submitted: boolean = false;
  @Prop answers: string[] = [];
  onSelectAnswer: (number: number, label: string) => void = () => {
  };

  private selectedOf(number: number): string {
    return this.answers.length > number ? this.answers[number] : '';
  }

  build() {
    Column() {
      AudioPlayer({ audioUrl: this.listening.audioUrl, controller: this.audioController })

      if (this.listening.sections.length === 0) {
        Text('本卷未单独收录听力部分')
          .fontSize(14)
          .fontColor(AppColors.TEXT_GRAY)
          .width('100%')
          .textAlign(TextAlign.Center)
          .margin({ top: 30, bottom: 30 })
      }

      ForEach(this.listening.sections, (section: ListeningSection, sIndex: number) => {
        Column() {
          Text(section.title)
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.TEXT_MAIN)
            .width('100%')

          if (section.direction !== undefined && section.direction.length > 0) {
            Column() {
              WordText({
                text: section.direction,
                paragraphId: `${this.source}-listen-dir-${sIndex}`,
                source: this.source
              })
              TranslationBlock({ text: section.directionZh ?? '' })
            }
            .width('100%')
            .margin({ top: 8 })
          }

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
                paragraphId: `${this.source}-listen-${sIndex}-p-${pIndex}`,
                source: this.source
              })
              TranslationBlock({ text: passage.textZh ?? '' })
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
            .alignItems(HorizontalAlign.Start)
          }, (passage: Passage, pIndex: number) => `${sIndex}-p-${pIndex}`)

          ForEach(section.questions, (question: Question) => {
            QuestionItem({
              question: question,
              paragraphId: `${this.source}-listen-${sIndex}-q-${question.number}`,
              source: this.source,
              practiceMode: this.practiceMode,
              submitted: this.submitted,
              selected: this.selectedOf(question.number),
              onSelectAnswer: (label: string) => {
                this.onSelectAnswer(question.number, label);
              }
            })
          }, (question: Question) => `${sIndex}-q-${question.number}`)
        }
        .width('100%')
        .padding(16)
        .backgroundColor(AppColors.CARD_BG)
        .borderRadius(12)
        .margin({ top: 12 })
        .alignItems(HorizontalAlign.Start)
      }, (section: ListeningSection, sIndex: number) => `${sIndex}-${section.title}`)
    }
    .width('100%')
  }
}