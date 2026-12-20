"""Run the official sliding-sync proxy with private environment configuration."""
import json,os,pathlib,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
env=dict(os.environ);env.update(json.loads((ROOT/'_sources/integration-services/private/matrix-sliding-sync-env.json').read_text()))
sys.exit(subprocess.call([str(ROOT/'audits/native_dependency_migration_20261210/matrix-services-build-v1/syncv3.exe')],env=env,cwd=ROOT/'_sources/integration-services/matrix-runtime'))
