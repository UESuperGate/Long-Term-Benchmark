import { PasskeyPageOwner } from '../feature/PasskeyPageOwner';

let mountedOwner: PasskeyPageOwner | undefined = undefined;

export function registerPasskeyPageOwner(owner: PasskeyPageOwner): void { mountedOwner = owner; }
export function currentPasskeyPageOwner(): PasskeyPageOwner | undefined { return mountedOwner; }
