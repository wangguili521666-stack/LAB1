#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
# Log durations without including environment values or credentials.
phase_started=$SECONDS
phase_done() { printf "[deploy] %s: %ss\n" "$1" "$((SECONDS - phase_started))"; phase_started=$SECONDS; }
ROOT=${LAB1_ROOT:-/opt/lab1}
mkdir -p "$ROOT/releases" "$ROOT/shared"
exec 9>"$ROOT/deploy.lock"
echo "[deploy] 等待发布锁" >&2
flock -w 900 9 || { echo '另一发布仍在运行'; exit 1; }
echo "[deploy] 已取得发布锁，等待 ${SECONDS}s" >&2
mode=${1:-status}
current=$(readlink -f "$ROOT/current" 2>/dev/null || true)
compose() { docker compose --project-name lab1 --env-file "$ROOT/shared/.env" -f "$1/compose.json" "${@:2}"; }
if [[ "$mode" == status ]]; then
  [[ -n "$current" && -f "$current/release.json" ]] || { echo '尚无已发布版本'; exit 1; }
  cat "$current/release.json"; compose "$current" ps; exit
fi
if [[ "$mode" == rollback ]]; then
  target=${2:?需要完整版本号}
  [[ "$target" =~ ^[a-f0-9]{40}-[a-z0-9]+-[0-9]+$ ]] || exit 2
  next="$ROOT/releases/$target"
  [[ -f "$next/release.json" && -f "$current/release.json" ]] || { echo '回滚版本不存在'; exit 1; }
  python3 - "$current/release.json" "$next/release.json" <<'PY'
import json,sys
assert json.load(open(sys.argv[1]))['schema']==json.load(open(sys.argv[2]))['schema'], 'Schema不同，禁止自动降级数据库；需要经过评审的前向兼容方案'
PY
elif [[ "$mode" == deploy ]]; then
  stage=${2:?需要同步目录}
  target=${3:?需要完整版本号}
  [[ "$target" =~ ^[a-f0-9]{40}-[a-z0-9]+-[0-9]+$ ]] || exit 2
  [[ "$(dirname "$stage")" == "$ROOT/incoming" && "$(basename "$stage")" =~ ^sync\.[a-zA-Z0-9]+$ ]] || exit 2
  python3 - "$stage/release.json" "$target" <<'PYTHON'
import json,sys
with open(sys.argv[1]) as f:
    meta=json.load(f)
if meta['release'] != sys.argv[2] or meta['release'] != f"{meta['revision']}-{meta['run']}-{meta['attempt']}":
    sys.exit('发布编号不匹配')
PYTHON
  next="$ROOT/releases/$target"
  if [[ -d "$next" ]]; then
    cmp "$stage/release.json" "$next/release.json"
  fi
  if [[ ! -f "$ROOT/shared/.env" ]]; then
    python3 - "$stage/.env.example" "$ROOT/shared/.env" <<'PY'
import sys,secrets,re,os
s=open(sys.argv[1]).read()
s=re.sub(r'^([A-Z][A-Z0-9_]*)=(.*)$',lambda m:m[1]+'='+secrets.token_hex(32) if any(x in m[1] for x in ['PASSWORD','TOKEN','SECRET']) else m[0],s,flags=re.M)
with open(sys.argv[2],'x') as f:f.write(s+'\nLAB1_PORT=80\n')
os.chmod(sys.argv[2],0o600)
PY
  fi
  if [[ ! -d "$next" ]]; then
    ln -s "$ROOT/shared/.env" "$stage/.env"
    compose "$stage" config --quiet
    echo "[deploy] 正在 ECS 构建六个后端和前端镜像"
    for service in d1 d2 d3 m1 m2 m3 frontend; do
      compose "$stage" build "$service"
    done
    docker image inspect mysql:8.0 >/dev/null 2>&1 || docker pull mysql:8.0
    phase_done "ECS 镜像构建"
    mv "$stage" "$next"
  fi
else echo '用法: server-release.sh deploy 同步目录 版本 | rollback 版本 | status'; exit 2; fi
compose "$next" config --quiet
healthy=true
phase_started=$SECONDS
for service in mysql d1 d2 d3 m1 m2 m3 frontend; do
  echo "[deploy] 正在启动并等待 $service 健康"
  if ! compose "$next" up -d --no-deps --no-build --pull never --wait --wait-timeout 600 "$service"; then
    echo "[deploy] 服务 $service 启动或健康检查失败" >&2
    compose "$next" ps --all "$service" --format '{{.Name}} {{.State}} {{.Status}}' >&2 || true
    healthy=false; break
  fi
  phase_done "服务 $service 就绪"
done
if [[ "$healthy" != true ]]; then
  echo '发布失败；未更新当前成功版本。请检查容器和迁移状态。' >&2
  exit 1
fi
# Only advance the pointer after all seven application services and MySQL are healthy.
[[ -z "$current" || ! -f "$current/release.json" ]] || ln -sfn "$current" "$ROOT/previous"
ln -sfn "$next" "$ROOT/current"
if [[ "$mode" == deploy ]]; then
  install -m 700 "$next/server-release.sh" "$ROOT/server-release.sh"
fi
python3 - "$next/release.json" "$mode" >> "$ROOT/deployments.jsonl" <<'PY'
import sys,json,datetime
x=json.load(open(sys.argv[1]));x.update(action=sys.argv[2],deployedAt=datetime.datetime.now(datetime.timezone.utc).isoformat());print(json.dumps(x))
PY
cat "$next/release.json"
