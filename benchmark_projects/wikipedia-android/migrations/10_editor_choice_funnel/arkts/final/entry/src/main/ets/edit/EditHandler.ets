/*
 * Port of edit/EditHandler.kt (r/50610): handles the page's edit pencils (JavaScript bridge messages). The popup menu
 * anchored at the touch point becomes a PopupMenu shown through the DialogHost leaf.
 */
import { InvokeSource } from '../Constants';
import { Page } from '../page/Page';
import { PageTitle } from '../page/PageTitle';
import { PopupMenu } from '../views/Dialogs';

/** The parts of PageFragment the handler talks to. */
export interface EditHandlerFragment {
  title(): PageTitle | null;
  onRequestEditSection(sectionId: number, sectionAnchor: string | null, title: PageTitle, highlightText: string | null): void;
  verifyBeforeEditingDescription(text: string | null, invokeSource: string): void;
  dismissEditHandlerMenu(title: PageTitle | null): void;
}

export class DescriptionEditUtil {
  static isEditAllowed(page: Page): boolean {
    return page.descriptionEditable;
  }
}

export class EditHandler {
  static readonly TYPE_EDIT_SECTION: string = 'edit_section';
  static readonly TYPE_ADD_TITLE_DESCRIPTION: string = 'add_title_description';
  private static readonly PAYLOAD_SECTION_ID: string = 'sectionId';
  static readonly MENU_EDIT_DESCRIPTION: string = 'menu_page_header_edit_description';
  static readonly MENU_EDIT_LEAD_SECTION: string = 'menu_page_header_edit_lead_section';
  static readonly RESULT_REFRESH_PAGE: number = 1;

  private fragment: EditHandlerFragment;
  private currentPage: Page | null = null;
  private menuItemClick: boolean = false;

  constructor(fragment: EditHandlerFragment) {
    this.fragment = fragment;
  }

  onMessage(messageType: string, messagePayload: Record<string, Object> | null): void {
    const it = this.currentPage;
    if (it === null) {
      return;
    }
    if (messageType === EditHandler.TYPE_EDIT_SECTION) {
      const raw = messagePayload !== null ? messagePayload[EditHandler.PAYLOAD_SECTION_ID] : undefined;
      const sectionId = typeof raw === 'number' ? raw : 0;
      if (sectionId === 0 && DescriptionEditUtil.isEditAllowed(it) && it.isArticle) {
        const menu = new PopupMenu([EditHandler.MENU_EDIT_DESCRIPTION, EditHandler.MENU_EDIT_LEAD_SECTION]);
        menu.setOnMenuItemClickListener((item: string): boolean => this.onMenuItemClick(item));
        menu.setOnDismissListener(() => {
          if (!this.menuItemClick) {
            this.fragment.dismissEditHandlerMenu(this.fragment.title());
          }
        });
        menu.show();
      } else {
        this.startEditingSection(sectionId, null);
      }
    } else if (messageType === EditHandler.TYPE_ADD_TITLE_DESCRIPTION && DescriptionEditUtil.isEditAllowed(it)) {
      this.fragment.verifyBeforeEditingDescription(null, InvokeSource.PAGE_DESCRIPTION_CTA);
    }
  }

  private onMenuItemClick(item: string): boolean {
    if (item === EditHandler.MENU_EDIT_DESCRIPTION) {
      this.fragment.verifyBeforeEditingDescription(null, InvokeSource.PAGE_EDIT_PENCIL);
      this.menuItemClick = true;
    } else if (item === EditHandler.MENU_EDIT_LEAD_SECTION) {
      this.startEditingSection(0, null);
      this.menuItemClick = true;
    } else {
      this.menuItemClick = false;
    }
    return this.menuItemClick;
  }

  setPage(page: Page | null): void {
    if (page !== null) {
      this.currentPage = page;
    }
  }

  startEditingSection(sectionID: number, highlightText: string | null): void {
    const it = this.currentPage;
    if (it === null) {
      return;
    }
    if (sectionID < 0 || sectionID >= it.sections.length) {
      return;
    }
    this.fragment.onRequestEditSection(it.sections[sectionID].id, it.sections[sectionID].anchor, it.title, highlightText);
  }

  startEditingArticle(): void {
    const it = this.currentPage;
    if (it !== null) {
      this.fragment.onRequestEditSection(-1, null, it.title, null);
    }
  }
}
