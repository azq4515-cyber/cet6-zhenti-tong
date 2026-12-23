import { AppColors } from '../common/Constants';

/**
 * 首页试卷卡片：显示试卷名称、“最新”标签、收藏星标、学习进度徽标与“查看详情 ›”。
 */
@Component
export struct PaperCard {
  @Prop title: string = '';
  @Prop subtitle: string = '大学英语六级真题';
  @Prop isLatest: boolean = false;
  @Prop selected: boolean = false;
  @Prop favorite: boolean = false;
  @Prop progressText: string = '';
  onTap: () => void = () => {
  };
  onToggleFavorite: () => void = () => {
  };

  build() {
    Row() {
      Column() {
        Row() {
          Text(this.title)
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppColors.TEXT_MAIN)
          if (this.isLatest) {
            Text('最新')
              .fontSize(11)
              .fontColor(AppColors.PRIMARY)
              .padding({ left: 6, right: 6, top: 2, bottom: 2 })
              .backgroundColor(AppColors.TAG_BG)
              .borderRadius(4)
              .margin({ left: 8 })
          }
        }
        .alignItems(VerticalAlign.Center)

        Text(this.subtitle)
          .fontSize(12)
          .fontColor(AppColors.TEXT_GRAY)
          .margin({ top: 6 })

        if (this.progressText.length > 0) {
          Text(this.progressText)
            .fontSize(11)
            .fontColor(AppColors.PRIMARY)
            .padding({ left: 6, right: 6, top: 2, bottom: 2 })
            .backgroundColor(AppColors.TAG_BG)
            .borderRadius(4)
            .margin({ top: 6 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Column() {
        Text(this.favorite ? '★' : '☆')
          .fontSize(22)
          .fontColor(this.favorite ? AppColors.STAR : AppColors.TEXT_LIGHT)
          .padding({ left: 12, right: 2, top: 2, bottom: 6 })
          .onClick(() => {
            this.onToggleFavorite();
          })
        Text('查看详情 ›')
          .fontSize(13)
          .fontColor(AppColors.PRIMARY)
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding(16)
    .backgroundColor(this.selected ? '#F3F7FF' : AppColors.CARD_BG)
    .borderRadius(12)
    .border({ width: this.selected ? 2 : 0, color: AppColors.PRIMARY })
    .shadow({ radius: 10, color: '#0D000000', offsetX: 0, offsetY: 2 })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.onTap();
    })
  }
}