import FormExtensionAbility from '@ohos.app.form.FormExtensionAbility';
import formBindingData from '@ohos.app.form.formBindingData';
import Want from '@ohos.app.ability.Want';

// Android WidgetProviderSearch has no network content: its action opens search.
export default class SearchWidget extends FormExtensionAbility {
  onAddForm(_want:Want):formBindingData.FormBindingData {
    return formBindingData.createFormBindingData({label:'Search Wikipedia'});
  }
}
