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
  archive=$(realpath "${2:?需要发布包}")
  echo "[deploy] 正在校验发布包"
  (cd "$(dirname "$archive")"; sha256sum -c "$(basename "$archive").sha256")
  phase_done "发布包校验"
  stage=$(mktemp -d "$ROOT/releases/.incoming.XXXXXX")
  trap 'rm -rf "${stage:-}"' EXIT
  # Validate each member before extracting it into the private staging directory.
  # Stream once: getmembers() followed by extractall() decompresses large images twice.
  echo "[deploy] 正在解压发布包"
  python3 - "$archive" "$stage" <<'PY'
import tarfile,sys,pathlib
with tarfile.open(sys.argv[1],mode='r|gz') as t:
 for m in t:
  p=pathlib.PurePosixPath(m.name)
  if p.is_absolute() or '..' in p.parts or not (m.isfile() or m.isdir()):
   raise ValueError('非法归档成员')
  t.extract(m,sys.argv[2],filter='data')
PY
  phase_done "发布包解压"
  target=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["release"])' "$stage/release.json")
  [[ "$target" =~ ^[a-f0-9]{40}-[a-z0-9]+-[0-9]+$ ]] || exit 2
  next="$ROOT/releases/$target"
  if [[ -d "$next" ]]; then
    cmp "$stage/release.json" "$next/release.json"
    rm -rf "$stage"
  else mv "$stage" "$next"; fi
  stage=''; trap - EXIT
  if [[ ! -f "$ROOT/shared/.env" ]]; then
    python3 - "$next/.env.example" "$ROOT/shared/.env" <<'PY'
import sys,secrets,re,os
s=open(sys.argv[1]).read()
s=re.sub(r'^([A-Z][A-Z0-9_]*)=(.*)$',lambda m:m[1]+'='+secrets.token_hex(32) if any(x in m[1] for x in ['PASSWORD','TOKEN','SECRET']) else m[0],s,flags=re.M)
with open(sys.argv[2],'x') as f:f.write(s+'\nLAB1_PORT=80\n')
os.chmod(sys.argv[2],0o600)
PY
  fi
  ln -sfn "$ROOT/shared/.env" "$next/.env"
  # Non-secret init scripts must be readable by the MySQL container user.
  chmod 755 "$next/db" "$next/db/init"
  find "$next/db/init" -type f -exec chmod 644 {} +
  images=(mysql:8.0)
  for service in d1 d2 d3 m1 m2 m3 frontend; do images+=("lab1-$service:$target"); done
  phase_done "发布目录准备"
  echo "[deploy] 正在检查及加载镜像"
  docker image inspect "${images[@]}" >/dev/null 2>&1 || docker load -i "$next/images.tar"
  phase_done "镜像检查及加载"
else echo '用法: server-release.sh deploy 包 | rollback 版本 | status'; exit 2; fi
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
