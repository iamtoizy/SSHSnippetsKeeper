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
