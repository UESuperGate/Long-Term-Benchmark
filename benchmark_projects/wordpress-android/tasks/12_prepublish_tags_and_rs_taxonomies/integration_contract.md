# Integration contract: Pre-publish tags & taxonomies owner

The benchmark observes the app only through the screen owner that already exists in the base project.
Keep its class name, package/import location, constructor, and method signatures. Extend its event
handling and snapshot as described here by wiring them to the real production classes; do not compute
snapshot values in the owner itself.

| Platform | Owner | Location |
|---|---|---|
| Android | `org.wordpress.android.benchmark.PrepublishTagsOwner(context: Context)` | `app/src/main/kotlin/org/wordpress/android/benchmark/PrepublishTagsOwner.kt` |
| ArkTS | `PrepublishTagsOwner(context: common.UIAbilityContext)` | `entry/src/main/ets/benchmark/PrepublishTagsOwner.ets` (imported as `../benchmark/PrepublishTagsOwner`) |

Methods (Android / ArkTS): `mount(given)` configures the site(s), post draft, local cached terms,
network state, virtual clock, and fixture REST server; `dispatch(event)` / `async dispatch(event): Promise<void>`;
`snapshot()`; `effects()`; `invokedMethods()`.

The fixture-backed leaves under `benchmark/sdk` stand in for the REST API (`WpTermsEndpoint`,
`WpPostsEndpoint`), `TaxonomySqlUtils` local DB persistence, network state, analytics tracker, and
the main-thread clock (`MainScheduler`). Do not change them. Production code must reach them through
`org.wordpress.android.sdk` (ArkTS: `sdk/Sdk`) interfaces.

## Events (`name` field)

| Event | Fields | Meaning |
|---|---|---|
| `fetchTerms` | `taxonomy` (`"category"`/`"post_tag"`), optional `siteId` | Dispatch `TaxonomyStore` fetch for site & taxonomy |
| `fetchTermsViaTermsViewModel` | `taxonomy`, optional `siteId` | Load terms through `TermsViewModel` |
| `createTaxonomyTerm` | `taxonomy`, `termName`, optional `parentRemoteId`, optional `siteId` | Create a term via `TaxonomyStore` / REST client |
| `openCategoriesSettings` | optional `siteId` | Start `CategoriesListViewModel` |
| `openCategoryDetail` | `remoteTermId`, optional `siteId` | Start `CategoryDetailViewModel` for a category |
| `deleteCategory` | optional `remoteTermId`, optional `siteId` | Trigger `CategoryDetailViewModel.deleteCategory()` |
| `openTagsSettings` | optional `siteId` | Start `SiteSettingsTagListController` |
| `deleteTag` | `remoteTermId`, optional `siteId` | Trigger tag deletion in `SiteSettingsTagListController` |
| `openTermPicker` | `isCategories`, `selectedIds`, optional `siteId` | Open RS `TermSelectionViewModel` picker |
| `pickerToggleTerm` | `termId` | Toggle selection of a term in picker |
| `pickerSearch` | `query` | Update picker search query |
| `pickerRetry` | – | Retry failed picker load |
| `pickerLoadMore` | – | Legacy manual load-more trigger |
| `pickerOpenAddDialog` | – | Open add-term dialog in picker |
| `pickerConfirmAddTerm` | `termName`, optional `parentId` | Create and select a new term from picker |
| `pickerSave` | – | Confirm and emit `FinishWithSelection` |
| `openPrepublish` | – | Open `PrepublishingViewModel` & `PrepublishingHomeViewModel` |
| `prepublishOpenTags` | – | Navigate to `TAGS` screen and start `PrepublishingTagsViewModel` |
| `prepublishTagsTypeInput` | `text` | Type/paste raw text into tags input (splits on `,`/`\n`) |
| `prepublishTagsAddTag` | `tag` | Add a tag / tap a suggestion in `PrepublishingTagsViewModel` |
| `prepublishTagsRemoveTag` | `tag` | Remove a specific tag chip |
| `prepublishTagsBackspace` | – | Backspace on empty input (`onLastTagRemoved`) |
| `prepublishTagsToolbarBack` | – | Toolbar back from tags screen |
| `prepublishDeviceBack` | – | Device back handled by `PrepublishingViewModel` |
| `prepublishDragDismiss` | – | Drag-dismiss sheet (`onCleared` on tags VM) |
| `prepublishPublish` | – | Tap publish in `PrepublishingHomeViewModel` & sync post |
| `applyPickerSelectionToPost` | optional `syncRemote` | Apply picker selection to `EditPostRepository` |
| `syncPostToServer` | – | Push draft post categories/tags/status to server |
| `serverRespond` / `serverRespondAll` | optional `index` | Deliver pending deferred REST response(s) |
| `serverConfigure` | partial server config fields | Update server failure/response flags mid-scenario |
| `networkChanged` | `available` | Change network connectivity |
| `clockAdvance` | `ms` | Advance virtual `MainScheduler` clock |
| `sequence` | `steps` | Multi-step event sequence |

## Snapshot

```text
{
  "taxonomyStore": {
    "terms": [
      {
        "localId": number,
        "localSiteId": number,
        "remoteTermId": number,
        "taxonomy": string,
        "name": string,
        "parentRemoteId": number
      }
    ],
    "lastFetchError": null | { "type": string, "message": string },
    "lastDeleteError": null | { "type": string, "message": string }
  },
  "categoriesSettings": {
    "status": "IDLE" | "LOADING" | "CONTENT" | "NO_CONNECTION" | "ERROR",
    "categoryIds": [number, ...],
    "categoryNames": [string, ...],
    "deleteStatus": "IDLE" | "IN_PROGRESS" | "SUCCESS" | "FAILURE",
    "deleteMessage": string | null
  },
  "tagsSettings": {
    "isDeleting": boolean,
    "tagNames": [string, ...],
    "lastError": string | null
  },
  "termPicker": null | {
    "isLoading": boolean,
    "isSearching": boolean,
    "isCreating": boolean,
    "error": string | null,
    "searchQuery": string,
    "hasChanges": boolean,
    "selectedIds": [number, ...],
    "terms": [
      { "id": number, "name": string, "level": number, "isSelected": boolean }
    ]
  },
  "prepublish": {
    "currentScreen": "HOME" | "TAGS" | "CLOSED" | null,
    "homeTagsSummary": string | null,
    "homeCategoriesSummary": string | null,
    "tagsScreen": null | {
      "selectedTags": [string, ...],
      "suggestions": [string, ...],
      "currentFilter": string,
      "wereTagsChanged": boolean
    }
  },
  "post": {
    "localPostId": number,
    "remotePostId": number,
    "status": string,
    "categoryIds": [number, ...],
    "tagNames": [string, ...],
    "isSynced": boolean
  }
}
```

## Interactive UI Controls

The launcher `Activity` (Android) and `pages/Index` (ArkTS) must render real interactive controls bound directly to `PrepublishTagsOwner` (`contentDescription` on Android / `.id(...)` on ArkTS) so the evaluator drives every user action via real on-screen touch/input/key events:

| Control ID | Action | Notes |
|---|---|---|
| `wp_open_prepublish` | Open Prepublish sheet (`openPrepublish`) | Always available |
| `prepublish_tags_row` | Open Prepublish Tags (`prepublishOpenTags`) | Shown on Prepublish `HOME` |
| `prepublish_publish_btn` | Publish post (`prepublishPublish`) | Shown on Prepublish `HOME` |
| `prepublish_sheet_dismiss` | Drag/close dismiss (`prepublishDragDismiss`) | Shown on Prepublish `HOME` & `TAGS` |
| `prepublish_tags_toolbar_back` | Toolbar back (`prepublishTagsToolbarBack`) | Shown on Prepublish `TAGS` |
| `prepublish_tags_input` | Text input (`prepublishTagsTypeInput`) & empty DEL (`prepublishTagsBackspace`) | `EditText` / `TextArea` on Prepublish `TAGS` |
| `prepublish_tags_add_btn` | Add typed tag (`prepublishTagsAddTag`) | Shown on Prepublish `TAGS` |
| `prepublish_tag_chip_remove_{tag}` | Remove chip (`prepublishTagsRemoveTag`) | `final` (`27.6`) rendered tag chips |
| `prepublish_tag_suggestion_{tag}` | Tap suggestion (`prepublishTagsAddTag`) | `final` (`27.6`) suggestion rows |
| `picker_search_input` | Search query (`pickerSearch`) | `EditText` / `TextInput` in Term Picker |
| `picker_search_clear_btn` | Clear search (`pickerSearch` `""`) | Term Picker header |
| `picker_term_row_{termId}` | Toggle term (`pickerToggleTerm`) | Each visible term row |
| `picker_retry_btn` | Retry fetch (`pickerRetry`) | Shown on picker error |
| `picker_add_term_btn` | Open add-term dialog (`pickerOpenAddDialog`) | Term Picker header |
| `picker_add_name_input` | New term name input | Add-term panel when open |
| `picker_add_parent_{parentId}` | Choose parent category | Hierarchical Add-term panel |
| `picker_add_confirm_btn` | Confirm new term (`pickerConfirmAddTerm`) | Add-term panel |
| `picker_save_btn` | Save picker selection (`pickerSave`) | Term Picker header |
| `category_delete_btn` | Delete active category (`deleteCategory`) | Category Detail panel |
| `tag_delete_btn_{remoteTermId}` | Delete tag (`deleteTag`) | Tags Settings list |

System Back on Prepublish must invoke `prepublishDeviceBack` without finishing the Activity/Ability.
