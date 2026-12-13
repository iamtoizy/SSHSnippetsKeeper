-- Соединение настраивают вызывающие пути: ApplyPRAGMA в GUI
-- (Data\Database.pas) и явные PRAGMA при /newdb (Data\Database.Migrations.pas).
-- Здесь PRAGMA соединения не задаются: baseline применяется в транзакции,
-- где synchronous/journal_mode менять нельзя, а foreign_keys - no-op.
PRAGMA user_version = 18; -- Должно совпадать с APP_DB_VERSION в Data\Database.Migrations.pas

---------------------------------------------------------
-- 1. USERS (Рабочие пространства / Workspaces)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS users (
  id         INTEGER PRIMARY KEY,
  name       TEXT NOT NULL,
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

---------------------------------------------------------
-- 2. CATEGORIES (Дерево категорий, приватное для workspace)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_categories (
  id         INTEGER PRIMARY KEY,
  user_id    INTEGER NOT NULL,
  name       TEXT NOT NULL COLLATE NOCASE,
  parent_id  INTEGER REFERENCES snippet_categories(id) ON DELETE CASCADE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX IF NOT EXISTS ix_categories_name_parent_user 
  ON snippet_categories(name COLLATE NOCASE, parent_id, user_id);
CREATE INDEX IF NOT EXISTS ix_categories_parent ON snippet_categories(parent_id);
CREATE INDEX IF NOT EXISTS ix_categories_user ON snippet_categories(user_id);
CREATE INDEX IF NOT EXISTS ix_categories_sort_order ON snippet_categories(user_id, parent_id, sort_order);

---------------------------------------------------------
-- 3. SNIPPETS (Команды. Добавлено поле is_security_ignored)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippets (
  id                  INTEGER PRIMARY KEY,
  user_id             INTEGER NOT NULL,
  category_id         INTEGER REFERENCES snippet_categories(id) ON DELETE CASCADE,
  title               TEXT COLLATE NOCASE,
  content             TEXT NOT NULL COLLATE NOCASE,
  comment             TEXT NOT NULL DEFAULT '',
  is_security_ignored INTEGER NOT NULL DEFAULT 0, -- v7: 0 = проверять сканером, 1 = доверять
  created_at          INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  updated_at          INTEGER,
  language            TEXT NOT NULL DEFAULT 'bash', -- v11: язык подсветки синтаксиса
  language_locked     INTEGER NOT NULL DEFAULT 0, -- v12: 1 = язык выбран вручную, автодетект отключён
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_snippets_user       ON snippets(user_id);
CREATE INDEX IF NOT EXISTS ix_snippets_category   ON snippets(category_id);
CREATE INDEX IF NOT EXISTS ix_snippets_title      ON snippets(title);
CREATE INDEX IF NOT EXISTS ix_snippets_created_at ON snippets(created_at DESC);
CREATE INDEX IF NOT EXISTS ix_snippets_updated_at ON snippets(updated_at DESC);

CREATE TABLE IF NOT EXISTS hosts (
  id INTEGER PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL COLLATE NOCASE CHECK (length(trim(name)) > 0),
  hostname TEXT NOT NULL COLLATE NOCASE CHECK (length(trim(hostname)) > 0),
  username TEXT NOT NULL DEFAULT '',
  port INTEGER NOT NULL DEFAULT 22 CHECK (port BETWEEN 1 AND 65535),
  env TEXT NOT NULL DEFAULT '',
  notes TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

CREATE UNIQUE INDEX IF NOT EXISTS ix_hosts_user_name ON hosts(user_id, name);

CREATE TABLE IF NOT EXISTS host_groups (
  id INTEGER PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL COLLATE NOCASE CHECK (length(trim(name)) > 0),
  parent_id INTEGER REFERENCES host_groups(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_host_groups_user_parent ON host_groups(user_id, parent_id);

CREATE TABLE IF NOT EXISTS host_group_links (
  host_id INTEGER NOT NULL REFERENCES hosts(id) ON DELETE CASCADE,
  group_id INTEGER NOT NULL REFERENCES host_groups(id) ON DELETE CASCADE,
  PRIMARY KEY (host_id, group_id)
);

CREATE TABLE IF NOT EXISTS snippet_hosts (
  snippet_id INTEGER NOT NULL REFERENCES snippets(id) ON DELETE CASCADE,
  host_id INTEGER NOT NULL REFERENCES hosts(id) ON DELETE CASCADE,
  PRIMARY KEY (snippet_id, host_id)
);

CREATE INDEX IF NOT EXISTS ix_snippet_hosts_host ON snippet_hosts(host_id);

CREATE TABLE IF NOT EXISTS host_window_rules (
  id INTEGER PRIMARY KEY,
  host_id INTEGER NOT NULL REFERENCES hosts(id) ON DELETE CASCADE,
  effect TEXT NOT NULL CHECK (effect IN ('allow', 'deny')),
  pattern_mode TEXT NOT NULL DEFAULT 'regex' CHECK (pattern_mode IN ('contains','startsWith','endsWith','exact','wildcard','regex')),
  title_pattern TEXT NOT NULL DEFAULT '',
  window_class TEXT NOT NULL DEFAULT '',
  process_exe TEXT NOT NULL DEFAULT '',
  case_sensitive INTEGER NOT NULL DEFAULT 0 CHECK (case_sensitive IN (0, 1)),
  priority INTEGER NOT NULL DEFAULT 0,
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
  notes TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

CREATE INDEX IF NOT EXISTS ix_host_window_rules_host ON host_window_rules(host_id);

CREATE TABLE IF NOT EXISTS snippet_window_rules (
  id INTEGER PRIMARY KEY,
  snippet_id INTEGER NOT NULL REFERENCES snippets(id) ON DELETE CASCADE,
  effect TEXT NOT NULL CHECK (effect IN ('allow', 'deny')),
  pattern_mode TEXT NOT NULL DEFAULT 'regex' CHECK (pattern_mode IN ('contains','startsWith','endsWith','exact','wildcard','regex')),
  title_pattern TEXT NOT NULL DEFAULT '',
  window_class TEXT NOT NULL DEFAULT '',
  process_exe TEXT NOT NULL DEFAULT '',
  case_sensitive INTEGER NOT NULL DEFAULT 0 CHECK (case_sensitive IN (0, 1)),
  priority INTEGER NOT NULL DEFAULT 0,
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
  notes TEXT NOT NULL DEFAULT '',
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

CREATE INDEX IF NOT EXISTS ix_snippet_window_rules_snippet ON snippet_window_rules(snippet_id);

CREATE UNIQUE INDEX IF NOT EXISTS ix_snippets_id_user ON snippets(id, user_id);

CREATE TABLE IF NOT EXISTS window_title_rule_sets (
  id INTEGER PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL COLLATE NOCASE CHECK (length(trim(name)) > 0),
  UNIQUE (user_id, name),
  UNIQUE (id, user_id)
);

CREATE TABLE IF NOT EXISTS window_title_set_rules (
  id INTEGER PRIMARY KEY,
  set_id INTEGER NOT NULL REFERENCES window_title_rule_sets(id) ON DELETE CASCADE,
  effect TEXT NOT NULL CHECK (effect IN ('allow', 'deny')),
  title_pattern TEXT NOT NULL CHECK (length(trim(title_pattern)) > 0),
  enabled INTEGER NOT NULL DEFAULT 1 CHECK (enabled IN (0, 1)),
  name TEXT NOT NULL DEFAULT '',
  case_sensitive INTEGER NOT NULL DEFAULT 0 CHECK (case_sensitive IN (0, 1))
);

CREATE INDEX IF NOT EXISTS ix_window_title_set_rules_set ON window_title_set_rules(set_id);

CREATE TABLE IF NOT EXISTS snippet_window_rule_sets (
  snippet_id INTEGER PRIMARY KEY,
  user_id INTEGER NOT NULL,
  set_id INTEGER NOT NULL,
  FOREIGN KEY (snippet_id, user_id) REFERENCES snippets(id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (set_id, user_id) REFERENCES window_title_rule_sets(id, user_id)
);

CREATE INDEX IF NOT EXISTS ix_snippet_window_rule_sets_set ON snippet_window_rule_sets(set_id, user_id);

---------------------------------------------------------
-- 4. FTS (Полнотекстовый поиск)
---------------------------------------------------------
-- ВАЖНО: Если таблица уже существовала с другим токенайзером, 
-- её нужно пересоздать (DROP), иначе SQLite проигнорирует новые настройки.
-- DROP TABLE IF EXISTS snippet_fts; 

-- Используем токенайзер trigram для поиска подстрок внутри кода (поведение LIKE)
CREATE VIRTUAL TABLE IF NOT EXISTS snippet_fts USING fts5(
    title,
    content,
    comment,
    tags,
    tokenize='trigram'
);

---------------------------------------------------------
-- 5. TAGS (Глобальные теги)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS tags (
  id   INTEGER PRIMARY KEY,
  name TEXT NOT NULL COLLATE NOCASE UNIQUE
);

CREATE UNIQUE INDEX IF NOT EXISTS ix_tags_name ON tags(name COLLATE NOCASE);

---------------------------------------------------------
-- 6. SNIPPET_TAGS (Связь Many-to-Many)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_tags (
  snippet_id INTEGER NOT NULL,
  tag_id     INTEGER NOT NULL,
  PRIMARY KEY (snippet_id, tag_id),
  FOREIGN KEY (snippet_id) REFERENCES snippets(id) ON DELETE CASCADE,
  FOREIGN KEY (tag_id)     REFERENCES tags(id)     ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_snippet_tags_snip ON snippet_tags(snippet_id);
CREATE INDEX IF NOT EXISTS ix_snippet_tags_tag  ON snippet_tags(tag_id);

---------------------------------------------------------
-- 7. SNIPPET RUN HISTORY (История запусков)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_runs (
  id                  INTEGER PRIMARY KEY,
  snippet_id          INTEGER NOT NULL,
  run_at              INTEGER NOT NULL,
  executed_by_user_id INTEGER,
  -- Аудит попытки: снимок команды после redaction, хост и целевое окно
  command_snapshot    TEXT NOT NULL DEFAULT '',
  host_id             INTEGER REFERENCES hosts(id) ON DELETE SET NULL,
  target_window_class TEXT NOT NULL DEFAULT '',
  target_window_title TEXT NOT NULL DEFAULT '',
  -- real | dry-run
  mode                TEXT NOT NULL DEFAULT 'real',
  -- typed | failed | blocked | canceled | unknown
  status              TEXT NOT NULL DEFAULT 'typed',
  started_at          INTEGER NOT NULL DEFAULT 0,
  duration_ms         INTEGER,
  local_exit_code     INTEGER,
  error               TEXT NOT NULL DEFAULT '',
  chain_id            INTEGER NOT NULL DEFAULT 0,
  chain_step          INTEGER NOT NULL DEFAULT 0,
  FOREIGN KEY (snippet_id)          REFERENCES snippets(id) ON DELETE CASCADE,
  FOREIGN KEY (executed_by_user_id) REFERENCES users(id)    ON DELETE SET NULL
);

CREATE INDEX IF NOT EXISTS ix_runs_snippet      ON snippet_runs(snippet_id);
CREATE INDEX IF NOT EXISTS ix_runs_snippet_time ON snippet_runs(snippet_id, run_at DESC);
CREATE INDEX IF NOT EXISTS ix_snippet_runs_time ON snippet_runs(run_at DESC);
CREATE INDEX IF NOT EXISTS ix_runs_status_time  ON snippet_runs(status, run_at DESC);
CREATE INDEX IF NOT EXISTS ix_runs_host_time    ON snippet_runs(host_id, run_at DESC);

---------------------------------------------------------
-- 8. FAVORITES (Избранное: порядок для горячих слотов 1..0)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_favorites (
  user_id    INTEGER NOT NULL,
  snippet_id INTEGER NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  PRIMARY KEY (user_id, snippet_id),
  FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE,
  FOREIGN KEY (snippet_id) REFERENCES snippets(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_snippet_favorites_order ON snippet_favorites(user_id, sort_order);

---------------------------------------------------------
-- 9. AGGREGATES (Статистика для быстрого доступа)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_stats (
  snippet_id   INTEGER PRIMARY KEY,
  exec_count   INTEGER NOT NULL DEFAULT 0 CHECK (exec_count >= 0),
  last_exec_at INTEGER,
  FOREIGN KEY (snippet_id) REFERENCES snippets(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_snippet_stats_order ON snippet_stats(exec_count DESC, last_exec_at DESC);

---------------------------------------------------------
-- 10. SNIPPET HISTORY (История версий: снимок заменяемого контента)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_history (
  id          INTEGER PRIMARY KEY,
  snippet_id  INTEGER NOT NULL,
  title       TEXT COLLATE NOCASE,
  content     TEXT NOT NULL COLLATE NOCASE,
  comment     TEXT NOT NULL DEFAULT '',
  category_id INTEGER,
  changed_at  INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  FOREIGN KEY (snippet_id) REFERENCES snippets(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_snippet_history_snippet ON snippet_history(snippet_id, changed_at DESC);

---------------------------------------------------------
-- 11. SERVICE FLAGS (Служебные флаги: подавление истории на время импорта)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS service_flags (
  name  TEXT PRIMARY KEY,
  value TEXT NOT NULL DEFAULT ''
);

INSERT OR IGNORE INTO service_flags(name, value) VALUES ('history_suppressed', '0');

---------------------------------------------------------
-- 12. SNIPPET CHAINS (Цепочки: именованная последовательность сниппетов)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_chains (
  id         INTEGER PRIMARY KEY,
  user_id    INTEGER NOT NULL,
  name       TEXT NOT NULL COLLATE NOCASE,
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  auto_enter INTEGER NOT NULL DEFAULT 0, -- v14: 1 = жать Enter после шага, если сниппет сам им не кончается
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX IF NOT EXISTS ix_chains_name_user ON snippet_chains(name COLLATE NOCASE, user_id);
CREATE INDEX IF NOT EXISTS ix_chains_user ON snippet_chains(user_id);

---------------------------------------------------------
-- 12.1. SNIPPET CHAIN STEPS (Шаги цепочки: порядок, пауза после шага,
--       v17: таймаут печати, целевое окно, continue-on-error, переменные)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS snippet_chain_steps (
  id                INTEGER PRIMARY KEY,
  chain_id          INTEGER NOT NULL,
  position          INTEGER NOT NULL,
  snippet_id        INTEGER NOT NULL,
  pause_ms          INTEGER NOT NULL DEFAULT 0 CHECK (pause_ms >= 0),
  timeout_ms        INTEGER NOT NULL DEFAULT 0 CHECK (timeout_ms >= 0), -- 0 = стандартный лимит (20 с)
  target_window     TEXT NOT NULL DEFAULT '',    -- '' = окно цепочки, иначе подстрока заголовка/класс
  continue_on_error INTEGER NOT NULL DEFAULT 0,  -- 1 = ошибка шага не останавливает цепочку
  vars              TEXT NOT NULL DEFAULT '',    -- присваивания "ИМЯ=значение", перевод строки - разделитель
  FOREIGN KEY (chain_id)   REFERENCES snippet_chains(id) ON DELETE CASCADE,
  FOREIGN KEY (snippet_id) REFERENCES snippets(id)       ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS ix_chain_steps_chain   ON snippet_chain_steps(chain_id, position);
CREATE INDEX IF NOT EXISTS ix_chain_steps_snippet ON snippet_chain_steps(snippet_id);

---------------------------------------------------------
-- 12.2. SAVED QUERIES (Умные папки: именованные сохранённые запросы)
---------------------------------------------------------
CREATE TABLE IF NOT EXISTS saved_queries (
  id         INTEGER PRIMARY KEY,
  user_id    INTEGER NOT NULL,
  name       TEXT NOT NULL COLLATE NOCASE,
  query_text TEXT NOT NULL,
  created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
  FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE UNIQUE INDEX IF NOT EXISTS ix_saved_queries_name_user ON saved_queries(name COLLATE NOCASE, user_id);
CREATE INDEX IF NOT EXISTS ix_saved_queries_user ON saved_queries(user_id);

---------------------------------------------------------
-- 13. TRIGGERS (Бизнес-правила БД и синхронизация FTS)
---------------------------------------------------------

-- Запрет перемещения категорий в чужие workspace
CREATE TRIGGER IF NOT EXISTS trg_categories_same_workspace_insert
BEFORE INSERT ON snippet_categories
WHEN NEW.parent_id IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, 'Родительская категория принадлежит другому workspace')
    WHERE (SELECT user_id FROM snippet_categories WHERE id = NEW.parent_id) <> NEW.user_id;
END;

-- ВАЖНО: Триггер trg_snippets_updated_at УДАЛЕН.
-- Обновление поля updated_at теперь контролируется приложением в TSnippetService.

-- Обновление статистики (добавление запуска)
DROP TRIGGER IF EXISTS trg_runs_ai;
CREATE TRIGGER trg_runs_ai
AFTER INSERT ON snippet_runs
BEGIN
  INSERT INTO snippet_stats (snippet_id, exec_count, last_exec_at)
  VALUES (NEW.snippet_id, 1, NEW.run_at)
  ON CONFLICT(snippet_id) DO UPDATE SET
    exec_count   = snippet_stats.exec_count + 1,
    last_exec_at = CASE
                     WHEN excluded.last_exec_at > snippet_stats.last_exec_at OR snippet_stats.last_exec_at IS NULL
                     THEN excluded.last_exec_at
                     ELSE snippet_stats.last_exec_at
                   END;
END;

-- Обновление статистики (удаление запуска)
DROP TRIGGER IF EXISTS trg_runs_ad;
CREATE TRIGGER trg_runs_ad
AFTER DELETE ON snippet_runs
BEGIN
  UPDATE snippet_stats SET exec_count = exec_count - 1 WHERE snippet_id = OLD.snippet_id;
  UPDATE snippet_stats SET last_exec_at = (SELECT MAX(run_at) FROM snippet_runs WHERE snippet_id = OLD.snippet_id) WHERE snippet_id = OLD.snippet_id;
  DELETE FROM snippet_stats WHERE snippet_id = OLD.snippet_id AND exec_count <= 0;
END;

-- Обновление статистики (изменение запуска)
DROP TRIGGER IF EXISTS trg_runs_au;
CREATE TRIGGER trg_runs_au
AFTER UPDATE ON snippet_runs
BEGIN
  UPDATE snippet_stats SET exec_count = exec_count - 1 WHERE snippet_id = OLD.snippet_id;
  UPDATE snippet_stats SET last_exec_at = (SELECT MAX(run_at) FROM snippet_runs WHERE snippet_id = OLD.snippet_id) WHERE snippet_id = OLD.snippet_id;
  DELETE FROM snippet_stats WHERE snippet_id = OLD.snippet_id AND exec_count <= 0;

  INSERT INTO snippet_stats (snippet_id, exec_count, last_exec_at)
  VALUES (NEW.snippet_id, 1, NEW.run_at)
  ON CONFLICT(snippet_id) DO UPDATE SET
    exec_count = snippet_stats.exec_count + 1,
    last_exec_at = CASE
                     WHEN excluded.last_exec_at > snippet_stats.last_exec_at OR snippet_stats.last_exec_at IS NULL
                     THEN excluded.last_exec_at
                     ELSE snippet_stats.last_exec_at
                   END;
END;

-- История версий: снимок заменяемой версии при реальном изменении контента.
-- Не срабатывает, пока установлен флаг history_suppressed (массовый импорт).
CREATE TRIGGER IF NOT EXISTS trg_snippets_history_au
AFTER UPDATE ON snippets
WHEN OLD.content <> NEW.content
 AND (SELECT value FROM service_flags WHERE name = 'history_suppressed') <> '1'
BEGIN
  INSERT INTO snippet_history (snippet_id, title, content, comment, category_id)
  VALUES (OLD.id, OLD.title, OLD.content, OLD.comment, OLD.category_id);
END;

-- FTS: Синхронизация при обновлении названия тега
DROP TRIGGER IF EXISTS trg_tags_au;
CREATE TRIGGER trg_tags_au
AFTER UPDATE OF name ON tags
BEGIN
  DELETE FROM snippet_fts WHERE rowid IN (SELECT snippet_id FROM snippet_tags WHERE tag_id = NEW.id);
  INSERT INTO snippet_fts(rowid, title, content, comment, tags)
  SELECT s.id, s.title, s.content, s.comment,
    (SELECT group_concat(t.name, ' ') FROM snippet_tags st JOIN tags t ON t.id = st.tag_id WHERE st.snippet_id = s.id)
  FROM snippets s WHERE s.id IN (SELECT snippet_id FROM snippet_tags WHERE tag_id = NEW.id);
END;

-- FTS: Синхронизация при удалении тега
DROP TRIGGER IF EXISTS trg_tags_ad;
CREATE TRIGGER trg_tags_ad
AFTER DELETE ON tags
BEGIN
  DELETE FROM snippet_fts WHERE rowid IN (SELECT snippet_id FROM snippet_tags WHERE tag_id = OLD.id);
  INSERT INTO snippet_fts(rowid, title, content, comment, tags)
  SELECT s.id, s.title, s.content, s.comment,
    (SELECT group_concat(t.name, ' ') FROM snippet_tags st JOIN tags t ON t.id = st.tag_id WHERE st.snippet_id = s.id)
  FROM snippets s WHERE s.id IN (SELECT snippet_id FROM snippet_tags WHERE tag_id = OLD.id);
END;

-- FTS: Синхронизация при добавлении сниппета
CREATE TRIGGER IF NOT EXISTS trg_fts_snip_ai
AFTER INSERT ON snippets
BEGIN
  INSERT INTO snippet_fts(rowid, title, content, comment, tags)
  VALUES (
    NEW.id, NEW.title, NEW.content, NEW.comment,
    (SELECT group_concat(t.name, ' ') FROM snippet_tags st JOIN tags t ON t.id = st.tag_id WHERE st.snippet_id = NEW.id)
  );
END;

-- FTS: Синхронизация при обновлении сниппета
CREATE TRIGGER IF NOT EXISTS trg_fts_snip_au
AFTER UPDATE ON snippets
BEGIN
  DELETE FROM snippet_fts WHERE rowid = OLD.id;
  INSERT INTO snippet_fts(rowid, title, content, comment, tags)
  VALUES (
    NEW.id, NEW.title, NEW.content, NEW.comment,
    (SELECT group_concat(t.name, ' ') FROM snippet_tags st JOIN tags t ON t.id = st.tag_id WHERE st.snippet_id = NEW.id)
  );
END;

-- FTS: Синхронизация при удалении сниппета
CREATE TRIGGER IF NOT EXISTS trg_fts_snip_ad
AFTER DELETE ON snippets
BEGIN
  DELETE FROM snippet_fts WHERE rowid = OLD.id;
END;

-- FTS: Синхронизация при привязке тега
DROP TRIGGER IF EXISTS trg_snippet_tags_ai;
CREATE TRIGGER IF NOT EXISTS trg_snippet_tags_ai
AFTER INSERT ON snippet_tags
BEGIN
  DELETE FROM snippet_fts WHERE rowid = NEW.snippet_id;
  INSERT INTO snippet_fts(rowid, title, content, comment, tags)
  SELECT s.id, s.title, s.content, s.comment,
    (SELECT group_concat(t.name, ' ') FROM snippet_tags st JOIN tags t ON t.id = st.tag_id WHERE st.snippet_id = s.id)
  FROM snippets s WHERE s.id = NEW.snippet_id;
END;

-- FTS: Синхронизация при отвязке тега
DROP TRIGGER IF EXISTS trg_snippet_tags_ad;
CREATE TRIGGER IF NOT EXISTS trg_snippet_tags_ad
AFTER DELETE ON snippet_tags
BEGIN
  DELETE FROM snippet_fts WHERE rowid = OLD.snippet_id;
  INSERT INTO snippet_fts(rowid, title, content, comment, tags)
  SELECT s.id, s.title, s.content, s.comment,
    (SELECT group_concat(t.name, ' ') FROM snippet_tags st JOIN tags t ON t.id = st.tag_id WHERE st.snippet_id = s.id)
  FROM snippets s WHERE s.id = OLD.snippet_id;
END;

---------------------------------------------------------
-- 14. VIEWS (Представления)
---------------------------------------------------------
CREATE VIEW IF NOT EXISTS v_snippet_top_overall AS
SELECT s.id AS snippet_id,
       s.user_id,
       s.title,
       s.category_id,
       st.exec_count,
       st.last_exec_at
FROM snippets s
JOIN snippet_stats st ON st.snippet_id = s.id;