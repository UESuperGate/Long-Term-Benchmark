import { ReaderPostDocument } from './ReaderPost';
import { ReaderShellResources } from './ReaderPresentation';
export interface ReaderRenderRequest {id:number;post:ReaderPostDocument;resources:ReaderShellResources;}
export interface ReaderRenderResult {id:number;title:string;excerpt:string;usesExcerpt:boolean;html:string;icuVersion:string;error:string;}
