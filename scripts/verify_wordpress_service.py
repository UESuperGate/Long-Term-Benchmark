"""Verify actual vendor XML-RPC/REST and private draft/publish/comment roundtrips."""
import argparse,hashlib,json,pathlib,time,urllib.request,xmlrpc.client
ROOT=pathlib.Path(__file__).resolve().parents[1];p=argparse.ArgumentParser();p.add_argument('--evidence',type=pathlib.Path,required=True);a=p.parse_args();out=a.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
base='http://127.0.0.1:18767/blog';password=(ROOT/'_sources/integration-services/private/wordpress-admin-password.txt').read_text().strip();username='MigrationAdmin';report={'passed':False,'agentResult':False,'kind':'real-vendor-backend-verification','nativeClientRegression':False,'site':base,'steps':[]}
def step(name,detail=None):report['steps'].append({'name':name,'passed':True,**(detail or {})});(out/'report.json').write_text(json.dumps(report,indent=2));print('PASS '+name,flush=True)
try:
 opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
 with opener.open(base+'/?rest_route=/',timeout=30) as response:rest=json.load(response)
 assert 'wp/v2' in rest['namespaces'];step('real-rest-discovery',{'namespaces':rest['namespaces']})
 rpc=xmlrpc.client.ServerProxy(base+'/xmlrpc.php',allow_none=True)
 blogs=rpc.wp.getUsersBlogs(username,password);assert len(blogs)==1 and blogs[0]['isAdmin'];blog=blogs[0]['blogid'];step('xmlrpc-authenticated-sites',{'blogId':blog,'blogName':blogs[0]['blogName']})
 post_id=rpc.wp.newPost(blog,username,password,{'post_type':'post','post_status':'draft','post_title':'Migration integration '+str(int(time.time())),'post_content':'<!-- wp:paragraph --><p>Private editor roundtrip.</p><!-- /wp:paragraph -->'})
 post=rpc.wp.getPost(blog,username,password,post_id);assert post['post_status']=='draft' and 'Private editor roundtrip.' in post['post_content'];step('draft-create-read',{'postId':post_id})
 assert rpc.wp.editPost(blog,username,password,post_id,{'post_status':'publish','post_title':post['post_title']+' published','comment_status':'open'})
 post=rpc.wp.getPost(blog,username,password,post_id);assert post['post_status']=='publish';step('private-site-publish',{'postId':post_id})
 comment=rpc.wp.newComment(blog,username,password,post_id,{'content':'Private moderation regression.','author':'MigrationAdmin','author_email':'admin@example.invalid'})
 assert rpc.wp.editComment(blog,username,password,comment,{'status':'hold','content':'Updated private moderation regression.'})
 result=rpc.wp.getComment(blog,username,password,comment);assert result['status']=='hold' and result['content']=='Updated private moderation regression.';step('comment-create-edit-moderation',{'commentId':comment})
 assert rpc.wp.deleteComment(blog,username,password,comment);assert rpc.wp.deletePost(blog,username,password,post_id);step('cleanup-fixtures')
 report['passed']=True
except Exception as error:report['error']=str(error).replace(password,'[redacted]');raise
finally:(out/'report.json').write_text(json.dumps(report,indent=2));(out/'test-source.py').write_bytes(pathlib.Path(__file__).read_bytes())
