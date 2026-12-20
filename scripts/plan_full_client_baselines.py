"""Join full Android inventories to local Harmony evidence and baseline plans.

The rules group source domains for human planning; they never mark a domain
ported merely because task tests passed or a similarly named file exists.
"""
import argparse
from pathlib import Path
import collections, gzip, hashlib, json, re, subprocess
from build_full_client_inventory import ROOT, OUT, read, dump, ENV

PROJECTS = ('wikipedia-android', 'wordpress-android', 'element-x-android', 'signal-android')
REVIEW_CLASSES = {
    'build_dependency_configuration', 'build_tool_source', 'other_code_requires_review',
    'production_manifest', 'production_resource', 'submodule',
}

# category id, source-domain pattern, Chinese scope, work, acceptance
RULES = [
 ('security',r'crypt|security|securebackup|verif|safety|session|lock|pin$|auth|login|registration|account|signedout|linkdevice|linknewdevice|onboarding|ftue|logout|deactivation|identity',
  '账户、认证、加密与安全','接入实际认证/会话、密钥与安全存储、恢复及注销；原生协议依赖按版本复用或桥接。','登录/过期/退出/恢复、进程重启、错误凭据与权限失败；涉及加密的模块验证跨端协议与密钥行为。'),
 ('storage',r'database|encrypted-db|keyvalue|preferences|prefs|cache|storage|persist|backup|restore|migration|devicetransfer|device-transfer|absbackup',
  '持久化、迁移、备份与恢复','映射数据库/schema、事务、偏好和缓存失效；保留所有受支持版本的升级与备份格式。','真实落盘后杀进程恢复；版本升级、部分失败回滚、备份往返及数据清理与 Android 一致。'),
 ('platform',r'push|notification|workmanager|jobs$|jobmanager|alarm|permission|provider|widgets|recurring|workers|appshortcuts|gcm|billing|payments|subscription|donat',
  '后台、系统集成、通知与交易','适配推送、后台调度、权限、桌面卡片及支付/捐赠边界；外部平台能力不能用空 effect 代替。','前后台/重启/权限拒绝/重复投递/重试验证；交易使用测试服务，不以真实扣款为验收要求。'),
 ('media',r'media|audio|voice|video|camera|image|gallery|photo|giph|emoji|sticker|scribble|attachment|avatar|wallpaper|blurhash|apng',
  '媒体、附件与音视频','连接真实采集、编解码、播放器、文件/上传下载及缓存；保留焦点、生命周期和失败恢复行为。','真实文件拍摄/选择/编辑/播放/暂停/拖动/上传/下载；断网、焦点丢失和后台恢复不只比较状态标志。'),
 ('location',r'location|maps$|maplibre|places',
  '定位、地图与附近内容','迁移真实定位/地图服务、精度与权限、前后台位置更新和地理数据展示，保留位置分享的时效与停止语义。','权限拒绝/撤销、定位不可用、前后台切换、位置精度/时效、地图交互及跨端分享/接收验证。'),
 ('communication',r'call|webrtc|ringrtc|messages|conversation|chats|chat-|thread|textcomposer|messagedetails|longmessage|reactions|contactshare|contacts|recipients|phonenumbers|nicknames|profiles|groups|room|space|invite|poll|startchat|forward|sharing|share$|stories|starred',
  '会话、联系人、群组与协作','把页面、状态、真实协议服务和账户数据连成完整流程，保留跨模块入口与权限语义。','真实双账户/服务端往返、分页、编辑删除、失败重试、跨页面返回及重启恢复；通话需音视频实际联通。'),
 ('publishing',r'posts|(?<!saved)pages|edit|gutenberg|taxonom|navmenus|layoutpicker|publicize|voicetocontent|uploads|descriptions|suggestededits|talk|diff|usercontrib|commons|comments',
  '编辑、发布与内容贡献','迁移编辑器桥接、草稿、发布、修订、分类/标签及冲突处理，保留后台上传和离线编辑。','编辑到服务端读回的完整往返；草稿重启恢复、上传失败重试、权限不足和并发冲突。'),
 ('site_management',r'domains|sitecreation|mysite|sitemonitor|plugins|themes|people|plans|subscribers|jetpack|activitylog|blaze',
  '站点、域名及运营管理','接入真实站点/域名/插件/主题/成员/订阅服务和导航；替换 EmptyBackend 与空浏览器处理。','多站点切换、管理操作服务端确认、权限/网络失败、浏览器回跳与跨页面状态一致。'),
 ('reading',r'page$|reader|readinglist|savedpages|offline|history|search|feed|home|main$|navtab|activitytab|places|games|random|yearinreview|watchlist|categories|topics|wiktionary|language|readaloud|readingchallenge',
  '阅读、发现、搜索与内容集合','整合文章/内容渲染、搜索、推荐、历史、收藏、离线及相关入口；保留服务端数据和多语言状态。','真实内容加载、分页/搜索、保存与离线打开、多语言、深链、返回和重启；跨功能数据一致。'),
 ('support_analytics',r'support|help|rageshake|shakereport|logsubmit|log|crash|analytic|stats|events|engagement|review|whatsnew|announcement|megaphone|banner|badges|quickstart|blogging|bloganuary',
  '客服、统计、诊断与用户运营','接入反馈、统计聚合、上报与运营入口；区分业务规则、外部传输和用户授权。','统计数据与筛选范围、上报时机/去重/失败恢复、授权开关及客服真实入口。'),
 ('transport',r'matrix|libsignal|network|net$|transport|service$|dataclient|fluxc|proxy|s3$|csrf|connectivity|wellknown|rustls|wire-handler|http',
  '协议、网络与服务仓储','按各版本依赖锁定服务协议、原生 SDK、序列化、重试/取消与错误映射，提供产品和测试两种依赖装配。','真实/集成服务端协议测试、认证刷新、断网/超时/取消及重连；测试替身不能进入发布构建。'),
 ('shell',r'app$|application_root|appnav|appconfig|appicon|activity$|deeplink|modules|dependencies|composition|ui$|viewmodel$|models$|model$|repositories|resolver|provider|architecture',
  '应用壳、导航与共享状态','统一 Ability、路由、账户上下文和依赖装配；同一版本所有任务功能在同一客户端共存。','无 evaluator 普通启动；全局导航、深链、跨任务功能切换和生命周期恢复。'),
 ('foundation',r'.*','基础组件、资源与构建适配','逐项确认组件/资源/工具类的真实调用方和平台等价实现；未识别的业务分支必须补入对应功能规格。','组件输入输出、错误边界、无障碍/国际化/主题和调用方回归；不得因属于工具模块便默认为不适用。')
]

def category(unit):
    return next(row for row in RULES if re.search(row[1],unit,re.I))

def load_source_map(path):
    with gzip.open(path,'rt',encoding='utf-8') as f:
        return {r['path']:r['blob'] for r in map(json.loads,f)}


def load_version_sources(project, version):
    path = OUT / version['path']
    inventory = read(path)
    if (inventory['projectId'], inventory['ref'], inventory['commit']) != (project, version['ref'], version['commit']):
        raise ValueError(f'{path}: inventory identity differs from version index')
    units = {unit['id']: {entry['path']: entry['blob'] for entry in unit['sourceFiles']}
             for unit in inventory['capabilityUnits']}
    if len(units) != version['capabilityUnits'] or sum(map(len, units.values())) != version['productionSourceFiles']:
        raise ValueError(f'{path}: incomplete domain source inventory')
    with gzip.open(path.parent / 'git-tree.jsonl.gz', 'rt', encoding='utf-8') as stream:
        tree = {row['path']: row for row in map(json.loads, stream)}
    return units, tree


def source_reuse_map(project):
    """Group exact domain sources and expose context changes for each adjacent release."""
    directory = OUT / project
    versions = read(directory / 'versions.json')['versions']
    relations = read(directory / 'version-relations.json')['relations']
    if len(relations) != len(versions) - 1:
        raise ValueError(f'{project}: missing adjacent version relations')
    groups = collections.defaultdict(list)
    edges = []
    preceding = None
    for index, version in enumerate(versions):
        units, tree = load_version_sources(project, version)
        domain_hashes = {}
        for unit, files in sorted(units.items()):
            # Paths and blobs must both agree, including moves between packages.
            signature = hashlib.sha256(json.dumps(sorted(files.items()), separators=(',', ':')).encode()).hexdigest()
            groups[(unit, signature)].append(version['ref'])
            domain_hashes[unit] = signature

        relevant = {path: entry for path, entry in tree.items() if entry['classification'] in REVIEW_CLASSES}
        if preceding is not None:
            old_version, old_hashes, old_files = preceding
            relation = relations[index - 1]
            if (relation['fromRef'], relation['fromCommit'], relation['toRef'], relation['toCommit']) != (
                    old_version['ref'], old_version['commit'], version['ref'], version['commit']):
                raise ValueError(f"{project}: relation disagrees with inventory at {version['ref']}")
            counts = collections.Counter()
            for path in old_files.keys() | relevant.keys():
                before = old_files.get(path)
                after = relevant.get(path)
                if before != after:
                    counts.update({entry['classification'] for entry in (before, after) if entry is not None})
            edges.append({
                'fromRef': relation['fromRef'], 'toRef': relation['toRef'],
                'relationship': relation['relationship'], 'mergeBase': relation['mergeBase'],
                'identicalSourceDomains': sorted(unit for unit in old_hashes.keys() & domain_hashes.keys()
                                                 if old_hashes[unit] == domain_hashes[unit]),
                'changedSourceDomains': sorted(unit for unit in old_hashes.keys() & domain_hashes.keys()
                                               if old_hashes[unit] != domain_hashes[unit]),
                'addedDomains': sorted(domain_hashes.keys() - old_hashes.keys()),
                'removedDomains': sorted(old_hashes.keys() - domain_hashes.keys()),
                'changedTrackedContext': dict(sorted(counts.items())),
            })
        preceding = (version, domain_hashes, relevant)

    records = sum(len(refs) for refs in groups.values())
    return {
        'projectId': project,
        'versions': [{key: version[key] for key in ('ref', 'commit', 'consumers')} for version in versions],
        'domainVersionRecords': records, 'distinctDomainSourceStates': len(groups),
        'repeatedDomainVersionRecords': records - len(groups),
        'domains': [{'id': unit, 'sourceSha256': signature, 'refs': refs}
                    for (unit, signature), refs in sorted(groups.items())],
        'adjacentVersionChanges': edges,
        'scope': 'Exact Android domain source matches for review reuse. Each version still needs variant, dependency, '
                 'resource, runtime configuration and caller checks, plus its own regression evidence.',
    }


def compare_inventory_pair(project, base_ref, final_ref):
    """Show source reuse candidates and the other tracked changes to review."""
    target = OUT / project
    versions = {v['ref']: v for v in read(target / 'versions.json')['versions']}
    missing = sorted({base_ref, final_ref} - versions.keys())
    if missing:
        raise ValueError(f"{project}: refs absent from verified inventory: {', '.join(missing)}")

    before, old_tree = load_version_sources(project, versions[base_ref])
    after, new_tree = load_version_sources(project, versions[final_ref])
    common = before.keys() & after.keys()
    unchanged = sorted(unit for unit in common if before[unit] == after[unit])
    source_delta = {
        'sameDomainSource': unchanged,
        'changedDomainSource': sorted(common - set(unchanged)),
        'addedDomains': sorted(after.keys() - before.keys()),
        'removedDomains': sorted(before.keys() - after.keys()),
    }
    other_changes = collections.defaultdict(list)
    for path in sorted(old_tree.keys() | new_tree.keys()):
        old, new = old_tree.get(path), new_tree.get(path)
        if old == new:
            continue
        category = (new or old)['classification']
        if category == 'production_source':
            if not old or not new or (old['mode'], old['kind'], old['classification']) == (new['mode'], new['kind'], category):
                continue
            category = 'production_source_metadata'
        other_changes[category].append({
            'path': path,
            'change': 'modified' if old and new else 'added' if new else 'removed',
            'baseBlob': old['blob'] if old else None,
            'finalBlob': new['blob'] if new else None,
            'baseMode': old['mode'] if old else None,
            'finalMode': new['mode'] if new else None,
        })
    return {
        'projectId': project,
        'base': {'ref': base_ref, 'commit': versions[base_ref]['commit'], 'domains': len(before)},
        'final': {'ref': final_ref, 'commit': versions[final_ref]['commit'], 'domains': len(after)},
        'sourceCounts': {kind: len(units) for kind, units in source_delta.items()},
        'sourceDelta': source_delta,
        'otherTrackedChangeCounts': {kind: len(files) for kind, files in sorted(other_changes.items())},
        'otherTrackedChanges': dict(sorted(other_changes.items())),
        'scope': 'Static reuse candidates. Review dependencies, resources, variant, runtime configuration and callers; validate each installed version independently.',
    }

def check_android_build_evidence(report_paths):
    """Join actual Android variant evidence to the frozen commits without publishing snapshots."""
    planned = read(OUT/'shared-baseline-lock.plan.json')['snapshots']
    by_commit = {row['androidCommit']: row for row in planned}
    if len(by_commit) != len(planned):
        raise ValueError('An Android commit is shared between projects; resolve the build identity explicitly')
    rows = []
    for report_path in report_paths:
        path = (ROOT / report_path).resolve()
        if not path.is_relative_to(ROOT/'audits') or not path.is_file():
            raise ValueError(f'Android evidence must be an audit report: {report_path}')
        report = read(path)
        if not isinstance(report, dict):
            raise ValueError(f'Android evidence must be a JSON object: {report_path}')
        commit = report.get('androidCommit') or report.get('sourceCommit')
        variant = report.get('variant')
        if (report.get('passed') is not True or report.get('agentResult') is not False or not isinstance(commit, str) or
            commit not in by_commit or not isinstance(variant, str) or not re.fullmatch(r'[A-Za-z0-9]+', variant)):
            raise ValueError(f'Incomplete or unknown Android build identity: {report_path}')
        if report.get('sourceCommit') not in (None, commit):
            raise ValueError(f'Conflicting Android commits in {report_path}')
        snapshot = by_commit[commit]
        artifacts = report.get('artifacts') or ([report['artifact']] if 'artifact' in report else [])
        if not isinstance(artifacts, list):
            raise ValueError(f'Android artifacts must be a list in {report_path}')
        hashes = []
        for artifact in artifacts:
            if not isinstance(artifact, dict) or not isinstance(artifact.get('path'), str):
                raise ValueError(f'Invalid Android artifact in {report_path}')
            apk = (ROOT / artifact['path']).resolve()
            if not apk.is_relative_to(ROOT) or apk.suffix.lower() != '.apk' or not apk.is_file():
                raise ValueError(f'Android artifact is unavailable for local verification: {artifact["path"]}')
            with apk.open('rb') as stream:
                digest = hashlib.file_digest(stream, 'sha256').hexdigest()
            if digest != artifact.get('sha256') or (artifact.get('bytes') is not None and apk.stat().st_size != artifact['bytes']):
                raise ValueError(f'Android artifact does not match its build receipt: {apk}')
            hashes.append(digest)
        recorded_hash = report.get('apkSha256')
        if not hashes and report.get('platform') == 'android' and isinstance(recorded_hash, str):
            if re.fullmatch(r'[0-9a-f]{64}', recorded_hash):
                hashes.append(recorded_hash)
        if not hashes:
            raise ValueError(f'No verified Android artifact identity in {report_path}')
        rows.append({
            'projectId':snapshot['projectId'],'androidRef':snapshot['androidRef'],'androidCommit':commit,
            'variant':variant,'reportPath':path.relative_to(ROOT).as_posix(),'apkSha256':sorted(set(hashes)),
            'verification':'apk_rehashed' if artifacts else 'archived_device_report',
            'controlledService':bool(report.get('controlledService') or report.get('controlledCloud') or
                                     report.get('integrationBindings')),
        })
    return {'scope':'Android variant evidence for the frozen commits. Snapshot and behavioral release gates remain authoritative.',
            'agentResult':False,'coveredCommits':len({row['androidCommit'] for row in rows}),
            'plannedCommits':len(planned),'builds':rows}


def main():
    accepted=read(ROOT/'accepted_tasks.json');old=read(ROOT/'audits/full_app_parity_20261210/inventory.json')
    taskmap={(t['projectId'],t['taskId']):t for t in old['tasks']}
    historical=read(ROOT/'elementx_harmony_full/verification/migration-map.json')['mappings']
    totals=[];globaltasks=[];locks=[];dependency_gaps=[];allversions={}
    for project in ['element-x-android','signal-android','wordpress-android','wikipedia-android']:
        target=OUT/project;vs=read(target/'versions.json')['versions'];units=read(target/'capability-units.json')['units'];acq=read(OUT/(project+'-sources.json'))
        repo=ROOT/acq['cachePath'];capability_rows=[];sourcecache={};relations=[]
        shallow=subprocess.run(['git','-C',str(repo),'rev-parse','--is-shallow-repository'],env=ENV,check=True,capture_output=True,text=True).stdout.strip()
        if shallow!='false':
            raise RuntimeError(f'{project}: fetch commit history before classifying ancestry; shallow history is insufficient')
        for i,v in enumerate(vs):
            allversions[(project,v['ref'])]=v
            locks.append({'projectId':project,'androidRef':v['ref'],'androidCommit':v['commit'],
                          'androidTree':next(x['tree'] for x in acq['versions'] if x['ref']==v['ref']),
                          'consumers':v['consumers'],'plannedSharedClient':f'clients/{project}/',
                          'plannedSnapshotKey':f'{project}@{v["commit"]}',
                          'productVariant':'requires_explicit_variant_lock_before_build',
                          'harmonySnapshotCommit':None,'status':'planned_not_implemented'})
            if i:
                previous=vs[i-1]
                result=subprocess.run(['git','-C',str(repo),'merge-base','--is-ancestor',previous['commit'],v['commit']],env=ENV,capture_output=True)
                merge=subprocess.run(['git','-C',str(repo),'merge-base',previous['commit'],v['commit']],env=ENV,capture_output=True,text=True)
                relations.append({'fromRef':previous['ref'],'toRef':v['ref'],'fromCommit':previous['commit'],'toCommit':v['commit'],
                                  'relationship':'ancestor' if result.returncode==0 else 'divergent_or_reverse' if result.returncode==1 else 'unresolved',
                                  'mergeBase':merge.stdout.strip() if merge.returncode==0 else None})
        for u in units:
            rule=category(u['id']);evidence=[]
            for tid in u['relatedTaskIds']:
                t=taskmap[(project,tid)]
                evidence.append({'kind':'task_slice','taskId':tid,'paths':[v['sourceRoot'] for v in t['roles'].values()],
                                 'limitation':'Task scope only; not proof of complete unit coverage at every Android version.'})
            if project=='element-x-android':
                for h in historical:
                    mod=h['source_module']
                    if mod==u['id'] or mod.startswith(u['id']+'/'):
                        paths=[f'elementx_harmony_full/{p}' for p in h.get('target_paths',[]) if (ROOT/'elementx_harmony_full'/p).exists()]
                        if paths:evidence.append({'kind':'historical_partial_mapping','sourceRef':'v26.04.0','module':mod,'disposition':h['disposition'],'paths':paths,'limitation':'Historical module mapping, not current full-parity proof.'})
            status='partial_implementation_evidence' if evidence else 'full_product_mapping_not_established'
            priority='P0' if rule[0] in {'security','storage','transport','shell'} else 'P1'
            capability_rows.append({'unitId':u['id'],'category':rule[0],'scope':rule[2],'versions':u['versions'],
                                    'sourcePathExamples':u['sourcePathExamples'][:6],
                                    'sourcePathInventory':'capability-units.json (complete paths), per-version inventory and source-index archives',
                                    'relatedTaskIds':u['relatedTaskIds'],'harmonyEvidence':evidence,'migrationStatus':status,
                                    'priority':priority,'requiredWork':rule[3],'acceptance':rule[4],
                                    'verifiedPorted':False,'gapMeaning':'No full-unit completion claimed; associations use task-declared paths/type names or historical mappings. Absence of verified mapping is not proof that no reusable code exists.'})
        dump(target/'migration-gaps.json',{'projectId':project,'units':capability_rows,
                                         'statusPolicy':'Task calibration status unchanged. Static candidate mappings are not full-product equivalence.',
                                         'classificationPolicy':'Categories are planning groups inferred from module/package names; task associations use declared source paths or original YAML type names. Ambiguous behaviors require manual specification, never auto-exclusion.'})
        dump(target/'version-relations.json',{'projectId':project,'relations':relations,'scope':'Consecutive snapshots by commit date; merge-base verified using upstream commit history. Divergent branches must remain separate until explicitly merged.'})
        lines=[f'# {project} 全版本功能域与鸿蒙缺口','',
               '每行是源码支持的模块/包级功能或基础设施域，不是独立用户功能数量，也不是迁移完成率。目录存在不能证明业务等价；下表的“局部实现证据”仍需逐版本验收。',
               '',f'共 {len(vs)} 个版本、{len(units)} 个去重源码域。详细记录：[migration-gaps.json](migration-gaps.json)、[capability-units.json](capability-units.json)。','',
               '## 版本清单','', '| Android ref | Commit | 主源码文件 | 功能/基础设施域 | 消费任务 |','|---|---|---:|---:|---|']
        for v in vs:
            consumers=', '.join(x['taskId']+':'+x['role'] for x in v['consumers'])
            lines.append(f"| [{v['ref']}]({Path(v['path']).parent.name}/inventory.json) | `{v['commit'][:12]}` | {v['productionSourceFiles']} | {v['capabilityUnits']} | {consumers} |")
        lines+=['','## 功能域清单与迁移工作','', '| 源码功能域 | 类别 | 出现版本数 | 已有鸿蒙证据 | 缺口 / 下一步 | 优先级 |','|---|---|---:|---|---|---|']
        for u in capability_rows:
            ev=[]
            for e in u['harmonyEvidence']:
                if e['kind']=='task_slice':ev.append(f"[{e['taskId']}](../../../{e['paths'][-1]})")
            if any(e['kind']=='historical_partial_mapping' for e in u['harmonyEvidence']):ev.append('[完整重建的历史局部映射](../../../elementx_harmony_full/verification/migration-map.json)')
            lines.append(f"| `{u['unitId']}` | {u['scope']} | {len(u['versions'])} | {'；'.join(ev) or '未建立完整映射'} | {u['requiredWork']} | {u['priority']} |")
        lines+=['','## 各类验收要求','']
        for rule in RULES:
            if any(u['category']==rule[0] for u in capability_rows):lines.append(f'- **{rule[2]}**：{rule[4]}')
        (target/'README.md').write_text('\n'.join(lines)+'\n',encoding='utf-8')
        for task in [t for t in accepted['tasks'] if t['projectId']==project]:
            t=taskmap[(project,task['taskId'])];b=t['androidBoundary']['baseRef'];f=t['androidBoundary']['finalRef']
            for ref in [b,f]:
                if ref not in sourcecache:
                    v=allversions[(project,ref)];sourcecache[ref]=load_source_map((OUT/v['path']).parent/'production-source-index.jsonl.gz')
            before,after=sourcecache[b],sourcecache[f]
            added=sorted(set(after)-set(before));removed=sorted(set(before)-set(after));modified=sorted(x for x in set(before)&set(after) if before[x]!=after[x])
            related=[u['unitId'] for u in capability_rows if task['taskId'] in u['relatedTaskIds']]
            globaltasks.append({'projectId':project,'taskId':task['taskId'],'baseRef':b,'baseCommit':allversions[(project,b)]['commit'],
                                'finalRef':f,'finalCommit':allversions[(project,f)]['commit'],'taskRelatedUnits':related,
                                'addedSourceFiles':added,'removedSourceFiles':removed,'modifiedSourceFiles':modified,
                                'baseSnapshotKey':f"{project}@{allversions[(project,b)]['commit']}",
                                'finalSnapshotKey':f"{project}@{allversions[(project,f)]['commit']}",
                                'requiredRegression':'All production units present in base, plus final delta; preserve existing features outside the task contract.',
                                'calibrationStatus':'unchanged_complete_as_previously_recorded','agentResult':'not_started'})
        totals.append({'projectId':project,'acceptedTasks':sum(t['projectId']==project for t in accepted['tasks']),
                       'versions':len(vs),'uniqueSourceUnits':len(units),
                       'unitsWithPartialHarmonyEvidence':sum(u['migrationStatus']=='partial_implementation_evidence' for u in capability_rows),
                       'unitsWithoutVerifiedFullMapping':sum(u['migrationStatus']=='full_product_mapping_not_established' for u in capability_rows),
                       'fullUnitParityVerified':0,'divergentConsecutiveSnapshots':sum(r['relationship']!='ancestor' for r in relations),
                       'earliestRef':vs[0]['ref'],'latestRef':vs[-1]['ref']})
    assert len(locks)==64 and len(globaltasks)==38
    dependency_rows=[];submodules=[]
    for (project,ref),v in sorted(allversions.items()):
        inv=read(OUT/v['path'])
        for cat in inv['versionCatalogs']:
            content=cat.get('content',{});versions=content.get('versions',{})
            for alias,lib in content.get('libraries',{}).items():
                if not re.search(r'matrix.*sdk|matrix.*rust|libsignal|ringrtc|wordpress.*rs|gutenberg|media3|exoplayer|glance|firebase.*messag|workmanager|room.*runtime|sqlcipher|react',alias,re.I):continue
                if isinstance(lib,str):
                    parts=lib.split(':');coordinate=':'.join(parts[:2]);version=parts[2] if len(parts)>2 else None
                else:
                    coordinate=lib.get('module') or ':'.join([lib.get('group',''),lib.get('name','')]);version=lib.get('version')
                    if isinstance(version,dict):version=versions.get(version.get('ref'),version)
                dependency_rows.append({'projectId':project,'ref':ref,'commit':v['commit'],'alias':alias,'coordinate':coordinate,'declaredVersion':version,
                                        'sourcePath':cat['path'],'sourceBlob':cat['blob'],'harmonyStatus':'requires_platform_equivalent_or_native_bridge_verification',
                                        'note':'Declared application dependency; transitive/source/ABI closure is not claimed complete.'})
        submodules += [{'projectId':project,'ref':ref,'commit':v['commit'],**s,'status':'source_not_acquired_requires_access_or_variant_scope_confirmation'} for s in inv['submodules']]
    dump(OUT/'dependency-boundaries.json',{'selectedDependencies':dependency_rows,'submodules':submodules,
                                          'enterpriseAccessProbe':{'date':'2026-12-10','repository':'https://github.com/element-hq/element-android-enterprise.git','result':'Anonymous ls-remote requested authentication; no source obtained.'},
                                          'scope':'Selected high-risk dependencies; all direct version catalogs and build declarations remain in each version inventory. This is not a resolved transitive dependency closure.'})
    dump(OUT/'shared-baseline-lock.plan.json',{'status':'design_only','asOf':'2026-12-10','identity':'project + peeled Android commit + explicitly locked product variant; Harmony version commit required before release.',
                                              'agentResult':'deferred','snapshots':locks})
    dump(OUT/'task-upgrade-matrix.json',{'tasks':globaltasks,'scope':'Direct base/final first-party source delta for all 38 tasks; includes changes outside benchmark cases.'})
    dump(OUT/'summary.json',{'asOf':'2026-12-10','projects':totals,'acceptedTasks':38,'taskRoles':76,'sourceVersionRefs':64,
                             'uniqueProjectCommits':len({(s['projectId'],s['androidCommit']) for s in locks}),
                             'uniqueSourceUnits':sum(t['uniqueSourceUnits'] for t in totals),'scope':'Full first-party Git-tree and source-domain inventory, not exhaustive validated behavioral equivalence.',
                             'agentResult':'not_started','acceptedTaskCalibrationStatus':'unchanged'})
    print(json.dumps(totals,ensure_ascii=False,indent=2))

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument('--compare', nargs=3, metavar=('PROJECT', 'BASE_REF', 'FINAL_REF'),
                       help='Print a read-only version comparison from the existing inventories')
    modes.add_argument('--reuse-map', nargs='?', const='all', choices=('all', *PROJECTS), metavar='PROJECT',
                       help='Group exact Android domain sources and list release boundaries to review')
    modes.add_argument('--android-build-evidence', type=Path, nargs='+', metavar='REPORT',
                       help='Verify Android APK hashes and match the observed variants to frozen commits')
    args = parser.parse_args()
    if args.compare:
        if args.compare[0] not in PROJECTS:
            parser.error('unknown project in --compare')
        try:
            print(json.dumps(compare_inventory_pair(*args.compare), ensure_ascii=False, indent=2))
        except ValueError as error:
            parser.error(str(error))
    elif args.reuse_map:
        try:
            projects = PROJECTS if args.reuse_map == 'all' else (args.reuse_map,)
            print(json.dumps({'projects': [source_reuse_map(project) for project in projects]}, ensure_ascii=False, indent=2))
        except (ValueError, OSError) as error:
            parser.error(str(error))
    elif args.android_build_evidence:
        try:
            print(json.dumps(check_android_build_evidence(args.android_build_evidence), ensure_ascii=False, indent=2))
        except (ValueError, OSError) as error:
            parser.error(str(error))
    else:
        main()
