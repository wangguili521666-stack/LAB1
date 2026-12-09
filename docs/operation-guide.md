# 运行与使用手册

本手册从仓库根目录执行命令。当前交付平台为 GitHub Actions，CodeArts 文档仅保留历史参考。业务职责见根 README，逐条是否验收以 requirements/traceability.json 为准。

## 1. 普通用户：打开系统、注册和使用

已部署环境无需在个人电脑安装 Docker，请使用负责人提供的测试或生产网址，打开 `/login`。测试环境供联调验收，生产环境供正式使用；两个环境的账号和业务数据相互独立。

首次点击“创建账号”，填写用户名和密码，注册后默认学生角色。数据库账号、服务器登录账号均不能用于网页登录。登录后可进入座位预约、教室申请、物业报修、个人中心和我的消息；审批、派单、角色权限等功能由账号权限决定。完整业务规则见 [需求说明](requirements/demands.md)。

首个管理员由授权部署人员明确授予；本地环境在用户先注册后执行（将 USERNAME 替换为实际用户名）：

```bash
docker compose exec d1 node scripts/grant-role.js USERNAME SYSTEM_ADMIN
```

该命令改变权限，仅用于指定的管理员，不应给每个测试用户执行。角色和服务认证细节见 [集成架构](architecture/service-auth.md)。

本地运行 `bash start.sh` 后，D1 的 27 个演示用户共用测试密码 `123456`，包括 `demo_stu_01` 和 `demo_system`。账号清单见 [D1 人员种子](../backend/D1/seeds/002_demo_people.sql)。受限访问的测试服务器可在发布环境的 `/opt/lab1/shared/.env` 设置 `D1_ENABLE_DEMO_LOGINS=true`，发布包含此改动的版本后生效。正式生产默认关闭。将该变量设为 `false` 并重新部署，会撤回仍持有该共享密码的种子凭据。同名注册账号和已自行修改密码的用户保留原凭据。

## 2. 本地运行整个项目

需要 Git、已启动的 Docker Desktop（或 Docker Engine + Compose 插件）、Bash、openssl 和联网下载镜像/依赖的能力。只启动容器应用不要求本机 Node.js；运行 npm 测试命令要求 Node.js 22+、npm，发布脚本测试还需要 Python 3。

```bash
git clone git@github.com:wangguili521666-stack/LAB1.git
cd LAB1
bash start.sh
```

已有 lab1 文件夹时直接进入该目录执行最后一条命令，不必重复克隆。macOS 也可双击 `start.command`。Linux 请先启动 Docker 服务；脚本在 Docker 不可用时尝试的是 Docker Desktop。Windows 可在 WSL2 中执行 Bash 命令。

首次自动生成 `.env` 和随机密钥，创建 MySQL 六个独立库及账号，启动六后端与前端；后端先迁移和同步种子，再提供服务。访问脚本输出的网址，默认 `http://localhost:5173/login`。八个容器应全部 healthy；已有配置和数据卷保留。升级代码后再次执行 `bash start.sh`。

```bash
# 检查与排错
docker compose ps
docker compose logs --tail=100 mysql d1 d2 d3 m1 m2 m3 frontend
# 停止，保留业务数据
docker compose stop
```

不要用 `docker compose down -v` 作为升级或密码问题的解决方法。已有数据库修改 `.env` 不会自动修改库中密码。端口冲突可在 `.env` 修改 `FRONTEND_PORT` 后重启。本地前端是开发服务器，生产由发布镜像中的 Nginx 提供页面。

## 开发与发布

开发者使用 [测试说明](testing.md) 选择快速检查或隔离数据库验收。结构变更新增版本化 SQL，初始数据放在模块的 seeds 目录，登记和重放步骤见[数据库演进](database-evolution.md)。发布负责人按 [GitHub CI/CD 手册](github-cicd.md) 部署、检查版本或回滚。

本机已有初始化的 MySQL 时，也可在六个后端目录和 frontend 各执行一次 `npm ci`，再从根目录运行 `node scripts/run-local.mjs`。默认登录地址为 `http://127.0.0.1:15173/login`，日志在 `.local-logs/`，Ctrl+C 停止本次启动的服务。

## 教室与座位维护
系统管理员或拥有 resource:manage 且绑定学院的管理员登录后，进入“教室与座位”。新增教室不会自动生成座位，进入“管理座位”后逐个新增。维护或停用教室会阻止新预约，不表示删除已有预约；座位所属教室不可修改。普通用户无此入口，后台仍独立校验权限。

## 邮件配置
在部署环境私密 .env 中设置 SMTP_ENABLED=true、SMTP_HOST=smtp.qq.com、SMTP_PORT=465、SMTP_USER 和 SMTP_PASSWORD（SMTP授权码）。为 D1_D3_SERVICE_TOKEN 和 M1_D3_SERVICE_TOKEN 分别配置至少32字符随机密钥。测试/生产独立配置；本机 start.sh 会补齐服务密钥。不要提交真实授权码。生产已有shared/.env不会自动加入新变量，须在部署前配置。CI默认SMTP_ENABLED=false，不发送真实邮件。
迁移随服务启动自动运行。d3_email_jobs中SUBMITTED仅代表SMTP接受；FAILED需排查邮箱配置或用户地址。无需重建历史通知，启用后仅发送新产生的提醒。邮件发送前检查预约状态，但无法撤回已提交邮件。

## M2审计恢复
D3故障时审计留在m2_audit_outbox；M2每2秒重试，重启后继续，D3按事件ID幂等接收。不要删除待投递记录。

## 教室管理与角色升级

教室管理员（`CLASSROOM_ADMIN`）负责教室、座位和整教室申请一级审批。教师（`TEACHER`）可以申请整教室。升级沿用教室管理员原有的角色编码和用户绑定。历史授权保留原权限，只能从原持有人处撤销。要将历史授权用户转为教室管理员，请在“角色权限”中显式勾选教室管理员并撤销历史授权。

## 删除教室和座位

在“教室与座位”选择“删除教室”，或在“管理座位”选择“删除座位”，确认后生效。DELETE /api/d2/classrooms/{id} 和 DELETE /api/d2/seats/{id} 使用与编辑相同的学院权限，无需请求体。成功返回 200 和 data.id；资源不存在或已删除返回 404。有效预约或教室生效中的维修阻塞返回 409。教室删除后其座位一并从资源列表和预约搜索中移除。历史数据保留。

## 学院管理

系统管理员在“学院管理”中新增、改名或删除学院。“查看学生和教室”可切换学生和教室列表。删除后原学生与教室仍保留归属，可在“已删除学院”查看；该学院不再出现在注册及教室分配的可选学院列表中。

系统管理员进入“角色权限 → 用户角色分配”，搜索账号后点击“设置角色与学院”。选择所属学院、勾选角色并保存。选择“未设置”可清除归属；同一角色的不同用户可分属不同学院。
