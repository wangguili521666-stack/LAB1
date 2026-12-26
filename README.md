# 校园资源服务平台

学生预约座位、签到和报修，教师申请整间教室，管理员审批申请、派单和维护资源。Vue 前端通过 HTTP 访问六个后端服务。各服务使用同一 MySQL 实例中的独立数据库。

## 本地启动

启动 Docker，在仓库根目录执行 `bash start.sh`。脚本生成本地配置、运行迁移和种子脚本，完成后输出登录地址，默认是 `http://localhost:5173/login`。注册账号默认为学生。演示账号、密码和管理员配置见[运行手册](docs/operation-guide.md)。

`docker compose ps` 查看服务状态，`docker compose logs --tail=100 m2` 查看指定模块日志，`docker compose stop` 停止服务并保留数据。

## 业务模块

| 模块 | 职责 | 接口契约 |
| --- | --- | --- |
| M1 座位预约 | 查询空位、预约、签到、违约处理及统计 | [M1](docs/api/m1.md) |
| M2 教室申请 | 申请整间教室、两级审批、撤销及超时释放 | [M2](docs/api/m2.md) |
| M3 报修 | 派单、维修、验收和评价 | [M3](docs/api/m3.md) |
| D1 身份与权限 | 账号、学院、角色、权限及个人记录 | [D1](docs/api/d1.md) |
| D2 资源 | 教室和座位资料、占用冲突、预占和维修阻塞 | [D2](docs/api/d2.md) |
| D3 消息 | 个人消息、提醒邮件、公告和审计 | [D3](docs/api/d3.md) |

座位预约和整教室申请都由 D2 判断资源冲突。整教室申请在二级审批通过后确认占用，驳回、撤销或超时会释放预占。维修阻塞按工单解除，同一教室仍有其他生效阻塞时继续限制预约。

## 开发与验收

| 任务 | 入口 |
| --- | --- |
| 查业务规则及验收进度 | [需求说明](docs/requirements/demands.md) · [需求追踪](docs/requirements/traceability.md) |
| 修改前后端或接口 | [开发约定](agents.md) · [公共接口格式](docs/api/common.md) · [服务间认证](docs/architecture/service-auth.md) |
| 修改表结构或初始数据 | [数据库演进](docs/database-evolution.md) |
| 验证代码（Node.js 22+） | `npm test` 快速检查，`npm run test:all` 完整隔离测试；[测试说明](docs/testing.md) |
| 部署或回滚 | [GitHub CI/CD](docs/github-cicd.md) · [交付验收记录](docs/github-cicd-validation.md) |
123
