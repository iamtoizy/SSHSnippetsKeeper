# SRE/CLI features - прогресс реализации

> **ПРОЧТИ ЭТОТ ФАЙЛ ПЕРВЫМ после сжатия контекста.** Он единственный источник правды.
> Оригинальный список идей лежит в `C:\Users\toizy\AppData\Local\Temp\opencode\sre-feature-ideas.md`.
> В конце КАЖДОГО этапа обнови разделы "Снимок состояния", "Текущее состояние" и "Следующий шаг", затем только завершай ответ.
> Не рассчитывай на память чата: после сжатия её не будет.

## Снимок состояния — читать первым (2026-12-03)

- Проект: Delphi/VCL, ветка `main`.
- Текущая ветка: `main`; `origin/main` указывает на `66de62f` (справка запушена). Локально не запушены README/docs `e69c49d` и запись статуса после него.
- Закоммичено: п. 1 `b719b77`, п. 2 `38f2279`, JSON Security Report `f0af32e`, хосты и target rules `f704585` + `92e2cac`, снимок прогресса `6fc4e10`, п. 3 `cdf6b68`, п. 5 `5c1e1bc`, п. 6 `77c62dc`, справка `66de62f`, README/docs `e69c49d`.
- Untracked-пути, которые **не трогать**: `.kilo/`, `.rufp/`, `Assets/ExeData/snippets-db-key-2026-11-22_16-16-13.json`.
- Актуальный baseline: сборка приложения и тестов Debug/Win64 успешна, DUnitX **814/814**, падений и ошибок нет.
- Текущая версия схемы БД: `APP_DB_VERSION = 17`, `PRAGMA user_version = 17`, миграция `V017__chain_steps_v2.sql` / `SCHEMA_MIGRATION_017` (колонки `snippet_chain_steps`: `timeout_ms`, `target_window`, `continue_on_error`, `vars`; `Resources/Migrations.res` пересобран brcc32).
- П. 6 «Chains 2.0» реализован и закоммичен `77c62dc`: шаг цепочки получил таймаут печати (`TimeoutMs`, 0 = стандарт 20000), целевое окно (`TargetWindow` - подстрока заголовка или класс, выбор через `TChainRunner.FindStepTargetWindow`), `ContinueOnError` (ошибка шага/таймаут не останавливают цепочку, в конце сводка `Chains.Run.SummaryFailedSteps`) и переменные (`Vars` = строки `ИМЯ=значение`; `NormalizeChainVars` в `Core.Entities.Chain`; резолв макросов на старте шага через `TMacroEngine.ResolveSingleLine`; чтение в сниппете `{CVAR:ИМЯ}` из `TMacroContext.Variables`, заполняются через `TSnippetRunner.ChainVariables`). Таймаут-шаг закрывает строку аудита `'unknown'` как `failed` через `TRunAuditFilter.ChainID/ChainStep` (`MarkChainStepFailed`). Редактор: `edTimeout`, `edTarget`, `memVars`, `chkContinueOnError`, колонка «Опции» (маркеры C/T/W/$). Локали: `Chains.Editor.TimeoutSec/TimeoutHint/TargetWindow/TargetWindowHint/ContinueOnError/Vars/VarsHint/ColFlags`, `Chains.Run.ErrorStepWindow/SummaryFailedSteps` в трёх json.
- П. 5 (audit trail + `-export-audit`) реализован и закоммичен: `V016` расширяет `snippet_runs`; `RunAuditService`/`RunAuditRepository`; CLI `-export-audit`; журнал «Запуски» в HistoryForm. Один запуск = одна строка, статистику ведёт триггер; шаги цепочек пишут chain_id/chain_step.
- П. 4 (хосты + target-window rules) реализован в базовом объёме и вручную проверен в изолированной VCL-копии. Неизвестный или неоднозначный хост блокирует ввод для привязанного сниппета.
- П. 3 реализован: `DenyPolicyService`, CLI `-check-deny -title [-json]`, Import/Export, общий `Common.TitlePattern`.
- Интерактивный запуск сниппета с живой печатью и просмотр журнала «Запуски» в UI не проверялись на живом окне; подтверждены CLI-миграции v16→v17 (`/migrate` на трёх копиях БД в Temp\rufp\chains2-smoke), `checkdb`, DUnitX.
- README и HelpText актуализированы 2026-12-03: журнал запусков и `-export-audit`, `-hosts`, хосты/целевые окна, Chains 2.0 и `{CVAR}`, миграции V001–V017, счётчик тестов 814.
- Следующая задача: retention/prune журнала запусков или ИБ-рекомендации (предупреждение при plaintext-экспорте аудита).
- Коммиты делать после каждого шага **без пуша**; пуш только по отдельной явной команде пользователя.

## Цель

Сделать из SSHSnippetsKeeper удобный инструмент для SRE в части диагностики, безопасности и поиска, **не превращая его в SSH-клиент**.

## Согласованный объём

### Этап 1 (2026-11-29, завершён и запушен)

**В работу:**
1. `ssk doctor` - диагностика установки с понятными exit code.
2. Security Report 2.0 в урезанном виде: новые паттерны, JSON. Без severity и SARIF.
3. LOCAL 2.0 без Esc: настраиваемые `TimeoutMs`/`MaxOutputBytes`, stderr, однострочный режим, JSON-режим. Дефолты обратно совместимые.
4. Поиск `last_run:` и `exec_count>`/`>=`/`<`/`<=`/`=` поверх `snippet_stats`. Без `result:`.
5. Консольные `-list`, `-search`, `-export` с JSON-выводом.
6. Левая навигация в Настройках и исправление ложного предупреждения о несохранённых изменениях.

**Важно:** старая строка «Явно исключено: инвентарь хостов, audit trail, deny-политики как код...» относилась **только к этапу 1**. Она **не отменяет** новый план, согласованный 2026-11-30 ниже.

Явно исключено из этапа 1 и не пересматривалось: Offline AI, профили rsync, Git-синхронизация, секреты из Vault/KMS, SSH-клиент, кроссплатформенность, публичный plugin API.

### Этап 2 (2026-11-30, согласован, в работе: п. 1-4 закоммичены)

Полный порядок и объём описаны в разделе **«Новый согласованный план (2026-11-30)»** ниже.

Кратко:
1. Рекурсивный `cat:`.
2. CLI `-run <id> --dry-run` с JSON-транскриптом.
3. Deny-политики как код: `deny-set.json` + `-check-deny`.
4. Инвентарь хостов + `host:` + completion + **правила целевых окон allow/deny** — миграция `V015`.
5. Audit trail + `-export-audit` — миграция `V016`.
6. Chains 2.0 — только после аудита.
7. Rsync/Git/Vault/Offline AI — отдельные инициативы, в этот цикл не входят.

## Правила работы

- Коммиты и пуш только по явной команде пользователя. Сейчас разрешены коммиты после каждого шага, **пуш запрещён** без отдельной команды.
- После каждого этапа обновить разделы **«Снимок состояния»**, **«Текущее состояние»**, **«Следующий шаг»** и **«Журнал проверок»**, затем только завершать ответ.
- После каждого изменённого файла: собрать тесты, прогнать тесты, записать результат в «Журнал проверок».
- Сборка тестов (PowerShell):
  `& cmd.exe /c '"C:\Program Files (x86)\Embarcadero\Studio\23.0\Bin\rsvars.bat" && msbuild Tests\SSHSnippetsKeeperTests.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /nologo /v:q'`
- Запуск тестов:
  `& 'Tests\bin\Win64\Debug\SSHSnippetsKeeperTests.exe'`
- Сборка приложения:
  `& cmd.exe /c '"C:\Program Files (x86)\Embarcadero\Studio\23.0\Bin\rsvars.bat" && msbuild SSHSnippetsKeeper.dproj /t:Build /p:Config=Debug /p:Platform=Win64 /nologo /v:q'`
- После сборки `Resources\SSHSnippetsKeeper.res` и `Tests\SSHSnippetsKeeperTests.res` могут поменяться как артефакты - вернуть командой
  `git checkout -- Resources/SSHSnippetsKeeper.res Tests/SSHSnippetsKeeperTests.res`.
- Новый DUnitX-тест обязательно зарегистрировать в `Tests\SSHSnippetsKeeperTests.dpr`.
- Комментарии в коде: короткое тире, обычные кавычки, без избыточности.

## Решения

### Этап 1

- Без SARIF: формат экспорта отчёта безопасности остаётся JSON.
- Без Esc-отмены LOCAL: это требует связки потоков и UI, делается отдельно.
- `result:` в языке запросов не добавлять: программа не знает результат удалённой команды.
- Severity в Security Report не добавлять: требует сквозной цепочки `pattern -> range -> finding -> UI`, а текущему JSON-потребителю он не нужен.
- Ленивый hint-кэш не делать: `TMainForm.lvSnippetsInfoTip` уже работает с загруженной в память моделью, кэш потребовал бы ID-only `Item.Data` и инвалидации на 5 путях изменения списка.
- Новые поля настроек, если понадобятся, добавлять с дефолтами в `SanitizeSettings`, чтобы старый `settings.json` не ломался.
- Чувствительные данные в логах не печатать.
- Kubeconfig-паттерн добавлен до `ExplicitPasswordKey`, иначе причина находки была бы общей.
- LOCAL-опции передавать через `TMacroContext`, не через токены: кэш токенов использует только исходный текст как ключ.
- Поисковые эпохи — секунды; `snippet_stats` может не иметь строки, поэтому `LEFT JOIN` + `COALESCE(...)`.
- Malformed `exec_count>=`/числовые фильтры поглощаются и игнорируются; обычный `exec_count` остаётся обычным словом.

### Этап 2

- Правила целевых окон добавляются **в `V015` вместе с хостами**, чтобы аудит `V016` сразу хранил `host_id`.
- `deny` всегда сильнее `allow`. Если совпали и разрешение, и запрет — печать блокируется.
- Проверка target policy выполняется **до печати в окно**. После печати проверять бессмысленно.
- Тихий bypass не делать. Если позже понадобится обход блокировки — только явное подтверждение и запись в аудит.
- Проверять не только заголовок окна, но и метаданные хоста (`env`, имя, группы), класс окна и process name. Заголовок — слабый сигнал.
- Существующий визуальный редактор в `UI/Forms/WindowDenyBuilderUI.pas` **переиспользовать**, не писать второй с нуля.
- Глобальные deny-наборы из `settings.json` остаются самостоятельным слоем; `TProcessProfile.EvaluateGlobalDeny` остаётся общим гейтом.
- Формат `-run --dry-run` должен сразу содержать место под `targetPolicy`, чтобы позже не менять контракт.
- Для удалённых команд в аудите не писать `success`: честные статусы — `typed` или `unknown`.

## Чек-лист

| # | Задача | Статус | Примечание |
|---|---|---|---|
| 0 | Механизм сохранения прогресса | готово | этот файл + указатель в `sre-feature-ideas.md` |
| 1 | Изучение точек расширения | готово | точки расширения зафиксированы ниже |
| 2 | `ssk doctor` | готово | parser, dispatch, JSON, exit codes, тесты |
| 3 | Security Report 2.0 | готово | 5 паттернов, 3 локали, JSON; severity/SARIF пропущены |
| 4 | LOCAL 2.0 | готово | таймаут/лимит, stderr, json-режим, UI, дефолты |
| 5 | Поиск `last_run`/`exec_count` | готово | `LEFT JOIN` + `COALESCE`, эпоха в секундах |
| 6 | CLI `-search`/`-list`/`-export` | готово | JSON stdout/файл, `-fts`/`-limit`/`-user` |
| 7 | Ленивый hint-кэш | пропущено | риск инвалидации выше выгоды |
| 8 | Документация и справка этапа 1 | готово | README, HelpText и ключи в трёх локалях |
| 9 | Левая навигация + false dirty | готово | `lvNavChange` переснимает baseline только для чистого состояния |
| 10 | Снимок состояния / сохранение плана | готово | 2026-11-30, этот файл; закоммичен в `b719b77` |
| 11 | Рекурсивный `cat:` | готово | `WITH RECURSIVE`, `UNION` обрывает циклы, +3 теста |
| 12 | CLI `-run <id> --dry-run` | готово | `-run=<id> -dry-run`, JSON, `[redacted]`, без `OnRecordRun` |
| 13 | Deny-политики как код | готово | `DenyPolicyService`, `deny-set.json`, `-check-deny`, JSON, Import/Export, `Common.TitlePattern`; +27 тестов |
| 14 | Хосты + `host:` + target rules `V015` | готово (базовый объём) | создание/редактирование хостов, группы, привязки, `host:`, `-hosts`, allow/deny, RegEx-редактор, автодополнение и сводный предпросмотр; закоммичено `f704585`, `92e2cac` |
| 15 | Audit trail `-export-audit` `V016` | готово | п. 5; закоммичено `5c1e1bc` |
| 16 | Chains 2.0 | готово | п. 6; `V017`, таймаут/окно/COE/переменные на шаг, `{CVAR}`; закоммичено `77c62dc` |
| 17 | Rsync/Git/Vault/Offline AI | не в цикле | п. 7; отдельные инициативы |

## Новый согласованный план (2026-11-30)

### 1. Рекурсивный `cat:`

**Цель:** `cat:parent` должен находить сниппеты во всех вложенных категориях.

**Что делать:**
- в `Common/Common.QueryLanguage.pas` оставить префикс `cat`;
- в `Data/Repositories/SnippetRepository.pas` заменить текущий `name LIKE` на `WITH RECURSIVE`:

```sql
WITH RECURSIVE category_tree(id) AS (
    SELECT id FROM categories WHERE lower(name) LIKE ?
    UNION ALL
    SELECT c.id FROM categories c
    JOIN category_tree t ON c.parent_id = t.id
)
SELECT ... WHERE sc.category_id IN (SELECT id FROM category_tree)
```

- FTS-триггеры и `snippet_stats` не трогать.

**Тесты:** категория → подкатегория → сниппет; регистронезависимость; старые сниппеты не теряются.

**Статус 2026-11-30:** готово. В `SearchAdvanced` используется `EXISTS (WITH RECURSIVE category_tree ... UNION ...)`, несколько `cat:` объединяются через OR. Добавлены 3 теста в `Tests/Tests.SearchTags.pas`; README обновлён.

---

### 2. CLI `-run <id> --dry-run`

**Цель:** безопасный предпросмотр команды для CI/чатботов.

**Что делать:**
- `Common/Common.CmdLine.pas`: `RunSnippetID: Integer`, `DryRun: Boolean`, разбор `-run=<id>`, `-run <id>`, `-dry-run`, включение в `HasConsoleCommand`.
- `Data/Data.Database.Migrations.pas`: `ExecuteRunCommand` рядом с `ExecuteListCommand`/`ExecuteSearchCommand`.
- Открывать БД только через `ResolveExistingDbFile`; ключ через `ConsoleDbKeyMaterial`, не печатать.
- Использовать `TSnippetRepository.GetByID`, `TMacroEngine.ValidateCommands`, `TMacroEngine.DryRunTranscript`.
- Минимальный `TMacroContext`: `DryRun := True`, `OnConfirm := True`, детерминированные `OnInput`, **`OnRecordRun` не вызывать**.
- Password-подобные вводы заменять на `[redacted]`.

**JSON:**

```json
{
  "format": "ssk-run-dry-run",
  "version": 1,
  "generator": "SSHSnippetsKeeper",
  "snippet": { "id": 42, "title": "...", "categoryId": 3, "language": "bash" },
  "dryRun": true,
  "transcript": [
    { "kind": "text", "macro": "kubectl get pods", "name": "", "detail": "", "inputType": "", "warning": "" }
  ],
  "targetPolicy": { "decision": "unknown", "reason": "", "matchedRules": [] },
  "warnings": [],
  "errors": []
}
```

**Exit codes:** `0` OK, `2` схема новее, `3` не найден/невалиден/ошибка JSON, `4` нет БД/пользователя, `5` integrity.

**Документы:** `README.md`, `CmdLine.HelpText` в `ui-texts.ru.json`, `ui-texts.en.json`, `ui-texts-master.json`. Прямо написать: `-dry-run` не печатает в терминал и не запускает удалённую команду.

**Статус 2026-11-30:** готово. Парсер понимает `-run=<id>`, `-run <id>`, `-dry-run`; `ExecuteRunCommand` открывает БД через `ExecuteDataCommand`, строит транскрипт через `TMacroEngine.DryRunTranscript`, `targetPolicy` оставлен заглушкой. `OnRecordRun` не назначается, парольные INPUT и их macro заменяются на `[redacted]`. Добавлены 4 теста парсера и 3 теста JSON. Вручную проверены exit code 3 для `-run=abc -dry-run` и `-run=1` без `-dry-run`.

---

### 3. Deny-политики как код

**Цель:** политику блокировки окон можно коммитить в Git и проверять в CI.

**Формат:**

```json
{
  "format": "ssk-deny-set",
  "version": 1,
  "name": "prod-safe",
  "rules": [
    {
      "name": "Prod DB",
      "pattern": ".*prod.*db.*",
      "caseSensitive": false,
      "enabled": true
    }
  ]
}
```

**Что делать:**
- новый `DenyPolicyService`: `LoadFromFile`, `SaveToFile`, `Validate`, `TestTitle`, `ApplyToSettings`;
- санитизация по правилам `Tests/Tests.DenyRuleSets.pas`: пустые имена, дубли без учёта регистра, битые regex, trim, orphan `ActiveDenyRuleSet`;
- CLI `-check-deny=<file> -title=<window title> [-json] [-db=<file>]`;
- exit `0` — политика загружена и оценена, независимо от `blocked`; `3` — невалидный JSON/policy/regex; `4` — файл не найден;
- в `UI/Forms/WindowDenyBuilderUI.pas`: Import/Export;
- вынести pattern-редактор в переиспользуемый компонент, чтобы п. 4 использовал его же.

**JSON:**

```json
{
  "format": "ssk-deny-check",
  "version": 1,
  "file": "C:\\...\\deny-set.json",
  "name": "prod-safe",
  "title": "...prod-db...",
  "blocked": true,
  "matchedRules": [{ "name": "Prod DB", "pattern": ".*prod.*db.*" }],
  "errors": []
}
```

**Тесты:** roundtrip, legacy JSON, invalid regex, case-sensitive/insensitive, пустой набор, «prod title blocked».

---

### 4. Инвентарь хостов + `host:` + target-window rules (`V015`)

#### 4.1 Миграция

Обязательные 5 точек:

1. `Database/Migrations/V015__hosts_inventory.sql`
2. `Database/Migrations/Migrations.rc` → `SCHEMA_MIGRATION_015`
3. `Data/Data.Database.Migrations.pas`, `MIGRATIONS` → `(Version: 15, ResourceName: 'SCHEMA_MIGRATION_015')`
4. `APP_DB_VERSION = 15`
5. `Database/Schema/000_schema_init.sql` → `PRAGMA user_version = 15`

Таблицы:

```text
hosts(id, user_id, name, hostname, username, port, env, notes, created_at, updated_at)

host_groups(id, user_id, name, parent_id)

host_group_links(host_id, group_id)

snippet_hosts(snippet_id, host_id)

host_window_rules(
  id, host_id, effect, pattern_mode, title_pattern,
  window_class, process_exe, case_sensitive, priority, enabled, notes,
  created_at, updated_at
)

snippet_window_rules(
  id, snippet_id, effect, pattern_mode, title_pattern,
  window_class, process_exe, case_sensitive, priority, enabled, notes,
  created_at, updated_at
)
```

`effect` = `allow` или `deny`. Индексы: `ix_hosts_user_name`, `ix_host_groups_user_parent`, `ix_snippet_hosts_host`, `ix_host_window_rules_host`, `ix_snippet_window_rules_snippet`. FTS-триггеры не менять.

#### 4.2 Сервисы и CLI

- `Core.Entities.Host`
- `Data.Repositories.HostRepository`
- `Core.Services.HostService`
- репозиторий/сервис target-window rules;
- CLI `-hosts -db=<file> [-user=<name>] [-json]`.

#### 4.3 Поиск и completion

- `Common/Common.QueryLanguage.pas`: `host` в `KnownPrefixes`, `HostValues`;
- `SnippetRepository.SearchAdvanced`: JOIN `snippet_hosts`/`hosts`; сравнение `name`/`hostname`;
- хостовый completion provider;
- старые сниппеты без хоста не должны исчезать из поиска.

#### 4.4 UI

- редактор хоста: name, hostname, username, port, env, groups, notes;
- мультивыбор хостов в редакторе сниппета;
- переиспользуемый regex-редактор из `WindowDenyBuilderUI`:
  - `contains` / `startsWith` / `endsWith` / `exact` / `wildcard` / `regex`;
  - `TRegexSafety.PatternIsValid`;
  - живой preview по открытым окнам;
- новые поля: `effect` (`allow`/`deny`), `scope` (host/snippet), `priority`, `enabled`.

Preview должен показывать:

```text
test-web-01 - MobaXterm    разрешено    rule: .*test.*
prod-web-01 - MobaXterm    заблокировано rule: .*prod.*
```

#### 4.5 Проверка в `TSnippetRunner`

Порядок:

```text
1. глобальный deny из настроек
2. deny хоста
3. deny сниппета
4. allow правила, если они есть
5. только потом печать
```

При блокировке: команда не печатается, показывается причина и совпавшее правило. Тихий bypass запрещён.

#### 4.6 Тесты и/docs

- `test` разрешён, `prod` заблокирован;
- `allow + deny` → blocked;
- пустой/несовпавший заголовок → blocked;
- invalid regex → ошибка;
- `env=prod` блокируется даже без слова `prod` в заголовке;
- migration `V015`, `user_version=15`;
- CLI `-hosts`;
- README, `docs/window-filters.md`, три локали.

---

### 5. Audit trail (`V016`)

#### Схема

Расширить `snippet_runs`:

```text
command_snapshot TEXT NOT NULL DEFAULT ''
host_id INTEGER REFERENCES hosts(id) ON DELETE SET NULL
target_window_class TEXT
target_window_title TEXT
mode TEXT NOT NULL DEFAULT 'real'        -- real / dry-run
status TEXT NOT NULL DEFAULT 'typed'      -- typed / failed / blocked / canceled / unknown
started_at INTEGER
duration_ms INTEGER
local_exit_code INTEGER
error TEXT
chain_id INTEGER
chain_step INTEGER
```

- `ALTER TABLE ADD COLUMN` делать через guard-функции по образцу `EnsureSnippetColumn`/`EnsureChainColumn`.
- Старые триггеры `trg_runs_ai/ad/au` **не трогать**.
- Индексы: `ix_runs_status_time`, `ix_runs_host_time`.
- Отдельный FTS для аудита не нужен.

#### Сервисы и CLI

- `RunAuditRepository`, `RunAuditService`;
- сохранить совместимость `TRecordRunCallback(SnippetID, UserID)`;
- добавить `BeginRun`/`FinishRun`;
- CLI `-export-audit=<file> -db=<file> [-user=<name>] [-from=<epoch>] [-to=<epoch>] [-host=<name>] [-status=<status>]`.

**Exit codes:** `0` OK, `2` схема новее, `3` ошибка записи/фильтра, `4` нет БД/пользователя.

#### UI и безопасность

- HistoryForm: колонки `Host`, `Mode`, `Status`, `Duration`; фильтры по статусу/хосту;
- redaction command snapshot и заголовков окон;
- аудит всегда включён, без опции выключения;
- retention/prune — отдельно, позже;
- `typed` не выдавать за успешное remote-выполнение.

---

### 6. Chains 2.0

Только после аудита:

- переменные между шагами;
- `continue-on-error`;
- таймаут шага вместо `STEP_STALL_TIMEOUT_MS = 20000`;
- target window на шаг;
- `chain_id`/`chain_step` в аудит.

**Статус 2026-12-01:** готово; закоммичено `77c62dc`.

- Схема: `V017__chain_steps_v2.sql` + guard `EnsureChainStepColumn` в раннере; колонки `snippet_chain_steps`: `timeout_ms INTEGER DEFAULT 0 CHECK(>=0)`, `target_window TEXT DEFAULT ''`, `continue_on_error INTEGER DEFAULT 0`, `vars TEXT DEFAULT ''`; `000_schema_init.sql` синхронизирован (`user_version = 17`), `Migrations.rc` + `Resources/Migrations.res` пересобраны brcc32.
- Переменные: присваивания `ИМЯ=значение` по строкам; `NormalizeChainVars` (trim, имя по `IsValidChainVarName` - буква/`_` дальше буквы/цифры/`_`, до 64 символов, значение до 1000, максимум 16 строк) в `Core.Entities.Chain`; резолв `{DATETIME}/{ENV}/{CLIPBOARD}/{CVAR}/{UUID}/{RANDOM}` на старте шага через `TMacroEngine.ResolveSingleLine` (COUNTER/INPUT/LOCAL остаются литералом); чтение `{CVAR:ИМЯ}` - новый value-макрос, имя неизвестной переменной печатает пустую строку, `{CVAR}` без аргумента - fail-closed `tkUnknown`. `${VAR}` bash остаётся текстом (сигильная проверка).
- `continue-on-error`: ошибка шага (сниппет не найден, окно шага не найдено, сбой печати, таймаут) с `ContinueOnError` не останавливает цепочку, счётчик FailedSteps, в конце сводка `SummaryFailedSteps`. Без флага поведение прежнее (стоп с причиной).
- Таймаут: `Steps[I].TimeoutMs` (0 = `DEFAULT_STEP_STALL_TIMEOUT_MS = 20000`, максимум `CHAIN_STEP_MAX_TIMEOUT_MS = 600000`); детектор зависания использует `StepTimeout`; таймаут закрывает `'unknown'`-строку аудита как `failed` через `MarkChainStepFailed` (фильтр `TRunAuditFilter.ChainID/ChainStep`, добавлены в сущность и репозиторий).
- Target window: `FindStepTargetWindow` - подстрока заголовка или класс среди разрешённых окон; не найдено → ошибка шага. Пусто → общее окно цепочки (выбор один раз перед началом).
- UI редактора: `edTimeout` (сек, 0-600), `edTarget`, `memVars` (по строке на присваивание, чистка на Exit), `chkContinueOnError`, колонка «Опции» с маркерами C/T/W/$; все правки применяются при `OK` через `ApplyStepEdits`.
- Тесты: `Tests.Chains` `GetSteps_NewFieldsRoundtrip`, `ReplaceSteps_*` расширены, `NormalizeVars_TrimsAndDropsInvalid`, `ReplaceSteps_NegativeTimeoutRejected`; `Tests.DbMigrations` `V017_UpgradesChainStepsAndKeepsDefaults`, `RunAudit_OneRowPerRun` расширен фильтром ChainID/ChainStep и закрытием failed; `Tests.MacroEngine` +7 (`{CVAR}` parse/unknown/resolution/empty, `ResolveSingleLine`, bash `${VAR}`). DUnitX **814/814**. CLI-смоук: `/migrate` v16→v17 на копиях БД, `/checkdb` ok.

---

### 7. Не в этом цикле

- Profiling rsync — точечно позже;
- Git sync — отдельная инициатива;
- Vault/KMS secrets — отдельная инициатива с redaction/ротацией;
- Offline AI out-of-box — отдельная инициатива;
- SSH-клиент, кроссплатформенность, публичный plugin API — исключены изначально.

## Точки расширения

### Этап 1

- CLI: `TCmdLineParams` (`Common/Common.CmdLine.pas`), dispatch в `SSHSnippetsKeeper.dpr` и `Data/Data.Database.Migrations.pas`; `ConsoleWrite`, `DoctorChecksToJson`, `SnippetsToJson`.
- LOCAL: `CaptureLocalStdout` (`Common/Common.Helpers.pas`), `TLocalAction.Execute` (`MacroEngine/MacroActions.pas`), опции в `TMacroContext` (`MacroEngine/MacroInputTypes.pas`), дефолты в `SanitizeSettings` (`Common/Common.Settings.pas`).
- Query: `TStructuredQuery` и `KnownPrefixes` (`Common/Common.QueryLanguage.pas`), `SearchAdvanced` (`Data/Repositories/SnippetRepository.pas`). Эпоха в **секундах**, обязательно `LEFT JOIN` + `COALESCE`.
- Hint-кэш: пропущен, см. решения.

### Этап 2

- Regex/окна: `Common/Common.TitlePattern.pas` — `TTitlePatternMode`, `TTitlePattern.Build`, `WildcardToRegex`; `UI/Forms/WindowDenyBuilderUI.pas` — редактор, превью, Import/Export; `Common.RegexSafety.TRegexSafety.PatternIsValid`; `Automation/ProcessProfile.pas` — `EvaluateGlobalDeny`, `MatchesWindow`, `SetGlobalDenyRules`.
- Deny-политика: `Core/Services/DenyPolicyService.pas` — `LoadFromFile`, `LoadFromJson`, `Validate`, `ToJson`, `SaveToFile`, `TestTitle`, `ApplyToSettings`, `CheckToJson`; CLI в `Common/Common.CmdLine.pas` и `Data/Data.Database.Migrations.pas`.
- Deny-типы: `Core/Core.Interfaces.Settings.pas` — `TGlobalTitleDenyRule`, `TDenyRuleSet`, `TAppSettings.DenyRuleSets`, `ActiveDenyRuleSet`.
- Запуск: `UI/Controllers/SnippetRunner.pas` — `BuildMacroContext`, `PickTargetWindow`, `TMacroContext.OnRecordRun`.
- Миграции: `Data/Data.Database.Migrations.pas` — `APP_DB_VERSION`, `MIGRATIONS`, `ApplyColumnGuards`, `ResolveExistingDbFile`, `ConsoleDbKeyMaterial`.
- Схема: `Database/Schema/000_schema_init.sql`, `Database/Migrations/Migrations.rc`.
- Тесты: `Tests/SSHSnippetsKeeperTests.dpr`, `Tests/Tests.ConsoleCommands.pas`, `Tests/Tests.DenyRuleSets.pas`, `Tests/Tests.DbMigrations.pas` как образцы.

## Текущее состояние

- Ветка `main`: `origin/main` = `66de62f` (справка запушена); локально не запушены `e69c49d` (README/docs) и запись статуса после него.
- П. 5 (audit trail) закоммичен `5c1e1bc feat: add run audit trail and export-audit CLI`.
- П. 6 «Chains 2.0» закоммичен `77c62dc feat: add chain step timeout, target window, continue-on-error and variables`: миграция `V017` (guard-колонки в `snippet_chain_steps`, `APP_DB_VERSION = 17`), шаг цепочки хранит таймаут/окно/COE/переменные, `TChainRunner` выполняет новые свойства и закрывает таймаут-аудит как `failed`, редактор получил поля таймаута, окна, переменных и чекбокс COE + колонку «Опции», макро-движок получил `{CVAR:ИМЯ}` и `ResolveSingleLine`. Локали master/ru/en дополнены. Тесты **814/814**, сборки Debug/Win64 успешны, `Resources/Migrations.res` пересобран, CLI-миграция v16→v17 проверена на копиях БД. Живой прогон цепочки с печатью в реальном окне не выполнялся.
- JSON-экспорт Security Report готов в `f0af32e`: весь отчёт независимо от экранного фильтра; только ID сниппета, признак доверия и причины срабатывания. Причина по энтропии больше не содержит префикс секрета.
- Хосты и target rules закоммичены в `f704585 feat: add host inventory and snippet target rules` и `92e2cac feat: complete host target policy editor and preview`.
- Инвентарь: миграция `V015`, добавление хостов и привязка к сохранённому сниппету через «Целевые окна», `host:` по имени и адресу, `-hosts` с JSON. Для сниппета можно задать RegEx-разрешение и запрет через `WindowDenyBuilderUI`; запрет сильнее разрешения. `TSnippetRunner` проверяет актуальное окно перед печатью, в том числе из GUI-предпросмотра, горячих клавиш и цепочек; отклонённый шаг останавливает цепочку.
- Для привязанного сниппета неизвестный или неоднозначный хост блокирует ввод. Заголовок окна не подтверждает SSH-хост. CLI dry-run без окна по-прежнему отдаёт `targetPolicy = unknown`. Добавлены редактирование существующих хостов, создание и переименование групп, изменение членства хоста и редактор RegEx-разрешения и запрета для выбранного хоста. Условия `env=`, `name=` и `group=` применяются к однозначно сопоставленному хосту; запрет имеет приоритет. Подсказки `host:` вызываются по Ctrl+Space, а сводный предпросмотр показывает результат сохранённой политики без ввода текста. `-check-deny` реализован в п. 3.
- В изолированной VCL-копии проверены сохранение и повторное открытие хоста с заметкой, создание и переименование группы, членство и два RegEx-правила. Причина сбоя DUnitX - пропущенная запятая в локализациях - устранена. Сборки приложения и тестов Debug/Win64 успешны, DUnitX: **773/773**, без утечек, падений и ошибок. Повторное открытие диалога подтвердило сохранение `env=test` (разрешение) и `env=prod` (запрет). По Ctrl+Space после `host:` меню показало имя и адрес хоста, а выбор имени подставил `host:"qa-policy-host"`. При первом открытии предпросмотра обнаружена ошибка инициализации формы; после исправления для локальных окон `ssh alpha.invalid` и `ssh beta.invalid` предпросмотр показал соответственно разрешение и запрет. Несохранённая замена разрешения на `env=prod` не изменила решения. Сниппеты не запускались, SSH-подключений не было.
- П. 3 плана готов: `Core/Services/DenyPolicyService.pas` строго читает и валидирует `ssk-deny-set` (`format`, `version`, имя политики, пустые/дублирующиеся имена, битые regex, trim), пишет UTF-8 JSON, проверяет заголовок и умеет импортировать политику в настройки. CLI `-check-deny=<файл> -title=<текст> [-json]` не требует БД; exit `0` — политика оценена (независимо от `blocked`), `3` — невалидный файл/regex, `4` — файл не найден. JSON-контракт `ssk-deny-check` совпадает с планом.
- В `WindowDenyBuilderUI` добавлены «Импорт…» и «Экспорт…» (в одиночном режиме скрыты). Импорт проверяет файл и заменяет черновик правил, применение — по «OK»; экспорт требует имя политики и валидирует набор. Построитель regex вынесен в `Common/Common.TitlePattern.pas` и переиспользуется редактором.
- П. 1 плана готов: `cat:` рекурсивно обходит дерево категорий, несколько `cat:` работают как OR, циклы `parent_id` обрываются через `UNION`.
- П. 2 плана готов: `-run=<id> -dry-run` выдаёт JSON-транскрипт, не печатает в терминал, не вызывает `OnRecordRun`, пароли заменяет на `[redacted]`.
- README и HelpText обновлены: `cat:` рекурсивен, `-dry-run` обязателен и безопасен.
- `doctor` вручную проверен: текстовый/JSON вывод, exit code `4` для отсутствующего `-db`.
- Ложное предупреждение «несохранённые изменения» в Настройках исправлено и покрыто регрессионными тестами.

## Следующий шаг

1. По команде пользователя: retention/prune журнала запусков или ИБ-рекомендации (предупреждение при plaintext-экспорте аудита).
2. Живой прогон цепочки и просмотр вкладки «Запуски» в GUI при необходимости.
3. Коммит после каждого шага делать без пуша; пуш **не делать** без отдельной явной команды пользователя.

## Журнал проверок

- 2026-11-29, база до изменений: тесты 717/717, сборки Debug/Win64 приложения и тестов проходили.
- 2026-11-29, после Security Report 2.0: сборка тестов успешна, тесты 725/725 (717 базовых + 8 новых, 1 старый тест заменён).
- 2026-11-29, после `ssk doctor`: сборки приложения и тестов успешны, тесты 735/735 (+3 parser, +7 console commands). `doctor`, `doctor -json`, `doctor -db=<missing>` (exit 4) проверены вручную.
- 2026-11-29, после поиска last_run/exec_count: сборка успешна, тесты 742/742 (+4 parser, +3 repository). README обновлён.
- 2026-11-29, после CLI -list/-search/-export: сборки успешны, тесты 745/745 (+3 JSON). Вручную проверены `-list`, `-search=tag:docker -limit=2`, `-export` (111 сниппетов). README и HelpText обновлены.
- 2026-11-29, после LOCAL 2.0 и финала: сборки успешны, тесты 752/752 (+2 CompactJsonOutput, +2 контекст/дефолты, +3 settings). README обновлён, generated .res откащены.
- 2026-11-29, после UI LOCAL: сборки успешны, тесты 753/753 (+1 тест шаблона). Добавлена вкладка «Локальные команды» с комбо таймаута/лимита/режима, дефолты в settings.template.json и три локали; GUI smoke-тест пройден.
- 2026-11-29, после левой навигации: сборки успешны, тесты 753/753. `TPageControl` keep-all-pages с `TabVisible=False`, слева `lvNav` на 170 px, ширина диалога 800 px, кнопки внизу справа; caption'ы берутся из уже переведённых вкладок, новые ключи не нужны. GUI smoke-тест пройден.
- 2026-11-29, исправление `EReadError` в `SettingsForm`: VCL `TListView` не имеет свойства `ShowColumns`; заменено на `ViewStyle=vsList` без колонок. `lvNavChange` перенесён в `published`, иначе DFM не мог привязать `OnChange`. Добавлен тест `TSettingsFormDFMTests.CreateDestroy_LoadsDFM`; тесты 754/754, сборки успешны.
- 2026-11-30, коммит `d3f73e9` отправлен в `origin/main` (включая ALLOWED-фикс `031965e` и весь SRE/CLI/LOCAL/UI-набор).
- 2026-11-30, ложное предупреждение «есть несохранённые изменения» при переходе по разделам настроек: `lvNavChange` теперь переснимает baseline только если до перехода правок не было; если пользователь уже что-то изменил, baseline остаётся прежним и предупреждение сохраняется. Добавлены регрессионные тесты, тесты 757/757, сборки успешны.
- 2026-11-30, коммит `f4d4924` отправлен в `origin/main`: `d3f73e9..f4d4924`. В коммит вошли только `UI/Forms/SettingsFormUI.pas`, `Tests/Tests.Settings.pas`, `Tests/SSHSnippetsKeeperTests.dpr`, `docs/SRE_IMPLEMENTATION_PROGRESS.md`.
- 2026-11-30, пользователь согласовал новый план; сохранён снимок состояния в этом файле. Тесты не перезапускались, потому что изменился только Markdown. Коммит не делался.
- 2026-11-30, п. 1 плана (рекурсивный `cat:`): `SearchAdvanced` использует `EXISTS (WITH RECURSIVE category_tree ... UNION ...)`; `UNION` защищает от циклов `parent_id`. Добавлены 3 теста: потомки категории, регистронезависимость и сохранение обычного поиска, несколько `cat:` как OR. Сборки тестов и приложения Debug/Win64 успешны, тесты **760/760**. README обновлён, generated `.res` откащены.
- 2026-11-30, по явной команде пользователя создан коммит `b719b77` без пуша. В него вошли `Data/Repositories/SnippetRepository.pas`, `Tests/Tests.SearchTags.pas`, `README.md`, `docs/SRE_IMPLEMENTATION_PROGRESS.md`.
- 2026-11-30, п. 2 плана (`-run=<id> -dry-run`): добавлены поля парсера, `ExecuteRunCommand`, чистый сборщик JSON и redaction паролей. В транскрипте есть `kind`, `macro`, `name`, `detail`, `inputType`, `warning`; `targetPolicy` оставлен `unknown`. `OnRecordRun` не вызывается. Сборки Debug/Win64 успешны, тесты **767/767** (+4 parser, +3 JSON). README и HelpText в трёх локалях обновлены. Вручную проверены exit code 3 для `-run=abc -dry-run` и `-run=1` без `-dry-run`.
- 2026-11-30, по разрешению пользователя создан коммит `38f2279 feat: add dry-run JSON preview for snippets` без пуша. Пользователь разрешил коммитить после каждого шага; пуш только по отдельной команде.
- 2026-11-30, JSON-экспорт Security Report: сборки приложения и тестов Debug/Win64 успешны; **769/769** (+2 теста экспорта), ручной GUI-тест не проводился. Создан локальный коммит `f0af32e`, без пуша.
- 2026-11-30, до начала инвентаря сверена исходная схема `V014`; `host:` ещё отсутствовал.
- 2026-11-30, базовый инвентарь `V015`: сборки приложения и тестов Debug/Win64 успешны; **772/772** DUnitX (+3: обновление с `V014`, поиск по привязкам, приоритет запрета и неоднозначность цели). Ручная проверка VCL-диалога и CLI не проводилась.
- 2026-11-30, редактор инвентаря: сборка приложения и пересборка тестов Debug/Win64 успешны. Тестовый EXE завершился с `0xC0000005` без результатов; ручная проверка редактора не выполнялась.
- 2026-11-30, после исправления локализаций и ручной VCL-проверки: сборки приложения и тестов Debug/Win64 успешны, DUnitX **773/773**, без падений и ошибок. Создан локальный коммит `f704585 feat: add host inventory and snippet target rules`, без пуша.
- 2026-11-30, редактор целевых окон: создан локальный коммит `92e2cac feat: complete host target policy editor and preview`, без пуша. HEAD после коммита - `92e2cac`; `origin/main` по-прежнему `f4d4924`.
- 2026-12-01, снимок прогресса приведён к фактическому состоянию: п. 1-2 и базовый п. 4 закоммичены, п. 3 не начат. Сгенерированные `.res` возвращены через `git checkout --`; код не менялся, тесты не перезапускались.
- 2026-12-01, п. 3 плана (deny-политики как код): добавлены `Core/Services/DenyPolicyService.pas`, `Common/Common.TitlePattern.pas`, CLI `-check-deny`/`-title` и Import/Export в `WindowDenyBuilderUI`. Тесты: `Tests/Tests.DenyPolicyService.pas` (+17), `Tests/Tests.TitlePattern.pas` (+7), `Tests/Tests.CmdLine.pas` (+3). Сборки приложения и тестов Debug/Win64 успешны, DUnitX **800/800**, без падений и ошибок. Вручную проверены `-check-deny`: `blocked=true` и `blocked=false` с exit `0`, битый regex с exit `3`, отсутствующий файл с exit `4`; JSON-контракт `ssk-deny-check` корректен. README, HelpText и три локали обновлены. Generated `.res` возвращены через `git checkout --`.
- 2026-12-01, п. 3 закоммичен локально как `cdf6b68 feat: add deny policy as code and check-deny CLI`, без пуша; `origin/main` по-прежнему `f4d4924`. После этого записан этот журнал и обновлён снимок; повторно собраны приложение и тесты, DUnitX **800/800**, generated `.res` возвращены.
- 2026-12-01, п. 5 (audit trail): миграция `V016` (guard-колонки + индексы через раннер, `Resources/Migrations.res` с `SCHEMA_MIGRATION_016`), `RunAuditRepository`/`RunAuditService` (redaction fail-closed, лимиты 4000/512, `error` = текст статуса), `host_id` с `ON DELETE SET NULL` в guard и `000_schema_init.sql`, CLI `-export-audit` (JSON `ssk-audit-export`, фильтры user/from/to/host/status, exit 0/2/3/4, CREATE_NEW), журнал «Запуски» в HistoryForm (футбол версии/аудит, фильтры хост/статус, колонки Date/Host/Mode/Status/Duration), локали `ui-texts-{master,ru,en}.json`. Семантика: один запуск = одна строка (`OnRecordRun` при RunID>0 только вызывает `OnRunRecorded`, легаси-вставка осталась фолбэком без аудита), `trg_runs_ai/ad/au` не менялись, шаги цепочек пишут `chain_id`/`chain_step` через `ChainAuditID/ChainAuditStep` в `TSnippetRunner`; исправлен порядок создания сервисов в `TAppContext.Create` (аудит после `FSecurityScanner`); `BuildMacroContext` больше не возвращается рано с пустым `Executor`. Тесты: `Tests.DbMigrations.RunAudit_OneRowPerRun_StatsViaTrigger` (+1), V015-тест расширен (legacy-строка, secret redaction, `error='blocked'`, фильтр эпох, DELETE host → NULL), `Tests.ConsoleCommands.ExportAudit_ValidatesFiltersAndMissingDatabase` (2 фильтра/нет БД). CLI-смоук в изолированных папках Temp\rufp\audit-cli-* и audit-gui-*: `-newdb` → v16, экспорт пустого JSON exit 0, повторная запись → exit 3; GUI 12 с без падений. Сборки Debug/Win64 приложения и тестов успешны, DUnitX **803/803**, без падений и ошибок. Не проверено: интерактивная печать с живым окном, журнал «Запуски» в работающем GUI, коммит.
- 2026-12-01, п. 5 закоммичен локально как `5c1e1bc feat: add run audit trail and export-audit CLI` (33 файла, +1279/−43) без пуша; `origin/main` после него `bbfc036`.
- 2026-12-01, п. 6 «Chains 2.0»: миграция `V017__chain_steps_v2.sql` (4 guard-колонки `snippet_chain_steps`, `V010` дополнен колонками для свежих БД, `000_schema_init.sql` → `user_version = 17`, `Migrations.rc` + `Resources/Migrations.res` через brcc32). `TChainStepDTO` расширен `TimeoutMs/TargetWindow/ContinueOnError/Vars`; репозиторий читает и пишет их с `COALESCE`; `ChainService.SaveSteps` нормализует (timeout >= 0, trim окна, `NormalizeChainVars`). Переменные: `NormalizeChainVars`/`ResolveChainVars` в `Core.Entities.Chain`; `TMacroEngine.ResolveSingleLine` и value-макрос `{CVAR:ИМЯ}` (пустая переменная → пустая строка, `{CVAR}` без аргумента → fail-closed `tkUnknown`); `TMacroContext.Variables` и `TSnippetRunner.ChainVariables`; `${VAR}` bash остаётся текстом. `TChainRunner.RunSteps`: таймаут шага (0 → 20000, max 600000) в детекторе зависания, target window шага через `FindStepTargetWindow` (подстрока заголовка или класс, только разрешённые окна), continue-on-error с подсчётом FailedSteps и сводкой `SummaryFailedSteps`, `MarkChainStepFailed` закрывает `'unknown'`-строку таймаута как `failed` (`TRunAuditFilter.ChainID/ChainStep` добавлены в сущность и `RunAuditRepository.Query`). Редактор: `edTimeout`, `edTarget`, `memVars`, `chkContinueOnError`, колонка «Опции» (C/T/W/$), сохранение COE при смене выделения; локали master/ru/en. Тесты: `Tests.Chains` +3/расширены 2 (roundtrip новых полей, отрицательный timeout, `NormalizeVars_TrimsAndDropsInvalid`), `Tests.DbMigrations` +`V017_UpgradesChainStepsAndKeepsDefaults`, `RunAudit_OneRowPerRun` + фильтр ChainID/ChainStep и закрытие failed, V015-тест `AppliedCount` 1→2 и `user_version` 16→17; `Tests.MacroEngine` +7 (`{CVAR}` parse/unknown/bad name/resolution/missing → empty, `ResolveSingleLine`, bash `${VAR}`). Промежуточно 4 падения: два неверных ожидания тестов и `AppliedCount`/`ValidateCommands`; исправлены ожидания и `IsValidChainVarName` (запрет имени с цифры) и trim значения в `NormalizeChainVars`. Финал: сборки Debug/Win64 приложения и тестов успешны, DUnitX **814/814**, без падений и ошибок. CLI-смоук Temp\rufp\chains2-smoke: `/migrate` трёх минимальных v16-БД → v17 с дефолтами старых шагов, `/checkdb` ok. Не проверено: живой прогон цепочки с печатью (GUI), коммит.
- 2026-12-01, п. 6 закоммичен как `77c62dc feat: add chain step timeout, target window, continue-on-error and variables` (24 файла) без пуша; `origin/main` остаётся `bbfc036`.
- 2026-12-03, актуализация документации после п. 5-6: README дополнен журналом «Запуски» и `-export-audit` (JSON `ssk-audit-export`, фильтры `-user/-from/-to/-host/-status`, коды 0/2/3/4), `-hosts`, разделом «Хосты и целевые окна», Chains 2.0 (таймаут/окно/COE/переменные), макросом `{CVAR:ИМЯ}`, миграциями V001–V017 и счётчиком тестов 71 группа/814. HelpText в `ui-texts-{master,ru,en}.json` дополнен `-hosts` и `-export-audit`; JSON провалидирован, справка закоммичена `66de62f` и запушена. Сборка приложения и тестов Debug/Win64 успешна, DUnitX **814/814**, generated `.res` возвращены через `git checkout --`.
- 2026-12-03, README и `docs/SRE_IMPLEMENTATION_PROGRESS.md` закоммичены как `e69c49d docs: refresh README and SRE progress for audit and chains 2.0` (2 файла) без пуша; позже справка `66de62f` запушена, `origin/main` = `66de62f`, коммит документации остаётся локальным.
