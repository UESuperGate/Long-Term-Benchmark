/*
 * Stand-ins for MaterialAlertDialogBuilder and PopupMenu: production code builds them and shows them through the
 * DialogHost leaf; the owner answers them on behalf of the user.
 */
import { WikipediaApp } from '../WikipediaApp';
import { ShownDialog } from '../sdk/Sdk';

export type DialogListener = (dialog: AlertDialog) => void;

export class AlertDialog implements ShownDialog {
  title: string | null;
  message: string | null;
  positiveButton: string | null;
  negativeButton: string | null;
  private onPositive: DialogListener | null;
  private onNegative: DialogListener | null;

  constructor(title: string | null, message: string | null, positiveButton: string | null, negativeButton: string | null,
    onPositive: DialogListener | null, onNegative: DialogListener | null) {
    this.title = title;
    this.message = message;
    this.positiveButton = positiveButton;
    this.negativeButton = negativeButton;
    this.onPositive = onPositive;
    this.onNegative = onNegative;
  }

  dialogKind(): string {
    return 'alert';
  }

  clickPositive(): void {
    if (this.onPositive !== null) {
      this.onPositive(this);
    } else {
      this.dismiss();
    }
  }

  clickNegative(): void {
    if (this.onNegative !== null) {
      this.onNegative(this);
    } else {
      this.dismiss();
    }
  }

  dismiss(): void {
    WikipediaApp.instance().dialogs.dismiss(this);
  }
}

export class MaterialAlertDialogBuilder {
  private title: string | null = null;
  private message: string | null = null;
  private positive: string | null = null;
  private positiveListener: DialogListener | null = null;
  private negative: string | null = null;
  private negativeListener: DialogListener | null = null;

  setTitle(title: string): MaterialAlertDialogBuilder {
    this.title = title;
    return this;
  }

  setMessage(message: string): MaterialAlertDialogBuilder {
    this.message = message;
    return this;
  }

  setPositiveButton(text: string, listener: DialogListener | null): MaterialAlertDialogBuilder {
    this.positive = text;
    this.positiveListener = listener;
    return this;
  }

  setNegativeButton(text: string, listener: DialogListener | null): MaterialAlertDialogBuilder {
    this.negative = text;
    this.negativeListener = listener;
    return this;
  }

  show(): AlertDialog {
    const dialog = new AlertDialog(this.title, this.message, this.positive, this.negative, this.positiveListener,
      this.negativeListener);
    WikipediaApp.instance().dialogs.show(dialog);
    return dialog;
  }
}

export type MenuItemClickListener = (item: string) => boolean;
export type DismissListener = () => void;

/** PopupMenu: clicking an item calls the click listener and then dismisses the menu. */
export class PopupMenu implements ShownDialog {
  items: string[];
  private clickListener: MenuItemClickListener | null = null;
  private dismissListener: DismissListener | null = null;

  constructor(items: string[]) {
    this.items = items;
  }

  dialogKind(): string {
    return 'popup';
  }

  setOnMenuItemClickListener(listener: MenuItemClickListener): void {
    this.clickListener = listener;
  }

  setOnDismissListener(listener: DismissListener): void {
    this.dismissListener = listener;
  }

  show(): void {
    WikipediaApp.instance().dialogs.show(this);
  }

  clickItem(item: string): void {
    if (this.clickListener !== null) {
      this.clickListener(item);
    }
    this.dismiss();
  }

  dismiss(): void {
    WikipediaApp.instance().dialogs.dismiss(this);
    if (this.dismissListener !== null) {
      this.dismissListener();
    }
  }
}
