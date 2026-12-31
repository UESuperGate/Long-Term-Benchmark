import { Badge, badgeEquals, isBadgeExpired } from '../../model/SelectFeaturedBadgePage/Badge';

const MIN_CELL_WIDTH_VP = 88;
const CELL_PADDING_VP = 12;
const FADED_ALPHA = 0.5;

@ComponentV2
struct BadgeCell {
  @Param badge: Badge = {
    id: '',
    category: 'donor',
    name: '',
    description: '',
    imageUrl: '',
    imageDensity: '',
    expirationTimestamp: 0,
    visible: true,
    duration: 0
  };
  @Param isSelectable: boolean = false;
  @Param isSelected: boolean = false;
  @Param isFaded: boolean = false;
  @Param cellWidth: number = MIN_CELL_WIDTH_VP;
  @Param onCellTap: () => void = () => {};
  @BuilderParam badgeImage: (badge: Badge) => void = this.defaultBadgeImage;

  @Builder
  defaultBadgeImage(_badge: Badge): void {
    Circle()
      .width(64)
      .height(64)
      .fill($r('app.color.signal_colorSurface5'))
  }

  build() {
    Column({ space: 0 }) {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          this.badgeImage(this.badge)
        }
        .width(64)
        .height(64)
        .opacity(this.isFaded ? FADED_ALPHA : 1)

        if (this.isSelected) {
          Stack({ alignContent: Alignment.TopEnd }) {
            Circle()
              .width(25)
              .height(25)
              // THEME-FIXED: BadgeGrid.kt:175 Color.White in both light and dark check ring
              .fill($r('app.color.signal_colorBackground'))
              .shadow({ radius: 4, color: $r('app.color.design_fab_shadow_mid_color') })
            Stack({ alignContent: Alignment.Center }) {
              Circle()
                .width(22)
                .height(22)
                .fill($r('app.color.signal_light_colorPrimary'))
              Image($r('app.media.symbol_check_compact_bold_16'))
                .width(16)
                .height(16)
                .fillColor($r('app.color.signal_colorOnPrimary'))
            }
          }
          .width('100%')
          .height('100%')
        }
      }
      .width(64)
      .height(64)

      Text(this.badge.name)
        .fontSize(12)
        .fontColor($r('app.color.signal_colorOnSurface'))
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 6 })
        .constraintSize({ minHeight: 32 })
    }
    .width(this.cellWidth)
    .padding({ left: CELL_PADDING_VP, right: CELL_PADDING_VP, bottom: 16 })
    .alignItems(HorizontalAlign.Center)
    .onClick(() => this.onCellTap())
  }
}

@ComponentV2
export struct BadgeGrid {
  @Param badges: Badge[] = [];
  @Param selectedBadge: Badge | null = null;
  @Param fadedBadgeId: string | null = null;
  @Param onBadgeClick: (badge: Badge) => void = (_badge: Badge) => {};
  @BuilderParam badgeImage: (badge: Badge) => void = this.defaultBadgeImage;
  @Local private cellWidthVp: number = MIN_CELL_WIDTH_VP;

  @Builder
  defaultBadgeImage(_badge: Badge): void {
    Circle()
      .width(64)
      .height(64)
      .fill($r('app.color.signal_colorSurface5'))
  }

  private updateCellWidth(containerWidthVp: number): void {
    let longestWordWidth = 0;
    for (const badge of this.badges) {
      const words = badge.name.split(' ');
      for (const word of words) {
        longestWordWidth = Math.max(longestWordWidth, word.length * 7);
      }
    }
    const fromText = longestWordWidth + CELL_PADDING_VP * 2;
    const candidate = Math.max(MIN_CELL_WIDTH_VP, fromText);
    this.cellWidthVp = Math.min(candidate, containerWidthVp > 0 ? containerWidthVp : candidate);
  }

  build() {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center, alignItems: ItemAlign.Start }) {
      ForEach(this.badges, (badge: Badge) => {
        BadgeCell({
          badge,
          isSelectable: this.selectedBadge !== null,
          isSelected: badgeEquals(badge, this.selectedBadge),
          isFaded: isBadgeExpired(badge) || (this.fadedBadgeId !== null && badge.id === this.fadedBadgeId),
          cellWidth: this.cellWidthVp,
          onCellTap: () => this.onBadgeClick(badge),
          badgeImage: this.badgeImage
        })
      }, (badge: Badge) => `${badge.id}:${badge.name}:${badgeEquals(badge, this.selectedBadge)}`)
    }
    .width('100%')
    .onAreaChange((_old, area) => {
      this.updateCellWidth(px2vp(area.width as number));
    })
  }
}