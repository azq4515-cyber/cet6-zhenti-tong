import { promptAction } from '@kit.ArkUI';
import { AppColors } from '../common/Constants';
import { OptionItem, Question } from '../model/Paper';
import { WordText } from './WordText';
import { TranslationBlock } from './TranslationBlock';

/**
 * 题目卡片：题号、题干、选项、参考答案；题干与选项均支持点击查词与译文。
 * 练习模式下支持点选作答；交卷后显示对错标记与答案，未交卷前隐藏参考答案。
 */
@Component
export struct QuestionItem {
  @Prop question: Question = { number: 0, stem: '', options: [], answer: '' };
  @Prop paragraphId: string = '';
  @Prop source: string = '';
  /** 是否处于练习作答模式 */
  @Prop practiceMode: boolean = false;
  /** 是否已交卷（仅练习模式有效） */
  @Prop submitted: boolean = false;
  /** 当前选中的选项字母，未作答为空串 */
  @Prop selected: string = '';
  /** 点选选项回调：参数为选项字母 */
  onSelectAnswer: (label: string) => void = () => {
  };

  private isCorrectOption(label: string): boolean {
    return this.practiceMode && this.submitted && label === this.question.answer;
  }

  private isWrongSelected(label: string): boolean {
    return this.practiceMode && this.submitted && label === this.selected && this.selected !== this.question.answer;
  }

  private optionBg(label: string): string {
    if (this.isCorrectOption(label)) {
      return '#EEF9F1';
    }
    if (this.isWrongSelected(label)) {
      return '#FFF1F0';
    }
    return '#00000000';
  }

  private optionBorderColor(label: string): string {
    if (this.isCorrectOption(label)) {
      return AppColors.SUCCESS;
    }
    if (this.isWrongSelected(label)) {
      return AppColors.ANSWER_RED;
    }
    return '#00000000';
  }

  private optionBorderWidth(label: string): number {
    if (this.isCorrectOption(label) || this.isWrongSelected(label)) {
      return 1;
    }
    return 0;
  }

  private resultText(): string {
    if (this.selected.length === 0) {
      return '未作答';
    }
    return this.selected === this.question.answer ? '回答正确' : '回答错误';
  }

  private resultColor(): string {
    if (this.selected.length === 0) {
      return AppColors.WARN;
    }
    return this.selected === this.question.answer ? AppColors.SUCCESS : AppColors.ANSWER_RED;
  }

  build() {
    Column() {
      Row() {
        Text(`${this.question.number}.`)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppColors.TEXT_MAIN)
          .margin({ right: 6 })
        if (this.question.stem.length > 0) {
          WordText({
            text: this.question.stem,
            paragraphId: `${this.paragraphId}-stem`,
            source: this.source
          })
            .layoutWeight(1)
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)

      if (this.question.stemZh !== undefined && this.question.stemZh.length > 0) {
        TranslationBlock({ text: this.question.stemZh })
      }

      ForEach(this.question.options, (opt: OptionItem) => {
        Column() {
          Row() {
            if (this.practiceMode) {
              Text(this.selected === opt.label ? '●' : '○')
                .fontSize(14)
                .fontColor(this.selected === opt.label ? AppColors.PRIMARY : AppColors.TEXT_LIGHT)
                .width(18)
                .textAlign(TextAlign.Center)
            }
            Text(`${opt.label})`)
              .fontSize(15)
              .fontColor(this.practiceMode && this.selected === opt.label ? AppColors.PRIMARY : AppColors.TEXT_SECOND)
              .fontWeight(this.practiceMode && this.selected === opt.label ? FontWeight.Bold : FontWeight.Normal)
              .width(26)
            WordText({
              text: opt.text,
              paragraphId: `${this.paragraphId}-${this.question.number}-${opt.label}`,
              source: this.source
            })
              .layoutWeight(1)
            if (this.practiceMode && this.submitted) {
              if (this.isCorrectOption(opt.label)) {
                Text('✓ 正确')
                  .fontSize(12)
                  .fontColor(AppColors.SUCCESS)
                  .margin({ left: 6 })
              } else if (this.isWrongSelected(opt.label)) {
                Text('✗ 你的选择')
                  .fontSize(12)
                  .fontColor(AppColors.ANSWER_RED)
                  .margin({ left: 6 })
              }
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)

          if (opt.textZh !== undefined && opt.textZh.length > 0) {
            TranslationBlock({ text: opt.textZh })
          }
        }
        .width('100%')
        .margin({ top: 6, left: this.practiceMode ? 0 : 8 })
        .padding({
          left: this.practiceMode ? 4 : 0,
          right: this.practiceMode ? 6 : 0,
          top: this.practiceMode ? 2 : 0,
          bottom: this.practiceMode ? 2 : 0
        })
        .backgroundColor(this.optionBg(opt.label))
        .borderRadius(8)
        .border({ width: this.optionBorderWidth(opt.label), color: this.optionBorderColor(opt.label) })
        .onClick(() => {
          if (!this.practiceMode) {
            return;
          }
          if (this.submitted) {
            promptAction.showToast({ message: '已交卷，可点击右上角“重做”重新作答', duration: 1500 });
            return;
          }
          this.onSelectAnswer(opt.label);
        })
      }, (opt: OptionItem) => `${this.question.number}-${opt.label}`)

      if (this.question.answer.length > 0 && (!this.practiceMode || this.submitted)) {
        Row() {
          Text('参考答案')
            .fontSize(12)
            .fontColor(AppColors.TEXT_GRAY)
            .margin({ right: 6 })
          Text(this.question.answer)
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.ANSWER_RED)
            .padding({ left: 8, right: 8, top: 2, bottom: 2 })
            .backgroundColor('#FFF1F0')
            .borderRadius(4)
          if (this.practiceMode && this.submitted) {
            Text(this.resultText())
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.resultColor())
              .margin({ left: 8 })
          }
        }
        .margin({ top: 10 })
        .alignItems(VerticalAlign.Center)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ top: 10, bottom: 10 })
  }
}