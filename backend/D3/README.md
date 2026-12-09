# D3 消息、公告与审计

D3 接收业务事件、维护个人消息与已读状态，并提供公告和操作审计。M1 预约提醒可附加邮件任务；SMTP 配置和投递状态见[运行手册](../../docs/operation-guide.md)。

| 模块内命令 | 用途 |
| --- | --- |
| `npm run dev:mock` | 内存数据和模拟身份，重启后清空 |
| `npm run db:setup:local`，再执行 `npm run dev:local` | 本机 MySQL 与模拟身份，默认验收页面为 `http://127.0.0.1:3106/local/d3/` |
| `npm run smoke:local`、`npm run verify:local` | 对运行中的本地实例写入并核验测试记录 |
| `npm test` | HTTP 契约及 D1 适配测试；完整数据库验收见根目录测试说明 |

[接口契约](../../docs/api/d3.md) · [本地启动](../../README.md) · [测试说明](../../docs/testing.md)
