# 变更日志

## 2026-12-11 · 同步注册中心文档（反馈通道、默认端口与跨仓库链接）

| 仓库 | 提交号 |
| --- | --- |
| 前端 `registry-fe` | 未变更 |
| 后端 `registry-be` | `5aa337a` |
| deploy | 本次提交 |

- **变更内容**：在 `registry-be` 补齐用户需求反馈通道的总览、存储边界、配置组与 API 导航说明；将 `README.md`、`runtime.md` 及 7 份 API 文档的示例端口统一对齐为 `16000` / `16080`；修复 7 处指向旧版 `001-resources.sql` 与历史 `schema/` 的失效链接并归位导航项。
- **环境变量**：无新增或删除（`REGISTRY_FEEDBACK_*` 已于前序提交同步；本机 `registry-be/.env` 与 `deploy/.env` 已增量补齐对应默认值）。
- **数据卷 / 迁移**：无。
- **升级命令**：仅文档同步，无需重建容器；若尚未部署前序反馈通道版本，请先按 `readme.md` 核对生产 `.env` 中的 6 项 `REGISTRY_FEEDBACK_*` 后执行 `docker compose up -d --build --no-deps --force-recreate backend`。

## 2026-12-11 · 个人助理三分区画像、主用户画像动态注入与定时同步中间件

| 仓库 | 提交号 |
| --- | --- |
| 前端 `knowledge-accumulation-fe` | 未变更 |
| 后端 `knowledge-accumulation-be` | `e7c6893` |
| deploy | 本次提交 |

- **变更内容**：个人助理画像升级为 `preference` / `work_scope` / `recent_work` 三分区结构并支持通过 `dynamic_context_provider` 紧邻工作区单份注入、自定义空闲心跳维护画像及历史 `runtime_session.heartbeat` 清理；新增定时全表同步主用户画像至中间件；探索模式支持只读注入中间件用户背景与三分区画像；同步 `qwen4.txt` 工具标签模板配置。
- **环境变量**：新增 `KNOWLEDGE_ASSISTANT_PORTRAIT_SYNC_ENABLED`、`KNOWLEDGE_ASSISTANT_PORTRAIT_SYNC_INTERVAL_SECONDS`、`KNOWLEDGE_ASSISTANT_PORTRAIT_SYNC_OPERATION_TIMEOUT_SECONDS`；更新 `KNOWLEDGE_VLLM_MLLM_TOOL_TAG_FILE` 默认值为 `qwen4.txt`（升级时在生产 `.env` 中增量补充新键并按实际模型核对工具标签文件）。
- **数据卷 / 迁移**：已有业务库升级前须先执行 `mysql/migrations/20261210-assistant-portrait-sections.sql`（为 `assistant_portraits` 增加 `section` 列与联合索引 `idx_portraits_owner_subject_section`）；新空卷直接由 `mysql/init/001-schema.sql` 初始化。
- **升级命令**：先执行上述 MySQL 迁移 SQL，再执行 `docker compose up -d --build --no-deps --force-recreate knowledge-backend`。
