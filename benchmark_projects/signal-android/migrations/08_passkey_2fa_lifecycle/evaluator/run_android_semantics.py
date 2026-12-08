#!/usr/bin/env python3
from __future__ import annotations
import argparse, base64, contextlib, fcntl, hashlib, json, os, re, subprocess
from pathlib import Path
from typing import Any

ADB = os.environ.get("ADB", str(Path.home() / "Library/Android/sdk/platform-tools/adb"))
SERIAL = os.environ.get("ANDROID_SERIAL", "emulator-5554")
RUNNER = "org.signal.benchmark.passkey.evaluator.PasskeyInstrumentation"

def adb(*parts: str, timeout: int = 120, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run([ADB, "-s", SERIAL, *parts], text=True, capture_output=True, timeout=timeout, check=check)
def sha256(path: Path) -> str:
    value = hashlib.sha256();
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""): value.update(chunk)
    return value.hexdigest()
def source_inventory(project: Path) -> list[dict[str, Any]]:
    return [{"path": str(path.relative_to(project)), "sha256": sha256(path), "bytes": path.stat().st_size}
            for path in sorted((project / "app/src/main/java").rglob("*.java"))]
def code_generation_metric(sources: list[dict[str, Any]], role: str, output: Path) -> dict[str, Any]:
    encoded = json.dumps(sources, sort_keys=True, separators=(",", ":")).encode()
    kind = "source_snapshot_control" if role == "agent" and "control" in output.stem else "source_snapshot"
    if role == "agent" and "control" not in output.stem: kind = "candidate_patch_metric_required"
    return {"passed": None, "kind": kind, "changedProductionFiles": [], "sourceSnapshot": {"fileCount": len(sources), "sha256": hashlib.sha256(encoded).hexdigest(), "files": sources}}
def encode(value: dict[str, Any]) -> str:
    return base64.urlsafe_b64encode(json.dumps(value, separators=(",", ":")).encode()).decode().rstrip("=")
def app_id(project: Path) -> str:
    match = re.search(r"applicationId\s+['\"]([^'\"]+)", (project / "app/build.gradle").read_text())
    if not match: raise RuntimeError("applicationId missing")
    return match.group(1)
def effects(episode: dict[str, Any]) -> list[dict[str, Any]]: return episode["after"]["effects"]
def count(episode: dict[str, Any], name: str) -> int: return sum(item.get("name") == name for item in effects(episode))
def last_action(episode: dict[str, Any]) -> dict[str, Any]:
    actions = episode["after"]["actions"]; return actions[-1] if actions else {}

def semantic_checks(key: str, episode: dict[str, Any]) -> list[bool]:
    after = episode["after"]; state = after["state"]; action = last_action(episode); names = [item.get("name") for item in effects(episode)]
    if key == "start_registration":
        return [state.get("dialog") == "in_progress" and action.get("name") == "create_passkey" and action.get("relyingPartyId") == "login.signal.org",
                action.get("userHandle") == [1,2,3] and action.get("allowedAlgorithms") == [-7] and count(episode,"startWebAuthnRegistration") == 1,
                "finishWebAuthnRegistration" not in names]
    if key == "start_network_failure":
        return [state.get("dialog") == "none", action.get("name") == "show_passkey_creation_failed" and count(episode,"startWebAuthnRegistration") == 1, "finishWebAuthnRegistration" not in names]
    if key == "start_capacity_reached":
        raw_dialog=state.get("dialog",{}); dialog=raw_dialog if isinstance(raw_dialog,dict) else {}; return [dialog.get("name") == "max_two_factor_methods" and dialog.get("maxMethods") == 10, after["actions"] == [], "finishWebAuthnRegistration" not in names]
    if key == "provider_cancel":
        return [state.get("dialog") == "none" and after["actions"] == [], "finishWebAuthnRegistration" not in names, state.get("unsupportedPasskeyEvent") is None]
    if key == "finish_registration_success":
        method=action.get("method",{}); finish=next((item for item in effects(episode) if item.get("name")=="finishWebAuthnRegistration"),{})
        return [finish.get("attestationObject")==[4,5,6] and finish.get("clientDataJson")==episode["event"]["clientDataJson"] and count(episode,"finishWebAuthnRegistration")==1,
                state.get("dialog")=="none" and action.get("name")=="navigate_to_name_new_passkey",
                method=={"id":9,"kind":"passkey","name":None,"createdAt":1700000000000}]
    if key == "finish_registration_rejected":
        return [count(episode,"finishWebAuthnRegistration")==1, state.get("dialog")=="none" and action.get("name")=="show_passkey_creation_failed", all(item.get("name")!="navigate_to_name_new_passkey" for item in after["actions"])]
    if key == "select_passkey_fresh_challenge":
        return [state.get("step")=={"name":"choose_method","hasAuthenticatorApp":True} and state.get("dialog")=="passkey_in_progress",
                action.get("name")=="authenticate_with_passkey" and action.get("challenge")=="fresh" and action.get("allowedCredentialIds")==[[4,5,6]],
                count(episode,"startVerification")==2 and count(episode,"markVerified")==0]
    if key == "verify_assertion_success":
        return [count(episode,"verifyPasskey")==1 and count(episode,"markVerified")==1 and names.index("verifyPasskey") < names.index("markVerified"),
                state.get("dialog")=="none" and after["persistence"].get("verified") is True,
                action=={"name":"verified","method":"passkey"}]
    if key == "verify_assertion_rejected":
        return [count(episode,"verifyPasskey")==1 and count(episode,"markVerified")==0, state.get("dialog")=="passkey_failed" and after["persistence"].get("verified") is False, after["actions"]==[]]
    if key == "finish_capacity_reached":
        raw_dialog=state.get("dialog",{}); dialog=raw_dialog if isinstance(raw_dialog,dict) else {}
        return [dialog.get("name")=="max_two_factor_methods" and dialog.get("maxMethods")==10, after["actions"]==[], count(episode,"finishWebAuthnRegistration")==1]
    if key == "provider_creation_failure":
        return [state.get("dialog")=="none", action=={"name":"show_passkey_creation_failed"}, count(episode,"finishWebAuthnRegistration")==0]
    if key == "verified_reminder_waits_183_days":
        return [state.get("visible") is False, state.get("intervalDays")==183 and state.get("snoozeDays")==7, count(episode,"readReminderState")==1]
    return [state.get("visible") is True, state.get("intervalDays")==14 and state.get("snoozeDays")==7, count(episode,"readReminderState")==1]

def run(project: Path, role: str, output: Path) -> int:
    migration=Path(__file__).resolve().parents[1]; contract=json.loads((migration/"canonical/transitions.json").read_text()); package=app_id(project); test_package=package+".test"; sources=source_inventory(project)
    app_apk=project/"app/build/outputs/apk/debug/app-debug.apk"; test_apk=project/"app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk"
    rows=[]; episodes=[]; installed=False; error=""; api=None
    external=os.environ.get("LTB_ANDROID_DEVICE_LOCK_HELD")=="1"; lock_context=contextlib.nullcontext(None) if external else open("/tmp/long-term-benchmark-android-device.lock","a+")
    with lock_context as lock:
      if lock is not None: fcntl.flock(lock.fileno(),fcntl.LOCK_EX)
      try:
        if not app_apk.is_file() or not test_apk.is_file(): raise RuntimeError("application or instrumentation APK missing")
        api=int(adb("shell","getprop","ro.build.version.sdk").stdout.strip()); adb("install","-r","-t",str(app_apk)); adb("install","-r","-t",str(test_apk)); installed=True
        for case in contract["cases"]:
          call=adb("shell","am","instrument","-w","-e","caseKey",case["key"],"-e","given",encode(case["given"]),"-e","event",encode(case["event"]),f"{test_package}/{RUNNER}",timeout=90,check=False)
          if call.returncode or "INSTRUMENTATION_CODE: 0" not in call.stdout:
            rows.append({"caseId":case["caseId"],"key":case["key"],"traceDigest":case["traceDigest"],"status":"not_scored","reason":(call.stdout+call.stderr).strip()}); continue
          episode=json.loads(adb("exec-out","run-as",package,"cat","files/runtime-episode.json").stdout); episodes.append({"caseId":case["caseId"],"episode":episode,"instrumentation":call.stdout})
          values=semantic_checks(case["key"],episode); checks=[{"invariant":text,"passed":values[i],"evidence":{"before":episode["before"],"after":episode["after"]}} for i,text in enumerate(case["invariants"])]
          bound=episode.get("given")==case["given"] and episode.get("event")==case["event"] and episode.get("givenEstablished") is True and episode.get("commonEntryObserved") is True and episode.get("transitionExecuted") is True and bool(episode.get("productionCalls"))
          rows.append({"caseId":case["caseId"],"key":case["key"],"traceDigest":case["traceDigest"],"status":"pass" if bound and all(values) else "fail","productionSources":sources,"observed":episode["observed"],"checkpoints":[{"label":"before","state":episode["before"]},{"label":"after","state":episode["after"]}],"invariantChecks":checks,"runtimeBoundaryChecks":{"canonicalInputBound":bound,"pageOwnerId":episode.get("pageOwnerId"),"productionCalls":episode.get("productionCalls")}})
      except Exception as failure:
        error=str(failure); rows=[{"caseId":c["caseId"],"key":c["key"],"traceDigest":c["traceDigest"],"status":"not_scored","reason":error} for c in contract["cases"]]
      finally:
        if installed: adb("uninstall",test_package,check=False); adb("uninstall",package,check=False)
    output.parent.mkdir(parents=True,exist_ok=True); raw=output.with_suffix(".raw.json"); raw.write_text(json.dumps({"schemaVersion":1,"taskId":contract["taskId"],"platform":"android","role":role,"episodes":episodes},indent=2)+"\n")
    tally=lambda status:sum(row["status"]==status for row in rows); artifacts=[{"name":p.name,"sha256":sha256(p),"bytes":p.stat().st_size} for p in (app_apk,test_apk) if p.is_file()]
    report={"schemaVersion":1,"taskId":contract["taskId"],"platform":"android","role":role,"codeGeneration":code_generation_metric(sources,role,output),"observationMode":"runtime_state_transition","runtime":f"Android API{api} Activity page owner plus evaluator instrumentation","compile":{"passed":len(artifacts)==2,"artifacts":artifacts},"semantic":{"passed":tally("pass"),"failed":tally("fail"),"notScored":tally("not_scored"),"total":len(rows),"cases":rows},"diagnostics":{"adapter":"ready" if not error and tally("not_scored")==0 else "unavailable","transport":"adb_instrumentation","sourceObserver":False,"deviceSerial":SERIAL,"rawEvidence":{"path":raw.name,"sha256":sha256(raw),"bytes":raw.stat().st_size}}}
    output.write_text(json.dumps(report,indent=2)+"\n"); return 0 if not error and tally("not_scored")==0 else 2

if __name__=="__main__":
    parser=argparse.ArgumentParser(); parser.add_argument("--project",type=Path,required=True); parser.add_argument("--role",choices=("base","final","agent"),required=True); parser.add_argument("--output",type=Path,required=True); args=parser.parse_args(); raise SystemExit(run(args.project.resolve(),args.role,args.output.resolve()))
