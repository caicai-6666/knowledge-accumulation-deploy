-- 已有知识沉淀统一业务库升级至 feature/exploration-agent-core（agent-core 与原生持久化队列架构）。
-- 幂等可重复执行：创建 agent-core 核心表与探索/助理元数据表，安全解除对已废弃旧表的外键约束；
-- 保留既有 question_* / assistant_workspaces / assistant_reminders 表及数据作为历史归档，不执行 DROP TABLE。
SET NAMES utf8mb4;

-- 1. agent-core 核心表（5 张，与 agent_core.schema_sql('mysql') 保持一致）
CREATE TABLE IF NOT EXISTS `records` (
  `scope` varbinary(1024) NOT NULL,
  `key` varbinary(768) NOT NULL,
  `version` bigint NOT NULL,
  `value` json NOT NULL,
  PRIMARY KEY (`scope`,`key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE IF NOT EXISTS `spaces` (
  `scope` varbinary(1024) NOT NULL,
  `space_id` varchar(255) COLLATE utf8mb4_bin NOT NULL,
  `dimensions` int NOT NULL,
  PRIMARY KEY (`scope`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `memory` (
  `scope` varbinary(1024) NOT NULL,
  `task_id` varchar(32) COLLATE utf8mb4_bin NOT NULL,
  `field` varchar(64) COLLATE utf8mb4_bin NOT NULL,
  `source_id` varchar(255) COLLATE utf8mb4_bin NOT NULL,
  `text` longtext COLLATE utf8mb4_bin NOT NULL,
  `vector` json NOT NULL,
  `source_hash` varchar(128) COLLATE utf8mb4_bin NOT NULL,
  PRIMARY KEY (`scope`,`task_id`,`source_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `file_notes` (
  `scope` varbinary(1024) NOT NULL,
  `file_id` varchar(255) COLLATE utf8mb4_bin NOT NULL,
  `name` varchar(200) COLLATE utf8mb4_bin NOT NULL,
  `summary` text COLLATE utf8mb4_bin NOT NULL,
  `updated_at` varchar(64) COLLATE utf8mb4_bin NOT NULL,
  PRIMARY KEY (`scope`,`file_id`),
  KEY `idx_file_notes_scope_updated` (`scope`,`updated_at`,`file_id`),
  FULLTEXT KEY `ft_file_notes_name` (`name`) /*!50100 WITH PARSER `ngram` */ ,
  FULLTEXT KEY `ft_file_notes_summary` (`summary`) /*!50100 WITH PARSER `ngram` */
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `agent_core_schema` (
  `id` int NOT NULL,
  `version` int NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

INSERT INTO `agent_core_schema` (`id`, `version`)
SELECT 1, 1 WHERE NOT EXISTS (SELECT 1 FROM `agent_core_schema` WHERE `id` = 1);

-- 2. 探索问答与个人助理轻量元数据表（3 张）
CREATE TABLE IF NOT EXISTS `exploration_trees` (
  `tree_id` varchar(32) COLLATE utf8mb4_bin NOT NULL,
  `owner_userid` varchar(128) COLLATE utf8mb4_bin NOT NULL,
  `name` varchar(200) COLLATE utf8mb4_bin NOT NULL,
  `created_at` varchar(64) COLLATE utf8mb4_bin NOT NULL,
  `updated_at` varchar(64) COLLATE utf8mb4_bin NOT NULL,
  PRIMARY KEY (`tree_id`),
  KEY `idx_exploration_trees_owner_updated` (`owner_userid`,`updated_at`,`tree_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `exploration_tree_files` (
  `tree_id` varchar(32) COLLATE utf8mb4_bin NOT NULL,
  `owner_userid` varchar(128) COLLATE utf8mb4_bin NOT NULL,
  `file_id` varchar(64) COLLATE utf8mb4_bin NOT NULL,
  `filename` varchar(512) COLLATE utf8mb4_bin NOT NULL,
  `created_at` varchar(64) COLLATE utf8mb4_bin NOT NULL,
  PRIMARY KEY (`tree_id`,`file_id`),
  KEY `idx_exploration_tree_files_owner` (`owner_userid`,`tree_id`,`file_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

CREATE TABLE IF NOT EXISTS `assistant_tree_files` (
  `tree_id` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `owner_userid` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `file_id` varchar(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `file_type` varchar(32) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  `created_at` varchar(64) CHARACTER SET utf8mb4 COLLATE utf8mb4_bin NOT NULL,
  PRIMARY KEY (`tree_id`,`file_id`),
  KEY `idx_assistant_tree_files_owner` (`owner_userid`,`tree_id`,`file_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_bin;

-- 3. 幂等解除个人助理业务表对已废弃旧表的外键约束（MySQL 8.4）
SET @fk_exists := (
  SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
  WHERE CONSTRAINT_SCHEMA = DATABASE()
    AND TABLE_NAME = 'assistants'
    AND CONSTRAINT_NAME = 'fk_assistant_tree_identity'
    AND CONSTRAINT_TYPE = 'FOREIGN KEY'
);
SET @sql := IF(@fk_exists > 0, 'ALTER TABLE `assistants` DROP FOREIGN KEY `fk_assistant_tree_identity`', 'SELECT 1');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @fk_exists := (
  SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
  WHERE CONSTRAINT_SCHEMA = DATABASE()
    AND TABLE_NAME = 'assistant_task_executions'
    AND CONSTRAINT_NAME = 'fk_assistant_execution_node'
    AND CONSTRAINT_TYPE = 'FOREIGN KEY'
);
SET @sql := IF(@fk_exists > 0, 'ALTER TABLE `assistant_task_executions` DROP FOREIGN KEY `fk_assistant_execution_node`', 'SELECT 1');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @fk_exists := (
  SELECT COUNT(*) FROM information_schema.TABLE_CONSTRAINTS
  WHERE CONSTRAINT_SCHEMA = DATABASE()
    AND TABLE_NAME = 'assistant_deliveries'
    AND CONSTRAINT_NAME = 'fk_assistant_delivery_reminder'
    AND CONSTRAINT_TYPE = 'FOREIGN KEY'
);
SET @sql := IF(@fk_exists > 0, 'ALTER TABLE `assistant_deliveries` DROP FOREIGN KEY `fk_assistant_delivery_reminder`', 'SELECT 1');
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;
