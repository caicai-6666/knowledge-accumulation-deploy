-- 已有知识沉淀业务库升级个人助理三分区画像结构（preference / work_scope / recent_work）。
-- 幂等可重复执行：为 assistant_portraits 补充 section 列与联合索引；
-- 存量画像记录默认归入 preference 分区，不删除或修改既有内容。
SET NAMES utf8mb4;

-- 1. 补充 section 分区列
SET @col_exists := (
  SELECT COUNT(*) FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'assistant_portraits'
    AND COLUMN_NAME = 'section'
);
SET @sql := IF(
  @col_exists = 0,
  'ALTER TABLE `assistant_portraits` ADD COLUMN `section` enum(''preference'',''work_scope'',''recent_work'') NOT NULL DEFAULT ''preference'' AFTER `subject_userid`',
  'SELECT 1'
);
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 2. 补充分区联合索引 idx_portraits_owner_subject_section
SET @idx_exists := (
  SELECT COUNT(*) FROM information_schema.STATISTICS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'assistant_portraits'
    AND INDEX_NAME = 'idx_portraits_owner_subject_section'
);
SET @sql := IF(
  @idx_exists = 0,
  'ALTER TABLE `assistant_portraits` ADD KEY `idx_portraits_owner_subject_section` (`owner_userid`,`subject_userid`,`section`,`key`)',
  'SELECT 1'
);
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;
