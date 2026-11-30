# SRE/CLI features - прогресс реализации

> **ПРОЧТИ ЭТОТ ФАЙЛ ПЕРВЫМ после сжатия контекста.** Он единственный источник правды.
> Оригинальный список идей лежит в `C:\Users\toizy\AppData\Local\Temp\opencode\sre-feature-ideas.md`.
> В конце КАЖДОГО этапа обнови разделы "Текущее состояние" и "Следующий шаг", затем только завершай ответ.
> Не рассчитывай на память чата: после сжатия её не будет.

## Цель

Сделать из SSHSnippetsKeeper удобный инструмент для SRE в части диагностики, безопасности и поиска, без превращения его в SSH-клиент.

## Согласованный объём (2026-11-29)

**В работу:**
1. `ssk doctor` - диагностика установки с понятными exit code.
2. Security Report 2.0 в урезанном виде: новые паттерны, JSON, severity только если дёшево. Без SARIF.
3. LOCAL 2.0 без Esc: настраиваемые `TimeoutMs`/`MaxOutputBytes`, stderr, однострочный режим, JSON-режим. Дефолты обратно совместимые.
4. Поиск `last_run:` и `exec_count>`/`>=` поверх `snippet_stats`. Без `result:`.
5. Консольные `-search`, `-list`, `-export` с JSON-выводом.
6. Ленивый кэш подсказок в `UI/ViewModels/SnippetViewData.pas` - только если после просмотра кода риск минимален.

**Явно исключено:** Offline AI, инвентарь хостов, audit trail, deny-политики как код, цепочки 2.0, профили rsync, Git-синхронизация, секреты из Vault/KMS, SSH-клиент, кроссплатформенность, публичный plugin API.

## Правила работы

- Коммиты и пуш только по явной команде пользователя. Сейчас **не коммитить**.
- После каждого изменённого файла: собрать тесты, прогнать тесты, записать результат в "Журнал проверок".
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

- Без SARIF: формат экспорта отчёта безопасности остаётся JSON.
- Без Esc-отмены LOCAL: это требует связки потоков и UI, делается отдельно.
- `result:` в языке запросов не добавлять: программа не знает результат удалённой команды.
- Новые поля настроек, если понадобятся, добавлять с дефолтами в `SanitizeSettings`, чтобы старый `settings.json` не ломался.
- Чувствительные данные в логах не печатать.
- Severity в Security Report не добавлять: сам по себе дешёвый, но требует сквозной цепочки `pattern -> range -> finding -> UI`, а текущему JSON-потребителю он не нужен.
- Ленивый hint-кэш не делать: `TMainForm.lvSnippetsInfoTip` уже работает с загруженной в память моделью, кэш потребовал бы ID-only `Item.Data` и инвалидации на 5 путях изменения списка.
- Kubeconfig-паттерн добавлен до `ExplicitPasswordKey`, иначе причина находки была бы общей.
- LOCAL-опции передавать через `TMacroContext`, не через токены: кэш токенов использует только исходный текст как ключ.

## Чек-лист

| # | Задача | Статус | Примечание |
|---|---|---|---|
| 0 | Механизм сохранения прогресса | в работе | этот файл + указатель в sre-feature-ideas.md |
| 1 | Изучение точек расширения | готово | все 4 агента вернулись, точки расширения зафиксированы ниже |
| 2 | `ssk doctor` | готово | parser, dispatch, 6 проверок, JSON, exit codes 0/1/3/4/5, 7 новых тестов |
| 3 | Security Report 2.0 (паттерны) | готово | 5 паттернов, 3 локали, 8 новых тестов, severity пропущен |
| 4 | LOCAL 2.0 | готово | таймаут/лимит через TMacroContext, режимы stdout/stderr/json, левый список разделов в Настройках, дефолты в шаблоне, 8 новых тестов |
| 5 | Поиск last_run/exec_count | готово | last_run: + exec_count с 5 операторами, LEFT JOIN + COALESCE, 7 новых тестов |
| 6 | CLI -search/-list/-export JSON | готово | -list/-search в stdout, -export в файл, -fts/-limit/-user, 3 новых теста |
| 7 | Ленивый hint-кэш | пропущено | риск инвалидации выше выгоды |
| 8 | Документация и справка | готово | README: LOCAL 2.0, поиск, CLI, левая навигация; HelpText и новые ключи в трёх локалях |
| 9 | Финальные сборка и тесты | готово | сборки успешны, тесты 757/757; .res откащены |

## Точки расширения по результатам исследований

- CLI: `TCmdLineParams` (`Common/Common.CmdLine.pas:6-29,48-131`), dispatch в `SSHSnippetsKeeper.dpr:264-281` и `Data/Data.Database.Migrations.pas:1074-1095`. `ConsoleWrite` на `:672-689`; exit codes 0/2/3/4/5 на `:165-170`. Барьер `doctor` сейчас не парсится: не-ключи игнорируются.
- LOCAL: `CaptureLocalStdout` (`Common/Common.Helpers.pas:704-890`) с константами на `:707-708`; `TLocalAction.Execute` (`MacroEngine/MacroActions.pas:63-112`); опции класть в `TMacroContext` (`MacroEngine/MacroInputTypes.pas:43-71`), дефолты в `SanitizeSettings` (`Common/Common.Settings.pas:791-987`). Строгий дефолт: stderr по-прежнему игнорируется.
- Query: `TStructuredQuery` (`Common/Common.QueryLanguage.pas:22-41`), `KnownPrefixes` `:54-56`, date branch `:334-369`; `SearchAdvanced` (`Data/Repositories/SnippetRepository.pas:888-1140`) уже умеет джойнить `snippet_stats`. Эпоха в **секундах**. Обязательно `LEFT JOIN` + `COALESCE(st.exec_count,0)`.
- Hint-кэш: пропущен, см. решения.

## Текущее состояние

- Ветка `main`, коммит `031965e` запушен. Коммитов по этой задаче **нет**, правки лежат в рабочем дереве.
- Изменено: `Common/Common.CmdLine.pas`, `Common/Common.Helpers.pas`, `Common/Common.QueryLanguage.pas`, `Common/Common.Settings.pas`, `Core/Core.Interfaces.Settings.pas`, `Core/Services/SecurityScanner.pas`, `Data/Repositories/SnippetRepository.pas`, `Data/Data.Database.Migrations.pas`, `MacroEngine/MacroActions.pas`, `MacroEngine/MacroInputTypes.pas`, `UI/Controllers/SnippetRunner.pas`, `UI/Forms/SettingsFormUI.pas`, `UI/Forms/SettingsFormUI.dfm`, `Assets/ExeData/settings.template.json`, `SSHSnippetsKeeper.dpr`, `README.md`, три файла локализации, `Tests/Tests.CmdLine.pas`, `Tests/Tests.ConsoleCommands.pas` (новый), `Tests/Tests.Helpers.pas`, `Tests/Tests.JsonSerializer.pas`, `Tests/Tests.MacroInputTypes.pas`, `Tests/Tests.QueryLanguage.pas`, `Tests/Tests.SearchTags.pas`, `Tests/Tests.SecurityReport.pas`, `Tests/Tests.Settings.pas`, `Tests/SSHSnippetsKeeperTests.dpr`, этот файл прогресса. CLI-команды и справка добавлены в `CmdLine.HelpText` всех трёх локалей.
- Untracked без изменений: `.kilo/`, `.rufp/`, `Assets/ExeData/snippets-db-key-2026-11-22_16-16-13.json`.
- Generated `.res` после сборки возвращены через `git checkout --`.
- Тесты: **757/757**, сборки тестов и приложения Debug/Win64 успешны. Добавлены тесты загрузки DFM `SettingsForm`, переходов по разделам без правок, сохранения «грязного» состояния после правки и реального `ExecuteModal`.
- `doctor` проверен вручную: текстовый и JSON вывод, exit code 4 для отсутствующего `-db` файла.

## Следующий шаг

1. Работа по согласованному объёму завершена. Дальше только по явной команде пользователя (коммит/пуш не делались).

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
