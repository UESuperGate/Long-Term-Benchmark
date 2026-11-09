import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
export type JsonMap = Record<string, Object>;
export function jsonMap(keys: string[] = [], values: Object[] = []): JsonMap { const value=JSON.parse('{}') as JsonMap; for(let i=0;i<keys.length;i++) value[keys[i]]=values[i]; return value; }
function clone(value: JsonMap): JsonMap { return JSON.parse(JSON.stringify(value)) as JsonMap; }

/** v8.30.3 account security surface: authenticator-app second factors only. */
export class PasskeyPageOwner {
  private store: preferences.Preferences; private state: JsonMap=jsonMap(); private effects: JsonMap[]=[]; private actions: JsonMap[]=[]; private calls: string[]=[];
  private constructor(store: preferences.Preferences) { this.store=store; }
  static async create(context: common.UIAbilityContext, input: JsonMap): Promise<PasskeyPageOwner> { const store=await preferences.getPreferences(context,'passkey_lifecycle'); const owner=new PasskeyPageOwner(store); await owner.mount(input); return owner; }
  async mount(input: JsonMap): Promise<void> { this.state=jsonMap(['legacyAuthenticatorOnly','dialog'],[true,'none']); this.effects=[]; this.actions=[]; this.calls=['PasskeyPageOwner.mount']; await this.store.clear(); await this.store.flush(); }
  async dispatch(event: JsonMap): Promise<void> { const name=this.text(event,'name'); this.calls.push(`PasskeyPageOwner.dispatch:${name}`); this.state['unsupportedPasskeyEvent']=name; this.effects.push(jsonMap(['name'],['openLegacyAuthenticatorFlow'])); }
  currentSnapshot(): JsonMap { return jsonMap(['state','effects','actions','persistence','productionCalls'],[clone(this.state),JSON.parse(JSON.stringify(this.effects)) as Object,JSON.parse(JSON.stringify(this.actions)) as Object,jsonMap(['verified'],[false]),[...this.calls]]); }
  async reopenedPersistence(): Promise<JsonMap> { const value=await this.store.get('verified',false); return jsonMap(['verified'],[value===true]); }
  private text(value: JsonMap,key:string):string { const item=value[key]; return typeof item==='string'?item:''; }
}
