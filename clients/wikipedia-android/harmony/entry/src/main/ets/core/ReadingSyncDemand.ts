import { ReadingSync } from './WikiModel';

function sequence(value:number|undefined):number {
  return value!==undefined && Number.isSafeInteger(value) && value>=0?value:0;
}
export function readingSyncHasWork(config:ReadingSync|undefined):boolean {return !!config && config.signedOut!==true && (config.enabled || config.teardownPending===true);}
export function hasReadingSyncDemand(config:ReadingSync|undefined):boolean {
  return !!config && readingSyncHasWork(config) && sequence(config.requestSequence)>sequence(config.attemptSequence);
}
// Called inside the same durable Library mutation as the real user action.
export function requestReadingSync(config:ReadingSync):void {
  const next=Math.max(sequence(config.requestSequence),sequence(config.attemptSequence))+1;
  if(!Number.isSafeInteger(next))throw new Error('Reading-list request counter exhausted');
  config.requestSequence=next;
}
export function claimReadingSync(config:ReadingSync):void {
  if(config.attemptInProgress)throw new Error('Reading-list request is already claimed');
  config.attemptInProgress=true;
  config.attemptSequence=Math.max(sequence(config.requestSequence),sequence(config.attemptSequence));
}

export function hasReadingSyncRecovery(config:ReadingSync|undefined):boolean {
  return hasReadingSyncDemand(config) || readingSyncHasWork(config) && config?.attemptInProgress===true;
}
