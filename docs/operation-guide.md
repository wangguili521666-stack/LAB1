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

## 3. 开发者：改代码、迁移与验证

```bash
npm test                       # 快速检查，不证明真实数据库集成通过
npm run test:all               # Docker 中全系统、空库迁移、两轮重放、跨模块测试
npm run requirements:check     # 验收标准、编号、实现/验证路径完整性
npm run test:mutation          # 需相关包依赖；完整测试会自动准备依赖
python3 scripts/release_test.py # 发布器行为测试；Docker 边界受控，不是真实部署
npm run build                 # 仅前端构建，不启动平台
```

完整测试创建并清理本轮独立环境，不使用业务库；结果见 `test-results/`。条件跳过的用例不计为已验证。[详细覆盖与限制](testing.md)。

结构变更只新增 `backend/模块/migrations` 中的递增 SQL，执行该模块 `migration:register` 并提交校验清单；默认字典和配置写入 `seeds`，不放真实用户、预约或工单。已有环境可执行 `npm run db:replay`，这会重复检查迁移并同步种子，不会重新构建镜像。完整规则见 [数据库演进](database-evolution.md)。

新增需求先写清前置条件、输入、结果和拒绝边界，再同步 demands、traceability.json 与 baseline-ids.json。未完成保留状态和 gap；不能删除条目来让清单变绿。实现、断言、验收证据必须一起更新。

## 4. 发布负责人：从代码到上线

1. 功能分支提交并发起 PR；push 和 PR 都自动触发 quality。
2. quality 通过后由有权限且非作者的 CODEOWNER 检查，选择 **Approve** 提交评审。仅 Comment 或分配 Copilot 不满足批准条件。
3. 合并 main 后等待 CI 的 quality（含源码打包） → staging（rsync 同步及 ECS 构建） 全部成功，自动部署全部模块。
4. 测试环境验收通过后，按 [生产发布手册](github-cicd.md)选择该成功 CI 的 run_id，手动审批 production。
5. 检查 `/version.json`、六模块健康接口和关键业务。上线失败不等于自动恢复旧版，应先检查容器和迁移状态。

## 5. 实现位置与证据

| 内容 | 主要文件 |
| --- | --- |
| 容器启动及本地配置 | `start.sh`、`docker-compose.yml`、`scripts/infra.sh` |
| 独立完整测试与重放 | `scripts/ci.sh`、`scripts/db-replay.sh`、各模块 migrations/seeds |
| 需求追踪与变异 | `scripts/requirements-check.mjs`、`scripts/mutation.mjs` |
| 自动构建和生产审批入口 | `.github/workflows/ci.yml`、`.github/workflows/production.yml` |
| 统一制品和前端网关 | `scripts/release-build.mjs`、`deploy/Dockerfile.frontend`、`deploy/nginx.conf` |
| 传输、部署、版本与回滚 | `scripts/remote-release.sh`、`scripts/server-release.sh` |
| 发布回归测试 | `scripts/release_test.py` |

实际运行证据和待完成事项见 [GitHub 交付验收记录](github-cicd-validation.md)。生产自动备份恢复、TLS、容量与磁盘保留策略仍需后续运维配置；首次服务器安装 Docker 和 SSH 权限仍需准备，不把应用自动发布描述为服务器从零自动安装。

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
