import { AppColors } from '../common/Constants';

export interface DropdownOption {
  label: string;
  enabled: boolean;
}

/**
 * 下拉选择框：用于首页年/月/卷选择，支持置灰禁用选项。
 */
@Component
export struct DropdownBox {
  @Prop options: DropdownOption[] = [];
  @Prop selectedIndex: number = 0;
  @State open: boolean = false;
  onPick: (index: number) => void = () => {
  };

  private currentLabel(): string {
    if (this.selectedIndex >= 0 && this.selectedIndex < this.options.length) {
      return this.options[this.selectedIndex].label;
    }
    return '';
  }

  @Builder
  menuBuilder(): void {
    Column() {
      ForEach(this.options, (opt: DropdownOption, index: number) => {
        Row() {
          Text(opt.label)
            .fontSize(14)
            .fontColor(opt.enabled ? (index === this.selectedIndex ? AppColors.PRIMARY : AppColors.TEXT_MAIN) : '#C5C9D0')
            .fontWeight(index === this.selectedIndex ? FontWeight.Medium : FontWeight.Normal)
        }
        .width('100%')
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .onClick(() => {
          if (!opt.enabled) {
            return;
          }
          this.open = false;
          this.onPick(index);
        })
      }, (opt: DropdownOption, index: number) => `${opt.label}-${index}`)
    }
    .width(110)
    .padding({ top: 6, bottom: 6 })
    .backgroundColor(AppColors.CARD_BG)
    .borderRadius(8)
    .shadow({ radius: 12, color: '#22000000', offsetX: 0, offsetY: 4 })
  }

  build() {
    Row() {
      Text(this.currentLabel())
        .fontSize(14)
        .fontColor(AppColors.TEXT_MAIN)
        .maxLines(1)
      Text('▾')
        .fontSize(12)
        .fontColor(AppColors.TEXT_GRAY)
        .margin({ left: 6 })
    }
    .height(36)
    .padding({ left: 12, right: 10 })
    .backgroundColor(AppColors.CARD_BG)
    .borderRadius(8)
    .border({ width: 1, color: AppColors.DIVIDER })
    .alignItems(VerticalAlign.Center)
    .onClick(() => {
      this.open = !this.open;
    })
    .bindPopup(this.open, {
      builder: this.menuBuilder,
      placement: Placement.Bottom,
      popupColor: AppColors.CARD_BG,
      enableArrow: false,
      onStateChange: (e: PopupStateChangeParam) => {
        if (!e.isVisible) {
          this.open = false;
        }
      }
    })
  }
}