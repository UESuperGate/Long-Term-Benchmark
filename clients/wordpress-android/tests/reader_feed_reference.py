"""Execute unchanged frozen Java feed comparison/endpoint methods on the host.

The database seam intentionally implements excludeText=true, not a complete
document cache. This is source-reference evidence, never Android/UI evidence.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time
import psutil

ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/'scripts'))
from ltb_filelock import LOCK_EX,flock,lock_path

def method(source,signature):
    start=source.index(signature)
    brace=source.index('{',start);depth=1;end=brace+1
    # These three original methods have no string literals containing braces.
    while depth:
        if source[end]=='{':depth+=1
        elif source[end]=='}':depth-=1
        end+=1
    return source[start:end]

def main():
    parser=argparse.ArgumentParser(description=__doc__);parser.add_argument('--evidence',type=Path,required=True)
    args=parser.parse_args();out=args.evidence.resolve();out.mkdir(parents=True,exist_ok=False)
    script=Path(__file__).read_bytes();(out/'runner.py').write_bytes(script)
    report={'passed':False,'hostOnly':True,'nativePassed':False,'fullFeedUiPassed':False,'sourceMethods':{},'observations':[]}
    try:
        methods={}
        for version in ('236','237'):
            root=ROOT/f'_sources/wordpress-cloud-fixture-{version}-20261216/WordPress/src/main/java/org/wordpress/android'
            sources={'same':('models/ReaderPost.java','public boolean isSamePost(ReaderPost post)'),
                     'compare':('datasets/ReaderPostTable.java','public static ReaderActions.UpdateResult comparePosts(ReaderPostList posts)'),
                     'endpoint':('ui/reader/services/post/ReaderPostLogic.java','private static String getRelativeEndpoint(final String endpoint)')}
            methods[version]={}
            for name,(relative,signature) in sources.items():
                raw=(root/relative).read_bytes();text=raw.decode('utf-8');body=method(text,signature)
                (out/f'{version}-{name}.java.txt').write_text(body,encoding='utf-8')
                methods[version][name]=body
                report['sourceMethods'][version+'-'+name]={'source':str(root/relative),'sourceSha256':hashlib.sha256(raw).hexdigest(),'methodSha256':hashlib.sha256(body.encode()).hexdigest(),'unchanged':True}
        assert methods['236']==methods['237'],'Version difference requires separate reference execution'
        bodies=methods['237']
        source='''import java.util.*;
public class FeedReference {
 static class ReaderPost {
  long blogId=7,postId=1,feedId=0,feedItemId=0;int numLikes=1,numReplies=2;
  boolean isFollowedByCurrentUser=true,isLikedByCurrentUser=false,isCommentsOpen=true,useExcerpt=false;
  String title="Title",excerpt="Excerpt",text="";
  String getTitle(){return title;}String getExcerpt(){return excerpt;}String getText(){return text;}
  SAME
 }
 static class ReaderPostList extends ArrayList<ReaderPost>{}
 static class ReaderActions {enum UpdateResult {UNCHANGED,HAS_NEW,CHANGED}}
 static class ReaderPostTable {
  static ReaderPost stored;
  static ReaderPost getBlogPost(long blog,long post,boolean excludeText){
   if(stored==null||stored.blogId!=blog||stored.postId!=post)return null;
   ReaderPost p=new ReaderPost();p.blogId=stored.blogId;p.postId=stored.postId;
   p.feedId=stored.feedId;p.feedItemId=stored.feedItemId;p.numLikes=stored.numLikes;p.numReplies=stored.numReplies;
   p.isFollowedByCurrentUser=stored.isFollowedByCurrentUser;p.isLikedByCurrentUser=stored.isLikedByCurrentUser;
   p.isCommentsOpen=stored.isCommentsOpen;p.useExcerpt=stored.useExcerpt;
   p.title=stored.title;p.excerpt=stored.excerpt;p.text=excludeText?"":stored.text;return p;
  }
  COMPARE
 }
 static class StringUtils {static String notNullStr(String text){return text==null?"":text;}}
 ENDPOINT
 static void compare(String name,ReaderPost post){ReaderPostList rows=new ReaderPostList();if(post!=null)rows.add(post);System.out.println(name+"="+ReaderPostTable.comparePosts(rows));}
 public static void main(String[] args){
  ReaderPost old=new ReaderPost();old.text="Full body";ReaderPostTable.stored=old;
  compare("nonempty-body",old);ReaderPost empty=new ReaderPost();compare("empty-body",empty);
  compare("empty-response",null);ReaderPost changed=new ReaderPost();changed.numLikes=5;compare("likes-changed",changed);
  ReaderPost fresh=new ReaderPost();fresh.postId=2;compare("new-id",fresh);
  System.out.println("relative-read="+getRelativeEndpoint("https://api.example/rest/v1/read/following"));
  System.out.println("relative-v1="+getRelativeEndpoint("https://api.example/rest/v1/other"));
  System.out.println("uppercase="+getRelativeEndpoint("HTTP://api.example/read/topic"));
  System.out.println("null-endpoint="+getRelativeEndpoint(null));
 }
}
'''.replace('SAME',bodies['same']).replace('COMPARE',bodies['compare']).replace('ENDPOINT',bodies['endpoint'])
        java=ROOT.parent/'.tools/temurin21/jdk-21.0.13.1+2/bin';(out/'FeedReference.java').write_text(source,encoding='utf-8')
        psutil.Process().nice(psutil.BELOW_NORMAL_PRIORITY_CLASS);psutil.Process().cpu_affinity([15])
        with lock_path('long-term-benchmark-wordpress-reader-host-build.lock').open('a+b') as lease:
            flock(lease,LOCK_EX)
            report['availableMiBBeforeLaunch']=int(psutil.virtual_memory().available/1048576)
            if report['availableMiBBeforeLaunch']<2048:
                report['resourceDeferred']=True;return 3
            commands=[[str(java/'javac.exe'),'-J-Xmx128m','-J-XX:ActiveProcessorCount=1','-encoding','UTF-8','-d',str(out),str(out/'FeedReference.java')],
                [str(java/'java.exe'),'-Xmx64m','-XX:ActiveProcessorCount=1','-cp',str(out),'FeedReference']]
            report['commands']=commands
            for index,command in enumerate(commands):
                with (out/f'command-{index}.log').open('wb') as log:
                    child=subprocess.Popen(command,cwd=ROOT,stdout=log,stderr=subprocess.STDOUT)
                    while child.poll() is None:
                        try:
                            process=psutil.Process(child.pid)
                            report['observations'].append({'command':index,'rssMiB':round(process.memory_info().rss/1048576,2),'cpuAffinity':process.cpu_affinity(),'argv':process.cmdline()})
                        except psutil.Error:pass
                        time.sleep(.03)
                    assert child.returncode==0,'Original Java reference failed; raw log retained'
            output=(out/'command-1.log').read_text(encoding='utf-8')
            actual=dict(line.split('=',1) for line in output.splitlines())
            expected={'nonempty-body':'CHANGED','empty-body':'UNCHANGED','empty-response':'UNCHANGED','likes-changed':'CHANGED','new-id':'HAS_NEW',
                'relative-read':'read/following','relative-v1':'other','uppercase':'HTTP://api.example/read/topic','null-endpoint':''}
            assert actual==expected,(actual,expected)
            report['actual']=actual;report['checks']=len(actual);report['passed']=True
    except BaseException as error:report['error']=repr(error)
    finally:
        report['sourceRunnerUnchanged']=Path(__file__).read_bytes()==script
        report['passed']=report['passed'] and report['sourceRunnerUnchanged']
        (out/'report.json').write_text(json.dumps(report,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({key:report.get(key) for key in ('passed','checks','resourceDeferred','error')}))
    return 0 if report['passed'] else 1

if __name__=='__main__':sys.exit(main())
