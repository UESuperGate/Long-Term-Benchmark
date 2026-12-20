'use strict';
// Browser-engine validation of the real upstream bundle; not a native UI pass.
const fs=require('fs'),path=require('path'),http=require('http'),assert=require('assert/strict');
const root=path.resolve(__dirname,'../../..'),assets=path.join(root,'clients/wordpress-android/harmony/entry/src/main/resources/rawfile/block-editor');
const {chromium}=require(path.join(root,'_sources/wordpress-gutenberg-mobile-v11070/gutenberg/node_modules/playwright-core'));
const out=path.resolve(process.argv[2]);fs.mkdirSync(out,{recursive:false});
const report={passed:false,agentResult:false,nativeUi:false,errors:[]};let browser,page;
async function waitFor(page,predicate){const deadline=Date.now()+90000;while(Date.now()<deadline){if(await page.evaluate(predicate))return;await new Promise(resolve=>setTimeout(resolve,200));}throw new Error('Editor condition timed out');}
const server=http.createServer((request,response)=>{
 if(request.url==='/pixel.png'){response.setHeader('Content-Type','image/png');response.end(Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jwioAAAAASUVORK5CYII=','base64'));return;}
 const name=new URL(request.url,'http://127.0.0.1').pathname;const file=path.resolve(assets,'.'+(name==='/'?'/index.html':name));
 if(!file.startsWith(assets+path.sep)||!fs.existsSync(file)){response.writeHead(404);response.end();return;}
 const mime={'.html':'text/html','.js':'application/javascript','.css':'text/css','.woff':'font/woff','.ttf':'font/ttf','.svg':'image/svg+xml','.png':'image/png','.gif':'image/gif'};response.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');response.end(fs.readFileSync(file));
});
async function main(){
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 try{
  browser=await chromium.launch({executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true});report.browser=browser.version();
  page=await browser.newPage({viewport:{width:412,height:915}});page.on('pageerror',error=>report.errors.push(String(error)));
  await page.addInitScript(()=>{window.editorMessages=[];window.addEventListener('wordpress-editor-message',event=>window.editorMessages.push(event.detail));});
  await page.goto('http://127.0.0.1:'+server.address().port);await waitFor(page,()=>window.editorMessages.some(message=>message.type==='ready'));
  const legacy='<p>Legacy first paragraph</p><p><strong>Bold retained</strong> and <a href="https://example.org/unchanged">retained link</a></p><table><tbody><tr><td>Retained cell</td></tr></tbody></table>';
  await page.evaluate(value=>window.WordPressBlockEditor.load(value),legacy);
  await page.locator('.wp-block-freeform[contenteditable="true"]').waitFor();
  await page.locator('.wp-block-freeform p').first().fill('Classic edited 中文');
  await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('Classic edited 中文'));
  const immediate=await page.evaluate(()=>window.WordPressBlockEditor.flush());assert(immediate.includes('Classic edited 中文'));
  const classic=await page.evaluate(()=>window.WordPressBlockEditor.getContent());assert(classic.includes('<strong>Bold retained</strong>'));assert(classic.includes('https://example.org/unchanged'));assert(classic.includes('<td>Retained cell</td>'));
  assert.equal(await page.getByText(/deprecated Classic block/).count(),0);await page.screenshot({path:path.join(out,'classic-editor.png'),fullPage:true});
  await page.getByRole('button',{name:'Undo',exact:true}).first().click();await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('Legacy first paragraph'));
  await page.getByRole('button',{name:'Redo',exact:true}).first().click();await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('Classic edited 中文'));report.classicRichTextAndStructure=true;
  report.registeredBlocks=await page.evaluate(()=>window.editorMessages.find(message=>message.type==='ready').value.blocks);assert(report.registeredBlocks.length>60);
  const initial='<!-- wp:paragraph --><p>Original paragraph</p><!-- /wp:paragraph -->\n<!-- wp:heading --><h2 class="wp-block-heading">Preserved heading</h2><!-- /wp:heading -->\n<!-- wp:vendor/retained {"key":"unchanged"} --><div>Unsupported content retained</div><!-- /wp:vendor/retained -->';
  await page.evaluate(value=>window.WordPressBlockEditor.load(value),initial);
  const paragraph=page.locator('[data-type="core/paragraph"][contenteditable="true"], [data-type="core/paragraph"] [contenteditable="true"]').first();await paragraph.waitFor();await paragraph.fill('Edited paragraph 中文');
  await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('Edited paragraph 中文'));
  const changed=await page.evaluate(()=>window.WordPressBlockEditor.getContent());assert(changed.includes('Preserved heading'));assert(changed.includes('vendor/retained'));assert(changed.includes('Unsupported content retained'));
  await page.getByRole('button',{name:'Undo',exact:true}).click();await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('Original paragraph'));
  await page.getByRole('button',{name:'Redo',exact:true}).click();await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('Edited paragraph 中文'));
  await page.screenshot({path:path.join(out,'editor.png'),fullPage:true});fs.writeFileSync(path.join(out,'serialized.html'),changed);
  const media={id:'42',url:'http://127.0.0.1:'+server.address().port+'/pixel.png',mime:'image/png',title:'Test image',caption:'Media caption 中文 <safe>',altText:'图片 "example" <content> & details'};
  await page.evaluate(value=>window.WordPressBlockEditor.insertMedia(value),media);
  await waitFor(page,()=>window.WordPressBlockEditor.getContent().includes('wp:image'));
  const withImage=await page.evaluate(()=>window.WordPressBlockEditor.getContent());assert(withImage.includes('wp-image-42'));fs.writeFileSync(path.join(out,'serialized-with-media.html'),withImage);assert.equal(await page.locator('[data-type="core/image"] figcaption').textContent(),'Media caption 中文 <safe>');assert(withImage.includes('vendor/retained'));
  await waitFor(page,()=>Array.from(document.images).some(image=>image.src.endsWith('/pixel.png')&&image.naturalWidth===1));
  await page.evaluate(value=>window.WordPressBlockEditor.load(value),withImage);await waitFor(page,()=>!!document.querySelector('[data-type="core/image"]'));
  assert.equal(await page.locator('[data-type="core/image"] img').first().getAttribute('alt'),media.altText);
  assert(!await page.locator('[data-type="core/image"] .block-editor-warning').count(),'Inserted image must remain a valid core block after parse/serialize');
  fs.writeFileSync(path.join(out,'serialized-with-media.html'),withImage);await page.screenshot({path:path.join(out,'editor-media.png'),fullPage:true});report.mediaInsertion={imageLoaded:true,escapedCaption:true,validAfterReload:true,alternativeTextRetained:true};
  report.passed=report.errors.length===0;assert(report.passed,report.errors.join('\n'));report.scenarios=['pinned-core-block-registration','native-browser-input','unicode-serialization','unknown-block-preservation','undo-redo','site-media-core-image-insertion-and-reload'];
 }catch(error){report.error=String(error);if(page){fs.writeFileSync(path.join(out,'failure.html'),await page.content());await page.screenshot({path:path.join(out,'failure.png'),fullPage:true});}throw error;}finally{
  if(browser)await browser.close();server.close();fs.copyFileSync(__filename,path.join(out,'test-source.cjs'));fs.writeFileSync(path.join(out,'report.json'),JSON.stringify(report,null,2));
 }
 console.log(JSON.stringify({passed:report.passed,blocks:report.registeredBlocks.length,nativeUi:false}));
}
main().catch(error=>{console.error(error);process.exitCode=1;});
