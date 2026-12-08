"""Exercise the real deployment script; Docker is a controlled external boundary."""
import unittest,tempfile,pathlib,subprocess,os,json
SCRIPT=pathlib.Path(__file__).with_name('server-release.sh').resolve()
class Releases(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory(); self.root=pathlib.Path(self.tmp.name).resolve(); self.bin=self.root/'bin'; self.bin.mkdir()
  for name,body in {'flock':'exit 0','docker':'echo "$*" >> "$LAB1_ROOT/docker.calls"; case " $* " in *" build "*) exit "${BUILD_EXIT:-0}";; *" up "*) exit "${DOCKER_EXIT:-0}";; esac; exit 0'}.items():
   p=self.bin/name;p.write_text('#!/bin/sh\n'+body+'\n');p.chmod(0o700)
  self.env={**os.environ,'LAB1_ROOT':str(self.root),'PATH':str(self.bin)+':'+os.environ['PATH']}
  (self.root/'shared').mkdir();(self.root/'shared/.env').write_text('')
 def tearDown(self): self.tmp.cleanup()
 def release(self,char,schema='same'):
  version=char*40+'-1-1';p=self.root/'releases'/version;p.mkdir(parents=True)
  (p/'release.json').write_text(json.dumps({'release':version,'schema':schema}));(p/'compose.json').write_text('{}');(p/'server-release.sh').write_text(SCRIPT.read_text());return p
 def run_script(self,*args): return subprocess.run(['bash',str(SCRIPT),*args],env=self.env,capture_output=True,text=True)
 def test_no_current_is_not_success(self): self.assertNotEqual(self.run_script('status').returncode,0)
 def test_invalid_rollback_id_rejected(self): self.assertNotEqual(self.run_script('rollback','../shared').returncode,0)
 def test_schema_change_blocks_rollback_before_docker(self):
  a=self.release('a');b=self.release('b','different');(self.root/'current').symlink_to(a)
  self.assertNotEqual(self.run_script('rollback',b.name).returncode,0);self.assertFalse((self.root/'docker.calls').exists());self.assertEqual((self.root/'current').resolve(),a)
 def test_unhealthy_rollback_does_not_advance_success_pointer(self):
  a=self.release('a');b=self.release('b');(self.root/'current').symlink_to(a);self.env['DOCKER_EXIT']='1'
  self.assertNotEqual(self.run_script('rollback',b.name).returncode,0);self.assertEqual((self.root/'current').resolve(),a)
 def test_compatible_rollback_changes_version_and_records_history(self):
  a=self.release('a');b=self.release('b');(self.root/'current').symlink_to(a)
  result=self.run_script('rollback',b.name);self.assertEqual(result.returncode,0,result.stderr);self.assertEqual((self.root/'current').resolve(),b);self.assertEqual((self.root/'previous').resolve(),a)
  record=json.loads((self.root/'deployments.jsonl').read_text());self.assertEqual(record['action'],'rollback');self.assertEqual(record['release'],b.name)
 def test_rollback_preserves_current_release_controller(self):
  a=self.release('a');b=self.release('b');(self.root/'current').symlink_to(a)
  controller=self.root/'server-release.sh';controller.write_text('new controller')
  result=self.run_script('rollback',b.name)
  self.assertEqual(result.returncode,0,result.stderr)
  self.assertEqual(controller.read_text(),'new controller')
 def synced(self):
  version='c'*40+'-1-1'
  stage=self.root/'incoming/sync.abc123'
  stage.mkdir(parents=True)
  (stage/'release.json').write_text(json.dumps(dict(release=version,revision='c'*40,run='1',attempt='1',schema='same')))
  (stage/'compose.json').write_text('{}')
  (stage/'server-release.sh').write_bytes(SCRIPT.read_bytes())
  return stage,version
 def test_deploy_builds_then_starts_services(self):
  stage,version=self.synced()
  result=self.run_script('deploy',str(stage),version)
  self.assertEqual(result.returncode,0,result.stderr)
  calls=(self.root/'docker.calls').read_text()
  self.assertLess(calls.index(' build frontend\n'),calls.index(' up '))
  self.assertEqual((self.root/'current').resolve(),self.root/'releases'/version)
  self.assertEqual((self.root/'current/.env').resolve(),self.root/'shared/.env')
 def test_build_failure_keeps_previous_version_running(self):
  previous=self.release('a');(self.root/'current').symlink_to(previous)
  stage,version=self.synced();self.env['BUILD_EXIT']='1'
  self.assertNotEqual(self.run_script('deploy',str(stage),version).returncode,0)
  self.assertEqual((self.root/'current').resolve(),previous)
  self.assertFalse((self.root/'releases'/version).exists())
  self.assertNotIn(' up ',(self.root/'docker.calls').read_text())
 def test_wrong_source_revision_is_rejected(self):
  stage,_=self.synced()
  result=self.run_script('deploy',str(stage),'d'*40+'-1-1')
  self.assertNotEqual(result.returncode,0)
  self.assertFalse((self.root/'docker.calls').exists())
if __name__=='__main__':unittest.main()
