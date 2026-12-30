import { ConfigurationConstant } from '@kit.AbilityKit';
import { FullAdminPort, FullAdminDocument, FullSetting, FullPerson, FullPlugin, FullActivity, FullBackup, FullDiagnostic } from '../core/FullAdmin';

@Component
export struct FullAdmin {
  port!: FullAdminPort;
  @Prop @Watch('resetForScope') scopeKey: string = '';
  initialSection: string = '';
  @State private revision: number = 0;
  @State private tab: string = 'Settings';
  @State private group: string = 'General';
  @State private personKind: string = 'Users';
  @State private query: string = '';
  @State private pluginFilter: string = 'All';
  @State private detail: string = '';
  @State private settingValue: string = '';
  @State private email: string = '';
  @State private role: string = 'Editor';
  @State private filter: string = 'All';
  @State private dateFrom: string = '';
  @State private dateTo: string = '';
  @State private error: string = '';

  aboutToAppear(): void { this.port.onChanged = (): void => { this.revision += 1; }; if (this.initialSection === 'app') { this.tab = 'Settings'; this.group = 'Account'; } }
  aboutToDisappear(): void { this.port.onChanged = null; }
  private resetForScope(): void {
    this.tab = 'Settings'; this.group = 'General'; this.personKind = 'Users';
    this.query = ''; this.pluginFilter = 'All'; this.detail = ''; this.settingValue = ''; this.email = '';
    this.role = 'Editor'; this.filter = 'All'; this.dateFrom = ''; this.dateTo = ''; this.error = '';
  }
  private document(): FullAdminDocument { return this.port.document(); }
  private openSetting(setting: FullSetting): void { this.detail = setting.key; this.settingValue = setting.value; }
  private confirmRemove(person: FullPerson): void {
    AlertDialog.show({ title: person.status === 'Pending' ? 'Cancel invitation?' : 'Remove member?', message: person.email,
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Remove', action: (): void => { void this.port.removePerson(person.id); } } });
  }
  private confirmRestore(backup: FullBackup): void {
    AlertDialog.show({ title: 'Restore this backup?', message: backup.date + (this.port.isControlled() ?
      '\nReplace local settings and plugin configuration with this snapshot.' : '\nYour site content may change.'),
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Restore', action: (): void => { void this.port.restore(backup.id); } } });
  }
  private confirmClearCache(): void {
    AlertDialog.show({ title: 'Clear cached reads?', message: 'Your account, selected site, and saved drafts will stay. Content reloads when opened.',
      primaryButton: { value: 'Cancel', action: (): void => {} },
      secondaryButton: { value: 'Clear', action: (): void => { void this.port.clearCache(); } } });
  }
  @Builder private tabButton(name: string) {
    Button(name).fontSize(13).backgroundColor(this.tab === name ? '#2463A6' : '#E8F0FA')
      .fontColor(this.tab === name ? '#FFFFFF' : '#245B99').onClick((): void => { this.tab = name; this.detail = ''; this.error = ''; });
  }
  build() {
    Scroll() {
      Column({ space: 12 }) {
        Text('Site management').fontSize(26).fontWeight(FontWeight.Bold).fontColor('#142A45').width('100%');
        if (this.port.isControlled()) Text('Controlled local site data · changes stay on this device').fontColor('#527192').width('100%');
        Row({ space: 6 }) { this.tabButton('Settings'); this.tabButton('People'); this.tabButton('Plugins'); }.width('100%');
        Row({ space: 6 }) { this.tabButton('Activity'); this.tabButton('Backups'); this.tabButton('Monitor'); }.width('100%');
        if (this.port.state().load.phase === 'loading') Text('Loading…').fontColor('#596A7B');
        if (this.port.state().load.phase === 'error' || this.port.state().error !== null) {
          Text(this.port.state().error === null ? 'Could not load site data' : this.port.state().error as string).fontColor('#A42D34');
          Button('Retry').onClick((): void => { void this.port.retry(); });
        }
        if (this.error.length > 0) Text(this.error).fontColor('#A42D34');
        if (this.tab === 'Settings') {
          Row({ space: 6 }) {
            ForEach(['General', 'Writing', 'Discussion', 'Privacy'], (item: string) => {
              Button(item).fontSize(12).backgroundColor(this.group === item ? '#4E83BA' : '#F1F5F9')
                .onClick((): void => { this.group = item; this.detail = ''; });
            }, (item: string): string => item);
          }.width('100%');
          Row({ space: 6 }) {
            ForEach(['Account', 'Theme', 'Language', 'Cache'], (item: string) => {
              Button(item).fontSize(12).backgroundColor(this.group === item ? '#4E83BA' : '#F1F5F9')
                .onClick((): void => { this.group = item; this.detail = ''; });
            }, (item: string): string => item);
          }.width('100%');
          if (this.document().settings.filter((item: FullSetting): boolean => item.group === this.group).length === 0)
            Text('No ' + this.group.toLowerCase() + ' settings have loaded.').fontColor('#596A7B');
          ForEach(this.document().settings.filter((item: FullSetting): boolean => item.group === this.group), (setting: FullSetting) => {
            Column({ space: 6 }) {
              Text(setting.label).fontSize(17).fontWeight(FontWeight.Medium);
              Text(setting.value).fontColor('#596A7B');
              if (setting.editable) Button('Edit').enabled(this.port.can('saveSetting')).onClick((): void => this.openSetting(setting));
              if (this.detail === setting.key) {
                if (setting.group === 'Theme') {
                  Select([{ value: 'System' }, { value: 'Light' }, { value: 'Dark' }]).value(this.settingValue)
                    .onSelect((index: number, value: string): void => { this.settingValue = value; });
                } else if (setting.group === 'Language') {
                  Select([{ value: 'English' }, { value: 'Chinese' }]).value(this.settingValue)
                    .onSelect((index: number, value: string): void => { this.settingValue = value; });
                } else if (setting.group === 'Discussion') {
                  Select([{ value: 'Yes' }, { value: 'No' }]).value(this.settingValue)
                    .onSelect((index: number, value: string): void => { this.settingValue = value; });
                } else if (setting.group === 'Privacy') {
                  Select([{ value: 'Public' }, { value: 'Private' }]).value(this.settingValue)
                    .onSelect((index: number, value: string): void => { this.settingValue = value; });
                } else {
                  TextInput({ text: this.settingValue, placeholder: setting.label }).onChange((value: string): void => { this.settingValue = value; });
                }
                Row({ space: 8 }) {
                  Button('Cancel').backgroundColor('#E8F0FA').fontColor('#245B99').onClick((): void => { this.detail = ''; });
                  Button('Save').enabled(!this.port.state().busy && this.port.can('saveSetting') && this.settingValue.trim().length > 0).onClick((): void => {
                    const value = this.settingValue;
                    const site = this.scopeKey;
                    void this.port.saveSetting(setting.key, setting.group, setting.label, value).then((ok: boolean): void => {
                      if (!ok || this.scopeKey !== site) return;
                      this.detail = '';
                      try {
                        const app = this.getUIContext().getHostContext()?.getApplicationContext();
                        if (setting.group === 'Language') app?.setLanguage(value === 'Chinese' ? 'zh-Hans' : 'en');
                        if (setting.group === 'Theme') app?.setColorMode(value === 'Dark' ?
                          ConfigurationConstant.ColorMode.COLOR_MODE_DARK : value === 'Light' ?
                          ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
                      } catch (error) {
                        this.getUIContext().getPromptAction().showToast({message: 'Saved preference. The device could not apply it.'});
                      }
                    });
                  });
                }
              }
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (setting: FullSetting): string => setting.key);
          Text('App preferences').fontSize(18).fontWeight(FontWeight.Medium).width('100%');
          Button('Clear cached reads').enabled(this.port.can('clearCache')).backgroundColor('#E8F0FA').fontColor('#245B99').onClick((): void => this.confirmClearCache());
        } else if (this.tab === 'People') {
          Row({ space: 6 }) {
            ForEach(['Users', 'Followers', 'Email followers', 'Invites'], (kind: string) => {
              Button(kind).fontSize(12).backgroundColor(this.personKind === kind ? '#4E83BA' : '#F1F5F9')
                .onClick((): void => { this.personKind = kind; this.detail = ''; });
            }, (kind: string): string => kind);
          }.width('100%');
          if (this.personKind === 'Invites') {
            TextInput({ placeholder: 'Email address', text: this.email }).onChange((value: string): void => { this.email = value; });
            Select([{ value: 'Editor' }, { value: 'Author' }, { value: 'Contributor' }]).value(this.role)
              .onSelect((index: number, value: string): void => { this.role = value; });
            Button('Send invitation').enabled(!this.port.state().busy && this.port.can('invite')).onClick((): void => {
              if (!this.email.includes('@')) { this.error = 'Enter a valid email address'; return; }
              this.error = ''; void this.port.invite(this.email, this.role).then((ok: boolean): void => { if (ok) this.email = ''; });
            });
          }
          if (this.document().people.filter((person: FullPerson): boolean => person.kind === this.personKind).length === 0)
            Text('No ' + this.personKind.toLowerCase() + ' to show.').fontColor('#596A7B');
          ForEach(this.document().people.filter((person: FullPerson): boolean => person.kind === this.personKind), (person: FullPerson) => {
            Column({ space: 5 }) {
              Text(person.name.length > 0 ? person.name : person.email).fontSize(17).fontWeight(FontWeight.Medium);
              Text(person.email + ' · ' + person.role + ' · ' + person.status).fontColor('#596A7B');
              if (this.personKind === 'Users' || this.personKind === 'Invites') {
                Row({ space: 8 }) {
                  if (this.personKind === 'Users') Button('Change role').onClick((): void => { this.detail = person.id; });
                  Button('Remove').enabled(this.port.can('removePerson')).backgroundColor('#FFF1F0').fontColor('#A42D34').onClick((): void => this.confirmRemove(person));
                }
                if (this.detail === person.id) {
                  Select([{ value: 'Administrator' }, { value: 'Editor' }, { value: 'Author' }, { value: 'Contributor' }])
                    .onSelect((index: number, value: string): void => { this.role = value; });
                  Row({ space: 8 }) {
                    Button('Cancel').onClick((): void => { this.detail = ''; });
                    Button('Confirm role').enabled(!this.port.state().busy && this.port.can('changeRole')).onClick((): void => {
                      void this.port.changeRole(person.id, this.role).then((ok: boolean): void => { if (ok) this.detail = ''; });
                    });
                  }
                }
              }
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (person: FullPerson): string => person.id);
        } else if (this.tab === 'Plugins') {
          TextInput({ placeholder: 'Search plugins', text: this.query }).onChange((value: string): void => { this.query = value; });
          Row({ space: 8 }) {
            ForEach(['All', 'Installed', 'Available'], (kind: string) => {
              Button(kind).backgroundColor(this.pluginFilter === kind ? '#2463A6' : '#E8F0FA')
                .onClick((): void => { this.pluginFilter = kind; });
            }, (kind: string): string => kind);
          }
          if (this.document().plugins.length === 0) Text('No plugins are available.').fontColor('#596A7B');
          ForEach(this.document().plugins.filter((plugin: FullPlugin): boolean =>
            (this.pluginFilter === 'All' || (this.pluginFilter === 'Installed' && plugin.installed) ||
              (this.pluginFilter === 'Available' && !plugin.installed)) &&
            (plugin.name.toLowerCase().includes(this.query.toLowerCase()) || plugin.description.toLowerCase().includes(this.query.toLowerCase()))), (plugin: FullPlugin) => {
            Column({ space: 5 }) {
              Text(plugin.name).fontSize(17).fontWeight(FontWeight.Medium);
              Text(plugin.description).fontColor('#596A7B');
              Text(plugin.installed ? plugin.active ? 'Active' : 'Installed' : 'Available').fontColor('#2463A6');
              Row({ space: 8 }) {
                Button(plugin.installed ? plugin.active ? 'Deactivate' : 'Activate' : 'Install').enabled(!this.port.state().busy && this.port.can(plugin.installed ? plugin.active ? 'deactivate' : 'activate' : 'install'))
                  .onClick((): void => { void this.port.pluginAction(plugin.id, plugin.installed ? plugin.active ? 'deactivate' : 'activate' : 'install'); });
                if (plugin.installed) Button(plugin.autoUpdate ? 'Auto update on' : 'Auto update off').enabled(!this.port.state().busy && this.port.can('autoUpdate'))
                  .onClick((): void => { void this.port.pluginAction(plugin.id, 'autoUpdate'); });
              }
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (plugin: FullPlugin): string => plugin.id);
        } else if (this.tab === 'Activity') {
          Select([{ value: 'All' }, { value: 'People' }, { value: 'Plugins' }, { value: 'Setting' }, { value: 'Backup' }, { value: 'Cache' }]).value(this.filter)
            .onSelect((index: number, value: string): void => { this.filter = value; });
          TextInput({ placeholder: 'From date YYYY-MM-DD', text: this.dateFrom }).onChange((value: string): void => { this.dateFrom = value; });
          TextInput({ placeholder: 'Through date YYYY-MM-DD', text: this.dateTo }).onChange((value: string): void => { this.dateTo = value; });
          if (this.document().activity.length === 0) Text('No activity yet.').fontColor('#596A7B');
          ForEach(this.document().activity.filter((item: FullActivity): boolean =>
            (this.filter === 'All' || item.type === this.filter) &&
            (this.dateFrom.length === 0 || item.date.slice(0, 10) >= this.dateFrom) &&
            (this.dateTo.length === 0 || item.date.slice(0, 10) <= this.dateTo)), (item: FullActivity) => {
            Column({ space: 5 }) {
              Text(item.type + ' · ' + item.date).fontSize(16).fontWeight(FontWeight.Medium);
              Button('View details').onClick((): void => { this.detail = this.detail === item.id ? '' : item.id; });
              if (this.detail === item.id) Text(item.detail).fontColor('#596A7B');
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (item: FullActivity): string => item.id);
        } else if (this.tab === 'Backups') {
          if (this.port.isControlled()) Button('Back up settings and plugins')
            .enabled(!this.port.state().busy && this.port.can('backup')).onClick(() => { void this.port.remote('backup', '{}'); })
          if (this.document().backups.length === 0) Text('No backup records are available.').fontColor('#596A7B');
          ForEach(this.document().backups, (backup: FullBackup) => {
            Column({ space: 5 }) {
              Text(backup.date + ' · ' + backup.status).fontSize(17).fontWeight(FontWeight.Medium);
              Text(backup.detail + ' · ' + String(backup.progress) + '%').fontColor('#596A7B');
              Button('Restore').enabled(!this.port.state().busy && this.port.can('restoreBackup') && backup.status === 'Ready').onClick((): void => this.confirmRestore(backup));
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (backup: FullBackup): string => backup.id);
        } else if (this.tab === 'Monitor') {
          Button('Refresh diagnostics').onClick((): void => { void this.port.retry(); });
          if (this.document().diagnostics.length === 0) Text('No server diagnostics are available.').fontColor('#596A7B');
          ForEach(this.document().diagnostics, (item: FullDiagnostic) => {
            Column({ space: 5 }) {
              Text(item.label + ' · ' + item.status).fontSize(17).fontWeight(FontWeight.Medium);
              Text(item.detail).fontColor('#596A7B');
            }.padding(14).backgroundColor('#F1F5F9').borderRadius(12).width('100%');
          }, (item: FullDiagnostic): string => item.id);
        }
      }.padding(18).width('100%');
    }.width('100%').height('100%').backgroundColor('#FFFFFF');
  }
}
