#!/usr/bin/env bash
# 在测试 ECS 上执行。默认预览，--apply 永久删除列出的本地资源。
set -euo pipefail
set -f

case "${1:---preview}" in
  --preview|--apply) mode=${1:---preview} ;;
  *) echo "用法: bash $0 [--preview|--apply]" >&2; exit 2 ;;
esac
if (( $# > 1 )); then echo '参数过多' >&2; exit 2; fi

root=/opt/lab1
label=label=com.docker.compose.project=lab1
local_docker() { docker --host unix:///var/run/docker.sock "$@"; }
fail() { echo "$*" >&2; exit 1; }

# 与 server-release.sh 使用同一把锁；目录已删时仍可清理遗留的 Docker 资源。
if [[ -L $root || -L $root/deploy.lock ]]; then fail '部署根目录或锁文件是软链接，请先核对路径'; fi
if [[ $mode == --apply && -d $root ]]; then
  exec 9>>"$root/deploy.lock"
  flock -n 9 || fail '另一个部署或清理正在运行，本次已退出'
fi

inventory() {
  containers=$(local_docker ps -a --filter "$label" --format '{{.Names}}')
  networks=$(local_docker network ls --filter "$label" --format '{{.Name}}')
  volumes=$(local_docker volume ls --filter "$label" --format '{{.Name}}')
  # 发布器使用 lab1-服务名:版本号。精确匹配七个仓库，覆盖历史版本。
  images=$(local_docker image ls --format '{{.Repository}}:{{.Tag}}' |
    awk -F: '$1 ~ /^lab1-(frontend|d1|d2|d3|m1|m2|m3)$/ && $2 != "<none>"')
}

inventory
printf '主机 %s\n容器：%s\n网络：%s\n数据库及其他项目卷：%s\n应用镜像：%s\n' \
  "$(hostname)" "${containers:-无}" "${networks:-无}" "${volumes:-无}" "${images:-无}"
if [[ -d $root ]]; then echo "部署目录：${root}（含代码、历史版本及 shared/.env）"; fi
if [[ $mode == --preview ]]; then
  echo '当前为预览。确认是测试主机、已保存需要的数据并结束部署后，用 --apply 执行。'
  exit 0
fi

# Docker 名称和镜像标签均不含空白；空列表自然跳过。任一步失败即停止，可重跑。
for name in $containers; do local_docker container rm -f -v "$name"; done
for name in $networks; do local_docker network rm "$name"; done
for name in $volumes; do local_docker volume rm "$name"; done
for name in $images; do local_docker image rm "$name"; done
inventory
[[ -z $containers$networks$volumes$images ]] || fail '仍有 lab1 资源，请核对上面的 Docker 输出后重跑'
cd /
rm -rf --one-file-system -- "$root"
[[ ! -e $root ]] || fail '部署目录仍存在，请检查目录中的挂载点'
echo 'lab1 已清空。可在 GitHub Actions 的 CI 工作流选择 main 重新部署。'
