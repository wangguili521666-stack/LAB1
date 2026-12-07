#!/usr/bin/env bash
set -Eeuo pipefail
: "${DEPLOY_HOST:?}" "${DEPLOY_KEY:?}" "${DEPLOY_KNOWN_HOSTS:?}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
chmod 700 "$work"
printf '%s\n' "$DEPLOY_KEY" > "$work/key"; chmod 600 "$work/key"
printf '%s\n' "$DEPLOY_KNOWN_HOSTS" > "$work/known_hosts"
options=(-i "$work/key" -o BatchMode=yes -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$work/known_hosts" -o ConnectTimeout=15 -o ServerAliveInterval=30 -o ServerAliveCountMax=3)
if [[ "${1:-deploy}" == rollback ]]; then
 [[ "${2:-}" =~ ^[a-f0-9]{40}-[a-z0-9]+-[0-9]+$ ]] || exit 2
 ssh "${options[@]}" "root@$DEPLOY_HOST" "bash /opt/lab1/server-release.sh rollback '$2'"
else
 archive=$(realpath "${2:?需要源码制品}")
 name=$(basename "$archive")
 [[ "$name" =~ ^source-([a-f0-9]{40}-[a-z0-9]+-[0-9]+)\.tar\.gz$ ]] || exit 2
 version=${BASH_REMATCH[1]}
 [[ "$version" == "${EXPECTED_RELEASE:?需要 CI 发布编号}" ]] || { echo '源码制品与选定 CI 版本不符' >&2; exit 1; }
 (cd "$(dirname "$archive")"; sha256sum -c "$name.sha256")
 mkdir "$work/source"
 python3 - "$archive" "$work/source" <<'PYTHON'
import pathlib, sys, tarfile
with tarfile.open(sys.argv[1], mode='r|gz') as bundle:
    for member in bundle:
        path = pathlib.PurePosixPath(member.name)
        if path.is_absolute() or '..' in path.parts or not (member.isfile() or member.isdir()):
            raise ValueError('非法归档成员')
        bundle.extract(member, sys.argv[2], filter='data')
PYTHON
 host="root@$DEPLOY_HOST"
 remote=$(ssh "${options[@]}" "$host" 'set -e; umask 077; mkdir -p /opt/lab1/incoming; mktemp -d /opt/lab1/incoming/sync.XXXXXXXX')
 [[ "$remote" =~ ^/opt/lab1/incoming/sync\.[a-zA-Z0-9]+$ ]] || exit 2
 cleanup() {
   ssh "${options[@]}" "$host" "rm -rf -- '$remote'" || true
   rm -rf "$work"
 }
 trap cleanup EXIT
 # Compare content because checkout timestamps vary between CI runs.
 basis=()
 if ssh "${options[@]}" "$host" 'test -d /opt/lab1/current'; then
   basis=(--link-dest=/opt/lab1/current)
 fi
 printf -v transport '%q ' ssh "${options[@]}"
 rsync -rlpcz --stats "${basis[@]}" -e "$transport" "$work/source/" "$host:$remote/"
 ssh "${options[@]}" "$host" "bash '$remote/server-release.sh' deploy '$remote' '$version'"
fi
