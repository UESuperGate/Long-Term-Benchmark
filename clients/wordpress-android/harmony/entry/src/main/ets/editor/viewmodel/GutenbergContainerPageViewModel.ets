@ObservedV2
export class GutenbergContainerPageViewModel {
  @Trace title: string = '';
  @Trace content: string = '';
  @Trace htmlMode: boolean = false;
  @Trace canUndo: boolean = false;
  @Trace canRedo: boolean = false;

  setTitle(value: string): void { this.title = value; }
  setContent(value: string): void { this.content = value; }

  toggleHtmlMode(): void {
    this.htmlMode = !this.htmlMode;
  }

  handleHostBack(): boolean {
    return this.htmlMode;
  }
}
