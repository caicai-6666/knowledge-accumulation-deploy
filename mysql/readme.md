# 注册中心 MySQL 镜像

本目录维护知识沉淀注册中心使用的 MySQL 8.4 与 MyVector 镜像，包含构建配置、插件配置、首次初始化脚本和已有库的专项升级说明。服务、账号、网络与数据卷由[统一部署项目](../readme.md)管理。

---

## 目录与职责

| 文件 | 用途 |
| --- | --- |
| `Dockerfile` | 使用 MySQL 8.4，从固定摘要的 MyVector 镜像提取插件及安装 SQL。 |
| `.dockerignore` | 构建上下文仅包含镜像与初始化所需文件。 |
| `myvector-options.cnf` | 将插件索引目录设置到 `/var/lib/mysql`，与数据卷一起保留。 |
| `init/000-myvector-config.sh` | 首次启动时生成插件内部连接配置，权限为 600、属主为 mysql。 |
| [init/001-schema.sql](init/001-schema.sql) | 唯一业务库初始化：注册中心、共享人员、探索问答、个人助理、A2A、文件备忘与向量缓存，共 30 张表。 |
| [migrations/20261119-platform-file-permissions.sql](migrations/20261119-platform-file-permissions.sql) | 供已有库单独执行的新平台文件权限升级。 |
| `init/020-myvector-access.sh` | 授权业务账号执行索引构建、状态查询，并设置插件索引目录。 |

镜像还从固定插件镜像复制 `010-myvector-plugin.sql`，安装插件、UDF 和索引管理存储过程，无需在项目中另存副本。

正式资源表只保存审核通过的文件，包含最终申请、审核信息及 JSON 数组通行证；不包含审核状态、推荐列表或消息消费字段。MySQL 不保存待审记录，待审与历史由后端 SQLite 管理，字段定义见[资源表契约](../registry-be/description/architecture/data/resource.md)。

---

## 构建与启动

在本目录单独构建：

```bash
docker build --build-arg MYSQL_VERSION=8.4 -t registry-mysql:8.4 .
```

`MYSQL_VERSION` 可指定经过验证的 MySQL 8.4 补丁版本。实际运行通过上级 Compose 管理，在 `knowledge-accumulation-deploy` 中准备 `.env` 后执行：

```bash
docker compose config --quiet
docker compose up -d --build --wait mysql
```

使用 `utf8mb4` 字符集和 `utf8mb4_0900_ai_ci` 默认排序规则。业务账号只允许字母、数字、下划线或连字符；插件内部连接使用容器 root 密码，该密码不能包含换行。

---

## 初始化与数据边界

Dockerfile 将 `init/` 复制到 `/docker-entrypoint-initdb.d/`；官方入口仅在空数据目录首次启动时，按文件名顺序执行初始化。目标数据库由 `MYSQL_DATABASE` 指定，后端只连接和使用表，不执行 MySQL 建表。

已有库按对应版本的专项升级说明执行。新部署直接使用当前初始化定义；已有数据卷不会重新执行脚本，重新构建镜像不修改已有表。旧结构如需继续使用，应先备份并单独制定数据转换方案，不通过删除数据卷更新表结构。

SQLite 的初始化和自动升级由后端独立维护，本次精简不改变其行为。向量查询、快照同步及能力边界见[MyVector 与 vLLM](../registry-be/description/capability/infrastructure/myvector.md)。

## 当前结构与维护

唯一业务库脚本为 `init/001-schema.sql`，直接创建最终结构，不串联历史 ALTER，也不禁用外键检查。覆盖知识后端 `schema/001–029` 的最终结果，以及原有资源、向量缓存、共享人员和管理员表。画像私有序号初始化为 `(id=1, next_key=1)`，新平台文件权限控制行初始为 `(id=1, baseline_ready=0)`。其余业务表为空。

- 员工包含任职资料、多部门和 `employment_status`（默认 `employed`，离职为 `resigned`）。
- 问答包含生命周期、消息、生成记录、记忆、全文及向量缓存。
- 个人助理包含工作区、画像、提醒、交付、入站顺序与取消约束、上传文件和个人备忘；名称与摘要具有独立 ngram 全文索引。
- 资源保留有符号 `file_level BIGINT NULL`，SQLite 审核状态仍由 registry 后端管理。
- 两张 MyVector 缓存使用 4096 维、HNSW/Cosine、容量 10,000；建表不调用模型，不自动构建向量索引。运行配置须与维度一致。

后续数据库契约变更须同步此脚本。知识后端不再保留历史 SQL，新部署只使用本脚本，也不运行旧工作区数据迁移器；结构演进仅通过 Git 历史追溯。此脚本不包含真实员工、权限、消息或附件，不从开发数据库导出业务数据。

首次部署先执行 `docker compose up -d --build --wait mysql`，完成初始化后再启动后端。已有数据目录不会重新执行；不要为了更新结构删除现有数据卷。现有开发库及数据保持不变。

---

## 验证

2026-11-09 在无网络、临时内存数据目录的 MySQL 8.4 容器中，以原部署定义及知识后端历史迁移构建基准，再向另一空库执行合并脚本。逐表比较 26 张表的 `SHOW CREATE TABLE`（字段、索引、外键、检查约束）及初始记录，全部一致，画像序号初值为 1。此验证不代表生产模型、钉钉或中间件已联通。

另使用现有 MySQL 8.4.13 镜像的官方入口，在隔离空数据目录中装入最新 SQL，完成插件配置、全部业务建表、插件安装及业务账号授权；验证 26 张表可由业务账号访问，画像序号为 1，MyVector 状态为 `ACTIVE`。生产及开发 Compose 均通过 `config --quiet`。未重建正式镜像或启动正式服务。


---

## 心跳裁剪约束升级

知识后端空转心跳裁剪完成后，执行账本保留 `completed` 和队列确认状态，但 `node_id` 为空。新空库已在 [001-schema.sql](init/001-schema.sql) 放行该特例；其他类型的完成任务及全部执行中任务仍必须绑定节点。无新增列、环境变量或服务。

已有库必须在启用新版后端前，备份并对正确业务库执行下面的约束变更；应用不自动迁移。此语句只改约束，不裁剪已有心跳、不修改业务行，也不能用完整初始化脚本代替。

```sql
ALTER TABLE assistant_task_executions
    DROP CHECK assistant_task_executions_chk_11,
    ADD CONSTRAINT assistant_task_executions_chk_11 CHECK (
        processing_status NOT IN ('running', 'completed')
        OR node_id IS NOT NULL
        OR (processing_status = 'completed' AND task_type = 'heartbeat')
    );
```

裁剪条件和持久化范围见[后端心跳说明](../knowledge-accumulation-be/description/capability/application/assistant-heartbeat.md#当前心跳记录裁剪)。完成过裁剪后，不能直接恢复旧约束或旧版执行账本校验；旧版本无法读取 `completed` 且 `node_id=NULL` 的记录。

## 新平台文件权限升级

已有业务库在升级注册中心和知识后端之前执行本节。迁移增加四张表和一行控制数据。新空库直接走 `init/001-schema.sql`。

1. 备份共享业务库，确认执行目标与生产 Compose 项目一致。选择两后端可以协调切换的窗口，避免旧版本仍在写人员权限或同步中间件。
2. 在 deploy 目录对当前 MySQL 业务库执行升级。部署机使用独立的 `docker-compose` 命令时可替换下面的 `docker compose`。

```bash
docker compose exec -T mysql sh -ec 'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -uroot "$MYSQL_DATABASE"' \
  < mysql/migrations/20261119-platform-file-permissions.sql
```

3. 部署配套的知识后端和注册中心后端。注册中心首次成功取得完整平台目录时登记现有平台为基线。待基线登记完成后再接入新平台。用下面的查询核对基线状态和平台代码。新增平台接入后，在职员工按权限规则取得该平台的 0 级文件权限；平台管理员由独立的管理员授权流程维护。

```sql
SELECT id, baseline_ready FROM platform_permission_control;
SELECT platform_code, is_baseline, registered_at
FROM platform_permission_registry ORDER BY registered_at, platform_code;
SELECT COUNT(*) AS pending_sync FROM platform_permission_outbox;
```

重复执行此迁移会保留已登记的平台、基线状态、显式权限变更和待同步项。历史平台的缺权员工可在注册中心核对，通过现有员工权限接口逐人补授。升级失败时修复错误后可重跑同一脚本。应用版本回退时保留这四张表，方便恢复基线和继续处理待同步项。

MySQL 8.4.13 隔离验证已比较空库初始化与旧库升级后的 30 张表，逐表建表定义一致。重复升级保留员工权限、原有管理员、已就绪的基线、显式权限变更记录和待同步项。
