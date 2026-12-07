#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "用法：bash grant-admin.sh [--server] 注册用户名"
  echo "默认操作脚本所在的本地项目。--server 使用服务器上的已发布版本。"
}

if [[ ${1:-} == --help ]]; then
  usage
  exit 0
fi

compose=(docker compose)
if [[ ${1:-} == --server ]]; then
  shift
  root=${LAB1_ROOT:-/opt/lab1}
  compose+=(-p lab1 --env-file "$root/shared/.env" -f "$root/current/compose.json")
else
  cd -- "$(dirname -- "$0")"
  compose+=(-f docker-compose.yml)
fi

if [[ $# != 1 || -z ${1:-} ]]; then
  usage >&2
  exit 2
fi

exec "${compose[@]}" exec -T d1 node scripts/grant-role.js "$1" SYSTEM_ADMIN
