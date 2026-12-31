import { KeyValueStore } from './KeyValueStore';

export abstract class SignalStoreValues {
    readonly store: KeyValueStore;

  constructor(store: KeyValueStore) {
    this.store = store;
  }
}