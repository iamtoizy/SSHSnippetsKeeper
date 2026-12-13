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
