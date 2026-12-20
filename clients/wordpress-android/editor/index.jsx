// Platform shell around the exact Gutenberg source used by Android 23.6.
import React, { useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { parse, serialize, getBlockTypes, createBlock } from '@wordpress/blocks';
import { escapeHTML } from '@wordpress/escape-html';
import { registerCoreBlocks } from '@wordpress/block-library';
import '@wordpress/format-library';
import { BlockEditorProvider, BlockList, BlockTools, WritingFlow, ObserveTyping, Inserter, BlockInspector } from '@wordpress/block-editor';
import { Popover } from '@wordpress/components';
import apiFetch from '@wordpress/api-fetch';
import '@wordpress/components/build-style/style.css';
import '@wordpress/block-editor/build-style/style.css';
import '@wordpress/block-library/build-style/style.css';
import '@wordpress/block-library/build-style/editor.css';
import '@wordpress/block-library/build-style/theme.css';
import '@wordpress/format-library/build-style/style.css';
import './style.css';

registerCoreBlocks();
const pending=new Map();let requestId=0;
function notify(type,value){
 const message=JSON.stringify({type,value});
 if(window.WordPressEditorBridge)window.WordPressEditorBridge.postMessage(message);
 window.dispatchEvent(new CustomEvent('wordpress-editor-message',{detail:{type,value}}));
}
apiFetch.use(options=>new Promise((resolve,reject)=>{
 if(!window.WordPressEditorBridge){reject(new Error('Connect to your site to use this feature.'));return;}
 const id=++requestId,timer=setTimeout(()=>{pending.delete(id);reject(new Error('The site request timed out.'));},45000);
 pending.set(id,{resolve,reject,timer});notify('request',{id,options});
}));
window.WordPressBlockEditor={
 respond(id,value,error){const item=pending.get(id);if(!item)return;pending.delete(id);clearTimeout(item.timer);if(error)item.reject(new Error(error));else item.resolve(value);},
 load(){throw new Error('Editor is loading');},
 getContent(){return '';},
 // Exercises the same apiFetch → native cookie/nonce bridge used by Gutenberg site requests.
 async verifyAuth(){
  const me=await apiFetch({path:'/wp/v2/users/me'});
  if(!me||!me.slug)throw new Error('Authenticated REST did not return the current user');
  const title='Native auth REST '+Date.now();
  const post=await apiFetch({path:'/wp/v2/posts',method:'POST',data:{title,status:'draft',content:'<!-- wp:paragraph --><p>Auth REST native.</p><!-- /wp:paragraph -->'}});
  if(!post||!post.id)throw new Error('Authenticated REST could not create a draft');
  await apiFetch({path:'/wp/v2/posts/'+post.id+'?force=true',method:'DELETE'});
  return {slug:String(me.slug),postId:String(post.id),title};
 }
};
function Editor(){
 const [blocks,setBlocks]=useState([]),[inspector,setInspector]=useState(false),[revision,setRevision]=useState(0);
 const state=useRef({html:'',undo:[],redo:[],lastChange:0});
 const change=(next)=>{
  const html=serialize(next),current=state.current;
  if(html!==current.html){
   const now=Date.now();if(now-current.lastChange>700||!current.undo.length){current.undo.push(current.html);if(current.undo.length>100)current.undo.shift();}
   current.html=html;current.redo=[];current.lastChange=now;notify('change',html);setRevision(value=>value+1);
  }
  setBlocks(next);
 };
 const travel=(undo)=>{
  const value=state.current,from=undo?value.undo:value.redo,to=undo?value.redo:value.undo;if(!from.length)return;
  to.push(value.html);value.html=from.pop();value.lastChange=0;setBlocks(parse(value.html));setRevision(value=>value+1);notify('change',value.html);
 };
 useEffect(()=>{
  window.WordPressBlockEditor.load=html=>{if(typeof html!=='string')throw new Error('Invalid article content');state.current={html,undo:[],redo:[],lastChange:0};setBlocks(parse(html));setRevision(value=>value+1);};
  window.WordPressBlockEditor.getContent=()=>state.current.html;
  window.WordPressBlockEditor.flush=async()=>{
   // Classic emits its immediate blur update before its debounced Change event.
   for(const editor of (window.tinymce?.editors||[])){if(!editor.removed&&editor.initialized)editor.fire('blur');}
   await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve)));
   return state.current.html;
  };
  window.WordPressBlockEditor.insertMedia=media=>{
   if(!media||!/^https?:\/\//.test(media.url)||!Number.isSafeInteger(Number(media.id))||Number(media.id)<1)throw new Error('Invalid site media');
   const type=media.mime.startsWith('image/')?'image':media.mime.startsWith('video/')?'video':media.mime.startsWith('audio/')?'audio':'file';
   const attributes=type==='image'?{id:Number(media.id),url:media.url,alt:typeof media.altText==='string'?media.altText:'',caption:escapeHTML(media.caption||''),sizeSlug:'full'}:type==='file'?{id:Number(media.id),href:media.url,fileName:media.title||media.url.split('/').pop(),showDownloadButton:true}:{id:Number(media.id),src:media.url,caption:escapeHTML(media.caption||'')};
   change(parse(state.current.html).concat([createBlock('core/'+type,attributes)]));
  };
  notify('ready',{blocks:getBlockTypes().map(block=>block.name),gutenbergCommit:'1c3a1ac5b7add6ed335787e9770dc59b0c9d8d6b'});
  return()=>{for(const request of pending.values()){clearTimeout(request.timer);request.reject(new Error('Editor closed'));}pending.clear();};
 },[]);
 return <BlockEditorProvider value={blocks} onInput={change} onChange={change} settings={{hasFixedToolbar:true,focusMode:false,enableCustomFields:false}}>
  <div className="editor-toolbar" role="toolbar" aria-label="Article editing">
   <Inserter/><button type="button" onClick={()=>travel(true)} disabled={!state.current.undo.length}>Undo</button>
   <button type="button" onClick={()=>travel(false)} disabled={!state.current.redo.length}>Redo</button>
   <button type="button" aria-pressed={inspector} onClick={()=>setInspector(!inspector)}>Block settings</button>
  </div>
  <main className="interface-interface-skeleton__content" data-editor-revision={revision}>
   <BlockTools><WritingFlow><ObserveTyping><BlockList/></ObserveTyping></WritingFlow></BlockTools>
  </main>
  {inspector&&<aside aria-label="Block settings"><button type="button" onClick={()=>setInspector(false)}>Close settings</button><BlockInspector/></aside>}
  <Popover.Slot/>
 </BlockEditorProvider>;
}
window.addEventListener('error',event=>notify('error',String(event.message)));
createRoot(document.getElementById('editor')).render(<Editor/>);
