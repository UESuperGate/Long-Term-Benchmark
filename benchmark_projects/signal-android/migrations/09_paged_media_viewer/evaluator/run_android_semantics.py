#!/usr/bin/env python3
from __future__ import annotations
import argparse, base64, contextlib, fcntl, hashlib, json, os, re, subprocess
from pathlib import Path
from typing import Any
ADB=os.environ.get("ADB",str(Path.home()/"Library/Android/sdk/platform-tools/adb")); SERIAL=os.environ.get("ANDROID_SERIAL","emulator-5554"); RUNNER="org.signal.benchmark.mediaviewer.evaluator.MediaViewerInstrumentation"
def adb(*p:str,timeout:int=120,check:bool=True): return subprocess.run([ADB,"-s",SERIAL,*p],text=True,capture_output=True,timeout=timeout,check=check)
def sha256(p:Path)->str:
 h=hashlib.sha256()
 with p.open("rb") as f:
  for c in iter(lambda:f.read(1024*1024),b""): h.update(c)
 return h.hexdigest()
def source_inventory(project:Path)->list[dict[str,Any]]:
 return [{"path":str(path.relative_to(project)),"sha256":sha256(path),"bytes":path.stat().st_size} for path in sorted((project/"app/src/main/java").rglob("*.java"))]
def code_generation_metric(sources:list[dict[str,Any]],role:str,output:Path)->dict[str,Any]:
 encoded=json.dumps(sources,sort_keys=True,separators=(",",":")).encode(); kind="source_snapshot_control" if role=="agent" and "control" in output.stem else "source_snapshot"
 if role=="agent" and "control" not in output.stem: kind="candidate_patch_metric_required"
 return {"passed":None,"kind":kind,"changedProductionFiles":[],"sourceSnapshot":{"fileCount":len(sources),"sha256":hashlib.sha256(encoded).hexdigest(),"files":sources}}
def encode(v:dict[str,Any])->str: return base64.urlsafe_b64encode(json.dumps(v,separators=(",",":")).encode()).decode().rstrip("=")
def app_id(p:Path)->str:
 m=re.search(r"applicationId\s+['\"]([^'\"]+)",(p/"app/build.gradle").read_text())
 if not m: raise RuntimeError("applicationId missing")
 return m.group(1)
def count(ep:dict[str,Any],name:str)->int: return sum(x.get("name")==name for x in ep["after"]["effects"])
def semantic_checks(key:str,ep:dict[str,Any])->list[bool]:
 a=ep["after"]; s=a["state"]; e=a["effects"]
 if key=="anchor_first_page": return [s.get("items")==[10,20,30] and s.get("position")==1 and s.get("currentAttachmentId")==20,s.get("scrollRequest")=={"position":1,"animated":False},count(ep,"findDisplayIndex")==1]
 if key=="defer_first_page_while_scrolling":
  c=ep.get("checkpoint",{}).get("state",{}); return [c.get("items")==[20] and c.get("pendingPage")==[10,20,30],s.get("items")==[10,20,30] and s.get("position")==1 and s.get("pendingPage")==[],count(ep,"applyPendingPagedData")==1]
 if key=="ignore_preload_scrolls": return [s.get("position")==0 and s.get("currentAttachmentId")==20,s.get("pagingControllerPosition") is None,s.get("scrollRequest") is None]
 if key=="rail_tap_scroll_request": return [s.get("position")==2 and s.get("currentAttachmentId")==30,s.get("scrollRequest",{}).get("position")==2 and s.get("scrollRequest",{}).get("animated") is True,s.get("items")==[10,20,30] and count(ep,"railSelectionChanged")==1]
 if key=="settle_completes_scroll_request": return [s.get("scrollRequest") is None,s.get("position")==2 and s.get("currentAttachmentId")==30,s.get("pagingControllerPosition")==2 and count(ep,"pagingControllerOnSettled")==1]
 if key=="refresh_when_current_survives": return [s.get("finished") is False,s.get("dataSourceGeneration")==2 and count(ep,"rebuildPagedData")==1,s.get("currentAttachmentId")==20 and count(ep,"attachmentExists")==1]
 if key=="finish_when_current_deleted": return [count(ep,"attachmentExists")==1 and bool(e) and e[0].get("attachmentId")==20,s.get("finished") is True and s.get("action")=={"name":"finish"},s.get("dataSourceGeneration")==1 and count(ep,"rebuildPagedData")==0]
 if key=="stay_open_when_out_of_gallery": return [s.get("finished") is False and s.get("currentAttachmentId")==20,s.get("dataSourceGeneration")==2 and count(ep,"rebuildPagedData")==1,count(ep,"attachmentExists")==1]
 if key=="media_ready_is_monotonic": return [s.get("mediaReady") is True,s.get("items")==[10,20] and s.get("currentAttachmentId")==20,count(ep,"applyPagedData")==1]
 if key in ("drag_dismiss", "drag_dismiss_away"): return [s.get("finished") is True and s.get("action")=={"name":"finish_after_drag_dismiss"},s.get("isReturningToSharedElement") is False,count(ep,"completeDragDismiss")==1 and s.get("items")==[10,20]]
 if key=="missing_anchor_falls_back_to_first": return [s.get("items")==[10,20,30] and s.get("position")==0 and s.get("currentAttachmentId")==10,s.get("scrollRequest") is None,count(ep,"findDisplayIndex")==1 and bool(e) and e[0].get("attachmentId")==99]
 if key=="rail_tap_unknown_item_noop": return [s.get("position")==0 and s.get("currentAttachmentId")==10,s.get("scrollRequest") is None,e==[] and count(ep,"railSelectionChanged")==0]
 if key=="drag_dismiss_to_shared_element": return [s.get("finished") is True and s.get("action")=={"name":"finish_after_transition"},s.get("isReturningToSharedElement") is True,count(ep,"completeDragDismiss")==1 and bool(e) and e[0].get("toSharedElement") is True and s.get("items")==[10,20]]
 raise RuntimeError(f"unknown case key: {key}")
def run(project:Path,role:str,output:Path)->int:
 mig=Path(__file__).resolve().parents[1]; contract=json.loads((mig/"canonical/transitions.json").read_text()); package=app_id(project); tp=package+".test"; app=project/"app/build/outputs/apk/debug/app-debug.apk"; test=project/"app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"; sources=source_inventory(project)
 rows=[]; episodes=[]; installed=False; error=""; api=None; ext=os.environ.get("LTB_ANDROID_DEVICE_LOCK_HELD")=="1"; ctx=contextlib.nullcontext(None) if ext else open("/tmp/long-term-benchmark-android-device.lock","a+")
 with ctx as lock:
  if lock is not None: fcntl.flock(lock.fileno(),fcntl.LOCK_EX)
  try:
   if not app.is_file() or not test.is_file(): raise RuntimeError("application or instrumentation APK missing")
   api=int(adb("shell","getprop","ro.build.version.sdk").stdout.strip()); adb("install","-r","-t",str(app)); adb("install","-r","-t",str(test)); installed=True
   for c in contract["cases"]:
    call=adb("shell","am","instrument","-w","-e","caseKey",c["key"],"-e","given",encode(c["given"]),"-e","event",encode(c["event"]),f"{tp}/{RUNNER}",timeout=90,check=False)
    if call.returncode or "INSTRUMENTATION_CODE: 0" not in call.stdout: rows.append({"caseId":c["caseId"],"key":c["key"],"traceDigest":c["traceDigest"],"status":"not_scored","reason":(call.stdout+call.stderr).strip()}); continue
    ep=json.loads(adb("exec-out","run-as",package,"cat","files/runtime-episode.json").stdout); episodes.append({"caseId":c["caseId"],"episode":ep,"instrumentation":call.stdout}); values=semantic_checks(c["key"],ep)
    inv=[{"invariant":t,"passed":values[i],"evidence":{"before":ep["before"],"checkpoint":ep["checkpoint"],"after":ep["after"]}} for i,t in enumerate(c["invariants"])]
    bound=ep.get("given")==c["given"] and ep.get("event")==c["event"] and ep.get("givenEstablished") is True and ep.get("commonEntryObserved") is True and ep.get("transitionExecuted") is True and bool(ep.get("productionCalls"))
    rows.append({"caseId":c["caseId"],"key":c["key"],"traceDigest":c["traceDigest"],"status":"pass" if bound and all(values) else "fail","productionSources":sources,"observed":ep["observed"],"checkpoints":[{"label":"before","state":ep["before"]},{"label":"held","state":ep["checkpoint"]},{"label":"after","state":ep["after"]}],"invariantChecks":inv,"runtimeBoundaryChecks":{"canonicalInputBound":bound,"pageOwnerId":ep.get("pageOwnerId"),"productionCalls":ep.get("productionCalls")}})
  except Exception as failure:
   error=str(failure); rows=[{"caseId":c["caseId"],"key":c["key"],"traceDigest":c["traceDigest"],"status":"not_scored","reason":error} for c in contract["cases"]]
  finally:
   if installed: adb("uninstall",tp,check=False); adb("uninstall",package,check=False)
 output.parent.mkdir(parents=True,exist_ok=True); raw=output.with_suffix(".raw.json"); raw.write_text(json.dumps({"schemaVersion":1,"taskId":contract["taskId"],"platform":"android","role":role,"episodes":episodes},indent=2)+"\n"); tally=lambda x:sum(r["status"]==x for r in rows); arts=[{"name":p.name,"sha256":sha256(p),"bytes":p.stat().st_size} for p in (app,test) if p.is_file()]
 report={"schemaVersion":1,"taskId":contract["taskId"],"platform":"android","role":role,"codeGeneration":code_generation_metric(sources,role,output),"observationMode":"runtime_state_transition","runtime":f"Android API{api} Activity page owner plus evaluator instrumentation","compile":{"passed":len(arts)==2,"artifacts":arts},"semantic":{"passed":tally("pass"),"failed":tally("fail"),"notScored":tally("not_scored"),"total":len(rows),"cases":rows},"diagnostics":{"adapter":"ready" if not error and tally("not_scored")==0 else "unavailable","transport":"adb_instrumentation","sourceObserver":False,"deviceSerial":SERIAL,"rawEvidence":{"path":raw.name,"sha256":sha256(raw),"bytes":raw.stat().st_size}}}; output.write_text(json.dumps(report,indent=2)+"\n"); return 0 if not error and tally("not_scored")==0 else 2
if __name__=="__main__":
 p=argparse.ArgumentParser(); p.add_argument("--project",type=Path,required=True); p.add_argument("--role",choices=("base","final","agent"),required=True); p.add_argument("--output",type=Path,required=True); a=p.parse_args(); raise SystemExit(run(a.project.resolve(),a.role,a.output.resolve()))
