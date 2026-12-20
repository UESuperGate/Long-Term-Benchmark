import { LibraryState, validLanguage } from './WikiModel';

// ReadingListsExportImportHelper.kt at r/50566: retain its public JSON schema.
export interface ExportPage { title:string; lang:string; ns:number; }
export interface ExportList { name:string; description:string; pages:ExportPage[]; }
export interface ExportContents { readingListsV1:ExportList[]; }
export function parseReadingLists(text:string):ExportContents {
  const value=JSON.parse(text) as ExportContents;
  if(!value || !Array.isArray(value.readingListsV1))throw new Error('This file does not contain Wikipedia reading lists');
  value.readingListsV1.forEach((list)=>{
    if(!list || typeof list.name!=='string' || !list.name.trim() || (list.description!==undefined && list.description!==null && typeof list.description!=='string'))throw new Error('Invalid reading-list name or description');
    if(list.pages===undefined)list.pages=[];
    if(!Array.isArray(list.pages))throw new Error('Invalid reading-list pages');
    list.description=list.description || '';
    list.pages.forEach((page)=>{
      if(!page || typeof page.title!=='string' || !page.title.trim() || typeof page.lang!=='string')throw new Error('Invalid article in reading-list file');
      validLanguage(page.lang); if(page.ns===undefined)page.ns=0;
      if(!Number.isInteger(page.ns) || page.ns<0)throw new Error('Invalid article namespace');
    });
  });
  return value;
}
export function exportReadingLists(state:LibraryState, ids:number[]):string {
  if(!ids.length || ids.some((id)=>!state.lists.some((list)=>list.id===id)))throw new Error('Select an existing reading list');
  const result:ExportContents={readingListsV1:state.lists.filter((list)=>ids.includes(list.id)).map((list)=>({
    name:list.title,description:list.description,pages:state.saved.filter((page)=>page.listId===list.id).map((saved)=>{
      if(saved.page.namespace===undefined)throw new Error('Article namespace must be resolved before export');
      return {title:saved.page.title.replace(/ /g,'_'),lang:saved.page.language,ns:saved.page.namespace};
    })
  }))};
  return JSON.stringify(result,null,2);
}
