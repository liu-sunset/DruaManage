import { INK } from '../theme/Ink';

@Component
export struct InkHeader {
  @Prop label: string = '';
  pathStack: NavPathStack = new NavPathStack();

  build() {
    Row({ space: 8 }) {
      Button({ type: ButtonType.Normal }) {
        Image($r('app.media.ink_back'))
          .fillColor($r('app.color.brand_ink'))
          .width(34).height(32)
      }
      .backgroundColor(Color.Transparent)
      .width(48).height(48).padding(0).borderRadius(16)
      .accessibilityText('返回上一级')
      .onClick(() => { this.pathStack.pop(true); })
      Text(this.label)
        .fontFamily(INK)
        .fontSize(29).fontColor($r('app.color.brand_ink'))
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .height(56).padding({ left: 14 })
  }
}
