PRAGMA foreign_keys = OFF;
DELETE FROM snippet_chain_steps;
DELETE FROM snippet_chains;
DELETE FROM saved_queries;
DELETE FROM snippet_favorites;
DELETE FROM snippet_runs;
DELETE FROM snippet_stats;
DELETE FROM snippet_tags;
DELETE FROM snippets;
DELETE FROM tags;
DELETE FROM snippet_categories;
DELETE FROM users;
PRAGMA foreign_keys = ON;

-- USERS (workspace-ы)
INSERT INTO users(id, name) VALUES
(1, 'Local User'),
(2, 'Admin'),
(3, 'DevOps'),
(4, 'SRE'),
(5, 'DBA'),
(6, 'Macros Demo');

-- CATEGORIES (изолированные деревья для каждого workspace)
INSERT INTO snippet_categories(id, user_id, name, parent_id) VALUES
-- Local User (1) - DevOps задачи
(1,  1, 'Linux',        NULL),
(2,  1, 'Docker',       NULL),
(3,  1, 'Kubernetes',   NULL),
(4,  1, 'Bash',         1),
(5,  1, 'Networking',   1),
(6,  1, 'Systemd',      1),
(7,  1, 'Cron',         1),
(8,  1, 'Performance',  1),
(9,  1, 'Users',        1),

-- Admin (2) - Администрирование
(10, 2, 'Databases',    NULL),
(11, 2, 'MySQL',        10),
(12, 2, 'PostgreSQL',   10),
(13, 2, 'SQLite',       10),
(14, 2, 'Redis',        10),
(15, 2, 'Networking',   NULL),
(16, 2, 'Nginx',        15),
(17, 2, 'Git',          NULL),

-- DevOps (3) - Инфраструктура
(18, 3, 'Cloud',        NULL),
(19, 3, 'AWS',          18),
(20, 3, 'Terraform',    18),
(21, 3, 'CI/CD',        NULL),
(22, 3, 'Jenkins',      21),
(23, 3, 'Ansible',      NULL),
(24, 3, 'Docker',       NULL),
(25, 3, 'Kubernetes',   NULL),

-- SRE (4) - Мониторинг и безопасность
(26, 4, 'Monitoring',   NULL),
(27, 4, 'Prometheus',   26),
(28, 4, 'Grafana',      26),
(29, 4, 'Logs',         26),
(30, 4, 'Security',     NULL),
(31, 4, 'SSH',          30),
(32, 4, 'Firewall',     30),
(33, 4, 'Cloud',        NULL),
(34, 4, 'AWS',          33),
(35, 4, 'Terraform',    33),

-- DBA (5) - Специализация на БД
(36, 5, 'MySQL',        NULL),
(37, 5, 'PostgreSQL',   NULL),
(38, 5, 'SQLite',       NULL),
(39, 5, 'Redis',        NULL),
(40, 5, 'Storage',      NULL),
(41, 5, 'Backup',       NULL),

-- Macros Demo (6) - единое демо движка макросов
(42, 6, 'Макросы',          NULL),
(43, 6, 'Макросы в работе', NULL),
(44, 6, 'Диагностика',      NULL);

-- TAGS (глобальные)
INSERT INTO tags(id, name) VALUES
(1, 'linux'),       (2, 'bash'),       (3, 'docker'),      (4, 'kubernetes'),
(5, 'mysql'),       (6, 'sqlite'),     (7, 'backup'),      (8, 'network'),
(9, 'monitoring'),  (10, 'security'),  (11, 'systemd'),    (12, 'ansible'),
(13, 'postgres'),   (14, 'redis'),     (15, 'nginx'),      (16, 'firewall'),
(17, 'ssh'),        (18, 'git'),       (19, 'jenkins'),    (20, 'aws'),
(21, 'terraform'),  (22, 'ci-cd'),     (23, 'logs'),       (24, 'cron'),
(25, 'performance'),(26, 'storage'),   (27, 'users'),      (28, 'dns'),
(29, 'ssl'),        (30, 'prometheus'),(31, 'grafana'),    (32, 'alerting'),
(33, 'deploy'),     (34, 'rollback'),  (35, 'scaling'),    (36, 'debug'),
(37, 'cleanup'),    (38, 'automation'),(39, 'config'),     (40, 'troubleshoot'),
(41, 'macros');

-- SNIPPETS (107 записей с явным указанием is_security_ignored)
INSERT INTO snippets(id, user_id, category_id, title, content, comment, is_security_ignored) VALUES
-- Local User (1) - категории 1-9
(1,  1, 4,  'Очистка логов',           'find /var/log -type f -name "*.log" -delete',              'Использовать осторожно! Сначала проверить через find ... -print', 1),
(2,  1, 4,  'Архивация директории',    'tar -czf backup.tar.gz /home',                             'Для инкрементального бэкапа использовать --listed-incremental', 0),
(3,  1, 4,  'Поиск больших файлов',    'find / -xdev -type f -size +100M | xargs -r ls -lh',        '', 0),
(4,  1, 4,  'Подсчёт строк в файлах',  'wc -l /var/log/*.log | sort -n',                            '', 0),
(5,  1, 4,  'Замена текста в файлах',  'sed -i "s/old/new/g" config.yml',                           'Обязательно сделать бэкап перед запуском', 0),
(6,  1, 5,  'Проверка открытых портов','ss -tulpn',                                                 '', 0),
(7,  1, 5,  'Трассировка маршрута',    'traceroute google.com',                                     '', 0),
(8,  1, 5,  'DNS lookup',              'dig +short example.com A',                                  'Для обратного DNS: dig -x IP', 0),
(9,  1, 2,  'Список контейнеров',      'docker ps -a',                                              '', 0),
(10, 1, 2,  'Очистка Docker',          'docker system prune -a',                                    'ВНИМАНИЕ: удаляет ВСЕ неиспользуемые образы, контейнеры и сети!', 1),
(11, 1, 3,  'Перезапуск deployment',   'kubectl rollout restart deployment nginx',                    '', 0),
(12, 1, 3,  'Получение логов pod',     'kubectl logs my-pod --tail=200',                            'Для предыдущего контейнера: --previous', 0),
(13, 1, 6,  'Перезапуск сервиса',      'systemctl restart nginx',                                   '', 0),
(14, 1, 6,  'Просмотр юнитов',         'systemctl list-units --type=service --state=running',       '', 0),
(15, 1, 7,  'Список cron задач',       'crontab -l',                                                'Для другого пользователя: crontab -u user -l', 0),
(16, 1, 8,  'Нагрузка CPU по ядрам',   'mpstat -P ALL 1 5',                                         'Требует пакет sysstat, %idle < 10 = нагрузка', 0),
(17, 1, 8,  'IO статистика',           'iostat -xz 1 5',                                            '%util > 80 = диск перегружен', 0),
(18, 1, 8,  'Топ процессов по памяти', 'ps aux --sort=-%mem | head -15',                            '', 0),
(19, 1, 8,  'Load average детально',   'uptime && cat /proc/loadavg',                               'Три числа: load за 1, 5 и 15 минут', 0),
(20, 1, 9,  'Последние логины',        'last -n 20',                                                'Для неудачных попыток: lastb', 0),

-- Admin (2) - категории 10-17
(21, 2, 11, 'Создание дампа MySQL',    'mysqldump -u root -p db > backup.sql',                      'Для InnoDB обязательно добавить --single-transaction', 0),
(22, 2, 11, 'Процессы MySQL',          'SHOW PROCESSLIST;',                                         '', 0),
(23, 2, 11, 'Размер баз данных',       'SELECT table_schema, ROUND(SUM(data_length+index_length)/1024/1024,2) AS mb FROM information_schema.tables GROUP BY table_schema;', '', 0),
(24, 2, 11, 'Медленные запросы',       'SELECT * FROM mysql.slow_log ORDER BY start_time DESC LIMIT 20;', 'Предварительно включить slow_query_log = ON', 0),
(25, 2, 11, 'Восстановление из дампа', 'mysql -u root -p db < backup.sql',                          '', 0),
(26, 2, 11, 'Создание пользователя',   'CREATE USER "app"@"%" IDENTIFIED BY "pass"; GRANT ALL ON db.* TO "app"@"%";', 'FLUSH PRIVILEGES после создания', 0),
(27, 2, 12, 'Дамп PostgreSQL',         'pg_dump -U postgres mydb > dump.sql',                        'Для сжатия: pg_dump -Fc mydb > dump.dump', 0),
(28, 2, 12, 'Активные соединения',     'SELECT pid, usename, application_name, state FROM pg_stat_activity;', 'state = idle in transaction — потенциальная проблема', 0),
(29, 2, 12, 'Размер таблиц',           'SELECT schemaname, relname, pg_size_pretty(pg_total_relation_size(relid)) FROM pg_catalog.pg_statio_user_tables ORDER BY pg_total_relation_size(relid) DESC;', '', 0),
(30, 2, 12, 'VACUUM ANALYZE',          'VACUUM ANALYZE;',                                           'Обновляет статистику планировщика, выполнять после массовых INSERT/DELETE', 0),
(31, 2, 12, 'Блокировки',              'SELECT * FROM pg_locks WHERE NOT granted;',                 'Показывает ожидающие блокировки — признак contention', 0),
(32, 2, 13, 'Оптимизация SQLite',      'PRAGMA optimize;',                                          'Выполнять периодически, не перед каждым запросом', 0),
(33, 2, 13, 'Проверка целостности',    'PRAGMA integrity_check;',                                   'Возвращает "ok" если БД не повреждена', 0),
(34, 2, 13, 'Размер БД SQLite',        'SELECT page_count * page_size AS size FROM pragma_page_count(), pragma_page_size();', '', 0),
(35, 2, 13, 'WAL режим',               'PRAGMA journal_mode=WAL;',                                  'Улучшает конкурентный доступ, обязателен для многопоточных приложений', 0),
(36, 2, 14, 'Инфо Redis',              'redis-cli INFO memory',                                     '', 0),
(37, 2, 14, 'Все ключи по паттерну',   'redis-cli KEYS "session:*"',                                'НЕ использовать на проде! Использовать SCAN вместо KEYS', 0),
(38, 2, 14, 'Удаление по паттерну',    'redis-cli EVAL "for i,k in ipairs(redis.call(KEYS,ARGV[1])) do redis.call(DEL,k) end return 1" 0 "cache:*"', 'Только для staging/dev', 0),
(39, 2, 14, 'Flush DB',                'redis-cli FLUSHDB',                                         'ТОЛЬКО на staging! На проде = катастрофа', 1),
(40, 2, 16, 'Nginx конфиг',            'nginx -t',                                                  'Проверка синтаксиса конфигурации', 0),
(41, 2, 17, 'История коммитов',        'git log --oneline --graph -20',                             '', 0),
(42, 2, 17, 'Поиск по истории',        'git log -S "password" --all --oneline',                     'Поиск утечек секретов в истории репозитория', 0),
(43, 2, 17, 'Отмена последнего коммита','git reset --soft HEAD~1',                                   '--soft сохраняет изменения в staging, --hard удаляет', 0),

-- DevOps (3) - категории 18-25
(44, 3, 19, 'Список EC2 инстансов',    'aws ec2 describe-instances --query "Reservations[].Instances[].[InstanceId,State.Name]" --output table', '', 0),
(45, 3, 19, 'S3 размер бакета',        'aws s3 ls s3://my-bucket --recursive --summarize --human-readable', 'Для больших бакетов может занять минуты', 0),
(46, 3, 20, 'Terraform plan',          'terraform plan -out=tfplan',                                'ВСЕГДА делать plan перед apply', 0),
(47, 3, 20, 'Terraform apply',         'terraform apply tfplan',                                    '', 0),
(48, 3, 20, 'Terraform state list',    'terraform state list',                                      'Показывает все ресурсы в state-файле', 0),
(49, 3, 22, 'Перезапуск Jenkins job',  'curl -X POST "http://jenkins:8080/job/my-job/build" --user admin:token', 'Token создать в Jenkins → Configure → API Token', 0),
(50, 3, 22, 'Статус сборки',           'curl -s "http://jenkins:8080/job/my-job/lastBuild/api/json" | jq ".result"', 'Возможные значения: SUCCESS, FAILURE, ABORTED, null (in progress)', 0),
(51, 3, 23, 'Ping всех хостов',        'ansible all -m ping',                                       '', 0),
(52, 3, 23, 'Выполнение команды',      'ansible webservers -m shell -a "df -h"',                    'Для ad-hoc команд, не заменяет playbook', 0),
(53, 3, 23, 'Запуск playbook',         'ansible-playbook deploy.yml --limit prod',                  '--limit ограничивает выполнение группой хостов', 0),
(54, 3, 23, 'Проверка синтаксиса',     'ansible-playbook deploy.yml --syntax-check',                'Быстрая проверка без подключения к хостам', 0),
(55, 3, 24, 'Список контейнеров',      'docker ps -a',                                              '', 0),
(56, 3, 24, 'Очистка Docker',          'docker system prune -a',                                    'ВНИМАНИЕ: удаляет ВСЕ неиспользуемые образы!', 1),
(57, 3, 24, 'Логи контейнера',         'docker logs --tail 100 -f my-container',                    'Без -f покажет только последние строки и выйдет', 0),
(58, 3, 25, 'Перезапуск deployment',   'kubectl rollout restart deployment nginx',                  '', 0),
(59, 3, 25, 'Получение логов pod',     'kubectl logs my-pod --tail=200',                            'Для предыдущего контейнера: --previous', 0),
(60, 3, 25, 'Масштабирование',         'kubectl scale deployment nginx --replicas=5',               '', 0),

-- SRE (4) - категории 26-35
(61, 4, 27, 'Проверка targets',        'curl -s http://localhost:9090/api/v1/targets | jq ".data.activeTargets[].labels.instance"', 'health = down означает проблему со сбором метрик', 0),
(62, 4, 27, 'Запрос PromQL',           'curl -s "http://localhost:9090/api/v1/query?query=up" | jq', '', 0),
(63, 4, 28, 'Экспорт дашборда',        'curl -s http://localhost:3000/api/dashboards/uid/abc123 -H "Authorization: Bearer $TOKEN" | jq', 'TOKEN получить в Grafana → API Keys', 0),
(64, 4, 29, 'Поиск ошибок в journald', 'journalctl -p err --since "1 hour ago" --no-pager',         '', 0),
(65, 4, 29, 'Логи по юниту',           'journalctl -u nginx.service --since today --no-pager',      'Для live-слежения добавить -f', 0),
(66, 4, 31, 'Генерация SSH ключа',     'ssh-keygen -t ed25519 -C "admin@server"',                   'ed25519 предпочтительнее RSA', 0),
(67, 4, 31, 'Копирование ключа',       'ssh-copy-id user@remote-host',                              '', 0),
(68, 4, 31, 'Туннель SSH',             'ssh -L 3306:db-host:3306 bastion',                          'Проброс порта БД через bastion-хост', 0),
(69, 4, 32, 'Блокировка IP',           'iptables -A INPUT -s 192.168.1.100 -j DROP',                'Для постоянной блокировки сохранить через iptables-save', 1),
(70, 4, 32, 'Правила iptables',        'iptables -L -n -v --line-numbers',                          '-v показывает счётчики пакетов', 0),
(71, 4, 34, 'Список EC2 инстансов',    'aws ec2 describe-instances --query "Reservations[].Instances[].[InstanceId,State.Name]" --output table', '', 0),
(72, 4, 34, 'S3 размер бакета',        'aws s3 ls s3://my-bucket --recursive --summarize --human-readable', 'Для больших бакетов может занять минуты', 0),
(73, 4, 35, 'Terraform plan',          'terraform plan -out=tfplan',                                'ВСЕГДА делать plan перед apply', 0),
(74, 4, 35, 'Terraform apply',         'terraform apply tfplan',                                    '', 0),
(75, 4, 35, 'Terraform state list',    'terraform state list',                                      'Показывает все ресурсы в state-файле', 0),

-- DBA (5) - категории 36-41
(76, 5, 36, 'Дамп MySQL',              'mysqldump -u root -p db > backup.sql',                      'Для InnoDB обязательно добавить --single-transaction', 0),
(77, 5, 36, 'Процессы MySQL',          'SHOW PROCESSLIST;',                                         '', 0),
(78, 5, 36, 'Размер баз данных',       'SELECT table_schema, ROUND(SUM(data_length+index_length)/1024/1024,2) AS mb FROM information_schema.tables GROUP BY table_schema;', '', 0),
(79, 5, 36, 'Медленные запросы',       'SELECT * FROM mysql.slow_log ORDER BY start_time DESC LIMIT 20;', 'Предварительно включить slow_query_log = ON', 0),
(80, 5, 37, 'Дамп PostgreSQL',         'pg_dump -U postgres mydb > dump.sql',                        'Для сжатия: pg_dump -Fc mydb > dump.dump', 0),
(81, 5, 37, 'Активные соединения',     'SELECT pid, usename, application_name, state FROM pg_stat_activity;', 'state = idle in transaction — потенциальная проблема', 0),
(82, 5, 37, 'Размер таблиц',           'SELECT schemaname, relname, pg_size_pretty(pg_total_relation_size(relid)) FROM pg_catalog.pg_statio_user_tables ORDER BY pg_total_relation_size(relid) DESC;', '', 0),
(83, 5, 38, 'Оптимизация SQLite',      'PRAGMA optimize;',                                          'Выполнять периодически, не перед каждым запросом', 0),
(84, 5, 38, 'Проверка целостности',    'PRAGMA integrity_check;',                                   'Возвращает "ok" если БД не повреждена', 0),

-- Макросы: самодокументация движка (Macros Demo, категория 42)
(85, 6, 42, 'SSH-вход с вводом пароля',
'ssh admin@{INPUT [STRING:host.example.com]Хост}
{SLEEP 1500}
{INPUT [PASSWORD]Пароль}
{ENTER}',
'INPUT [STRING] спрашивает хост, [PASSWORD] скрывает ввод, SLEEP ждёт указанные мс, ENTER жмёт Enter. Пауза нужна, чтобы сервер успел показать приглашение', 0),
(86, 6, 42, 'Очистка Docker с подтверждением',
'{INPUT [CONFIRM]Выполнить очистку Docker?}
docker system prune -af --volumes',
'CONFIRM задаёт вопрос да/нет: при отказе остаток сниппета не выполняется. Так стоит оформлять любые необратимые команды', 1),
(87, 6, 42, 'Выбор окружения',
'kubectl config use-context {INPUT [SELECT:dev|staging|prod]Кластер}
kubectl get nodes',
'SELECT показывает выпадающий список вариантов (разделитель |), по умолчанию выбран первый', 0),
(88, 6, 42, 'Бэкап с меткой времени',
'tar -czf /tmp/backup-{DATETIME:yyyyMMdd-HHmmss}.tar.gz --exclude="*.cache" /home',
'DATETIME вычисляется при каждом запуске, поэтому старые архивы не перезаписываются. Формат строки — как в Delphi FormatDateTime', 0),
(89, 6, 42, 'Паузы, клавиши и очистка ввода',
'{SENDKEY CTRL+L}
{KEYDELAY 30}
sudo systemctl restart {INPUT [STRING:nginx]Сервис}
{SLEEP 800}
systemctl status',
'SENDKEY жмёт сочетания клавиш, KEYDELAY ставит паузу между нажатиями (мс), SLEEP выдерживает паузу перед следующими шагами. Все INPUT спрашиваются в одном диалоге перед запуском', 0),
(90, 6, 42, 'Счётчик сборок',
'docker build -t myapp:{COUNTER:start=100;step=5} .',
'COUNTER увеличивается при каждом запуске: параметры start=, step=, pad= (нули слева), флаги volatile (сброс) и current (текущее без инкремента)', 0),
(91, 6, 42, 'Токен из окружения и буфера',
'curl -s -H "Authorization: Bearer {ENV:GH_TOKEN}" https://api.github.com/user
echo "Из буфера обмена: {CLIPBOARD}"',
'ENV подставляет переменную окружения, CLIPBOARD — текущий буфер обмена. Полезно для токенов, которые не хочется хранить в сниппете', 0),

-- Макросы в работе (Macros Demo, категория 43)
(92, 6, 43, 'Деплой с выбором версии',
'ansible-playbook deploy.yml --extra-vars "version={INPUT [STRING:latest]Версия} env={INPUT [SELECT:dev|staging|prod]Окружение}"',
'Несколько INPUT в одном сниппете собираются в единый диалог параметров перед выполнением', 0),
(93, 6, 43, 'Terraform apply с подтверждением',
'{INPUT [CONFIRM]Применить план к prod?}
terraform apply tfplan',
'CONFIRM защищает от случайного apply; план создаётся заранее через terraform plan -out=tfplan', 0),
(94, 6, 43, 'Логи юнита за сегодня',
'journalctl -u {INPUT [STRING:nginx]Юнит} --since "{DATETIME:yyyy-MM-dd} 00:00:00" --no-pager',
'INPUT и DATETIME в одной строке: юнит спрашивается, дата подставляется автоматически', 0),

-- Макросы в работе (Macros Demo, категория 44)
(95, 6, 44, 'SSH-туннель с вводом порта',
'ssh -L {INPUT [NUMBER:3306]Локальный порт}:db-host:3306 bastion',
'NUMBER проверяет, что введено целое число; нечисловой ввод будет отклонён', 0),
(96, 6, 44, 'Ротация SSH-ключа',
'ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_{DATETIME:yyyyMMdd} -C "{INPUT [STRING:ops@company]Метка}"
ssh-copy-id -i ~/.ssh/id_ed25519_{DATETIME:yyyyMMdd}.pub {INPUT [STRING:root@server]Хост}',
'Оба INPUT спрашиваются в одном диалоге до начала выполнения; дата в имени ключа делает ротацию повторяемой', 0),

-- Макросы: расширенное демо (Macros Demo, категория 42)
(97, 6, 42, 'Сводка сервера',
'{CLEAR_LINE}
echo "=== Сводка от {DATETIME:yyyy-MM-dd HH:nn:ss} ==="
echo "Run-ID: {UUID}"
echo "Сервер: {INPUT [STRING:web-01]Имя сервера}, окружение: {INPUT [SELECT:dev|staging|prod]Окружение}"
uname -a
uptime',
'CLEAR_LINE очищает строку терминала (Ctrl+C, Ctrl+U) перед печатью. DATETIME и UUID вычисляются при каждом запуске. Оба INPUT собираются в одном диалоге до начала печати. Все команды только читают систему', 0),
(98, 6, 42, 'Диск, память и расчёт',
'{INPUT [CONFIRM]Показать диск и память?}
df -h | head -n {INPUT [NUMBER:6]Сколько строк df показать}
echo
free -h
echo
ps aux --sort=-%cpu | head -n 4
echo "scale=2; {INPUT [FLOAT:2.5]Число} * 4" | bc',
'CONFIRM отменяет выполнение при отказе. NUMBER и FLOAT проверяют тип ввода: нечисловое значение диалог не пропустит. Для последней строки нужна утилита bc. Всё только для чтения', 0),
(99, 6, 42, 'Генератор значений',
'echo "Тикет: {INPUT [STRING:TCK]Префикс}-{COUNTER:start=1;step=1;pad=3}"
echo "Временный токен: {RANDOM:12}"
echo "Пользователь Windows: {ENV:USERNAME}"
echo "Буфер обмена: {CLIPBOARD}"',
'RANDOM - криптостойкая строка (1..1024 символа, без похожих символов). COUNTER помнит значение между запусками (start/step/pad/volatile/current). ENV берёт переменную окружения Windows, CLIPBOARD - буфер обмена (скопируйте одну строку)', 0),
(100, 6, 42, 'Печать и клавиши',
'{CLEAR_LINE}
{KEYDELAY 25}
echo "один два три"{SENDKEY HOME}{SLEEP 800}{SENDKEYEX ALT+F}{SLEEP 800}{SENDKEYEX ALT+F}{SLEEP 800}{SENDKEY END}{ENTER}
{SLEEP 600}
{SENDKEYEX CTRL+L}
echo "Клавиши нажаты, состояние системы не изменено"',
'KEYDELAY замедляет печать (25 мс между символами), SLEEP выдерживает паузы. SENDKEY жмёт одиночные клавиши (HOME, END), SENDKEYEX - сочетания (ALT+F - на слово вперёд в bash, CTRL+L - очистка экрана). Смотрите, как курсор бегает по строке до Enter', 0),
(101, 6, 42, 'Дата и время',
'{CLEAR_LINE}
echo "Сейчас: {DATETIME:dd.mm.yyyy HH:nn:ss}"
date -d "{INPUT [DATE]Дата (ГГГГ-ММ-ДД)}" "+%A"
date -d "{INPUT [TIME]Время (ЧЧ:ММ)}" "+%R"
date -d "{INPUT [DATETIME]Дата_время (ГГГГ-ММ-ДД_ЧЧ:ММ)}" "+%s"',
'Три типа ввода с валидацией: DATE, TIME и DATETIME (подчёркивание в значении заменяется на пробел - удобно для терминала). date -d печатает день недели, время и epoch; нужен GNU date (Linux)', 0),
(102, 6, 42, 'HEX и пароль',
'H={INPUT [HEX:FF]Hex без 0x}; echo "0x$H = $((16#$H))"
printf "Символов в пароле: %s\n" "$(printf %s "{INPUT [PASSWORD]Пароль}" | wc -c)"',
'HEX принимает 0-9A-F до 8 цифр (префикс 0x необязателен), bash считает 16#. PASSWORD скрывает ввод в диалоге звёздами; в сам терминал пароль печатается посимвольно, как и любой макрос, поэтому показываем только длину', 0),

-- LOCAL: локальные команды выполняются на компьютере с приложением (категория 42)
(104, 6, 42, 'LOCAL:CMD — несколько строк',
'{LOCAL:CMD|echo user=%USERNAME% & echo host=%COMPUTERNAME%:LOCAL}',
'LOCAL запускает команду локально (cmd.exe) только после подтверждения и вводит в целевое окно только stdout. Без :SINGLE переводы строк сохраняются как Enter, один завершающий перевод строки убирается', 0),
(105, 6, 42, 'LOCAL:CMD:SINGLE — одно значение',
'echo "Локальный пользователь: {LOCAL:CMD:SINGLE|echo %USERNAME%:LOCAL}"',
'SINGLE требует ровно одну строку вывода: лишние переносы прерывают вставку. Удобно подставлять локальное значение прямо в команду. Внутри LOCAL-команды макросы не разбираются', 0),
(106, 6, 42, 'LOCAL:PS — несколько строк',
'{LOCAL:PS|Get-Date -Format yyyy-MM-dd; (Get-Item Env:USERNAME).Value:LOCAL}',
'PS использует Windows PowerShell. Две строки вывода будут введены в целевое окно как две строки с Enter; если нужен вывод в одну строку, используй SINGLE', 0),
(107, 6, 42, 'LOCAL:PS:SINGLE — дата одной строкой',
'echo "Локальная дата: {LOCAL:PS:SINGLE|Get-Date -Format yyyy-MM-dd:LOCAL}"',
'Проверка на одну строку после удаления завершающего перевода. Таймаут локальной команды 30 секунд, лимит вывода 64 КиБ; stderr в терминал не попадает', 0),

-- Диагностика: длинный скрипт для проверки медленной печати и автодополнения (категория 44)
(103, 6, 44, 'Safe System Diagnostics Script',
'#!/bin/bash
# ==============================================================================
# Safe System Diagnostics Script
# Purpose: Read-only system check for snippet auto-complete testing.
# Date: 2026-11-02
# ==============================================================================
#
# Define checks as a simple space-separated string (no arrays with {})
CHECKS="uptime memory disk network environment"
#
# Function to print formatted headers
print_header() {
    local title=$1
    echo "========================================================"
    echo "  $title"
    echo "========================================================"
}

print_header "SYSTEM DIAGNOSTICS STARTED"
echo "Timestamp: $(date ''+%Y-%m-%d %H:%M:%S %Z'')"
echo "Hostname:  $(hostname)"
echo "Kernel:    $(uname -srm)"
echo ""

# Loop through the checks using word splitting
for check in $CHECKS; do
    case "$check" in
        uptime)
            print_header "1. SYSTEM UPTIME & LOAD"
            uptime -p 2>/dev/null || uptime
            echo ""
            ;;
        memory)
            print_header "2. MEMORY STATISTICS"
            free -h
            echo ""
            ;;
        disk)
            print_header "3. DISK USAGE (Excluding virtual FS)"
            df -h -x tmpfs -x devtmpfs -x squashfs -x overlay 2>/dev/null || df -h
            echo ""
            ;;
        network)
            print_header "4. NETWORK INTERFACES"
            if command -v ip > /dev/null 2>&1; then
                ip -br addr show
            else
                echo "ip command not found, falling back to ifconfig."
                ifconfig 2>/dev/null | grep -E ''^[a-z]|inet ''
            fi
            echo ""
            ;;
        environment)
            print_header "5. USER ENVIRONMENT"
            echo "User:      $(whoami)"
            echo "Shell:     $SHELL"
            echo "Terminal:  $TERM"
            echo "Home Dir:  $HOME"
            echo ""
            ;;
        *)
            echo "Unknown check: $check"
            ;;
    esac
done

print_header "DIAGNOSTICS COMPLETED SUCCESSFULLY"
echo "No system files or configurations were modified."
echo "Have a great day and happy coding!"
echo "========================================================"',
'Только чтение: uptime, free, df, ip/ifconfig, окружение. Много строк и вложенные кавычки - тест долгой печати, подсветки и автодополнения bash', 0);

-- SNIPPET_TAGS
INSERT INTO snippet_tags(snippet_id, tag_id) VALUES
(1,1),(1,2),(1,37),(2,1),(2,2),(2,7),(3,1),(3,2),(3,26),(4,1),(4,2),(4,23),
(5,1),(5,2),(5,39),(6,1),(6,8),(6,40),(7,1),(7,8),(7,40),(8,1),(8,8),(8,28),
(9,3),(9,36),(10,3),(10,37),(11,4),(11,33),(12,4),(12,23),(13,11),(13,1),(14,11),(14,1),
(15,24),(15,1),(16,25),(16,1),(17,25),(17,1),(18,25),(18,1),(19,25),(19,1),(20,27),(20,10),
(21,5),(21,7),(22,5),(22,40),(23,5),(23,25),(24,5),(24,25),(24,40),(25,5),(25,7),(26,5),(26,27),
(27,13),(27,7),(28,13),(28,40),(29,13),(29,25),(30,13),(30,25),(31,13),(31,36),(32,6),(32,25),
(33,6),(33,40),(34,6),(34,25),(35,6),(35,39),(36,14),(36,25),(37,14),(37,36),(38,14),(38,37),
(39,14),(39,37),(40,15),(40,8),(41,18),(41,22),(42,18),(42,10),(42,40),(43,18),(43,34),
(44,20),(44,36),(45,20),(45,26),(46,21),(46,33),(47,21),(47,33),(48,21),(48,36),
(49,19),(49,22),(49,33),(50,19),(50,22),(51,12),(51,38),(52,12),(52,38),(53,12),(53,33),(53,38),
(54,12),(54,36),(55,3),(55,36),(56,3),(56,37),(57,3),(57,23),(58,4),(58,33),(59,4),(59,23),
(60,4),(60,35),(61,30),(61,9),(62,30),(62,9),(63,31),(63,9),(64,23),(64,9),(64,40),
(65,23),(65,9),(66,17),(66,10),(67,17),(67,10),(68,17),(68,10),(68,8),(69,16),(69,10),
(70,16),(70,10),(71,20),(71,36),(72,20),(72,26),(73,21),(73,33),(74,21),(74,33),(75,21),(75,36),
(76,5),(76,7),(77,5),(77,40),(78,5),(78,25),(79,5),(79,25),(79,40),(80,13),(80,7),
(81,13),(81,40),(82,13),(82,25),(83,6),(83,25),(84,6),(84,40),
(85,17),(85,41),(85,38),(86,3),(86,37),(86,10),(87,4),(87,41),
(88,7),(88,41),(89,11),(89,38),(89,41),(90,3),(90,38),(90,41),(91,38),(91,41),
(92,12),(92,33),(92,41),(93,21),(93,33),(93,41),(94,23),(94,41),
(95,17),(95,8),(95,41),(96,17),(96,10),(96,41),
(97,1),(97,41),(98,1),(98,41),(99,38),(99,41),(100,38),(100,41),
(101,1),(101,41),(102,1),(102,41),(103,1),(103,2),(103,40),
(104,38),(104,41),(105,38),(105,41),(106,38),(106,41),(107,38),(107,41);

-- FAVORITES (избранное: порядок для горячих слотов 1..0)
INSERT INTO snippet_favorites(user_id, snippet_id, sort_order) VALUES
(1,13,0),(1,9,1),(1,12,2),(1,6,3),
(2,21,0),(2,30,1),(2,40,2),
(3,46,0),(3,47,1),(3,53,2),
(4,61,0),(4,68,1),(4,66,2),
(5,81,0),(5,79,1),(5,83,2),
(6,85,0),(6,87,1),(6,97,2),(6,92,3),(6,103,4),(6,104,5);

-- CHAINS (цепочки сниппетов: имя уникально в рамках workspace)
INSERT INTO snippet_chains(id, user_id, name, auto_enter) VALUES
(1, 1, 'Утренняя проверка сервера', 0),
(2, 1, 'Диагностика сети', 0),
(3, 2, 'Проверка здоровья MySQL', 0),
(4, 3, 'Деплой с проверкой', 1),
(5, 4, 'Разбор инцидента', 0),
(6, 5, 'Обслуживание БД', 0),
(7, 6, 'Тур по макросам', 1),
(8, 6, 'Диагностика Linux', 0);

INSERT INTO snippet_chain_steps(chain_id, position, snippet_id, pause_ms) VALUES
(1,1,19,500),(1,2,6,0),(1,3,16,0),(1,4,18,0),(1,5,9,500),
(2,1,6,0),(2,2,7,0),(2,3,8,500),
(3,1,22,0),(3,2,24,500),(3,3,23,500),
(4,1,54,0),(4,2,53,1000),(4,3,58,500),(4,4,59,500),
(5,1,64,0),(5,2,61,500),(5,3,62,500),(5,4,65,500),
(6,1,76,0),(6,2,83,500),(6,3,84,500),
(7,1,85,800),(7,2,87,500),(7,3,88,500),(7,4,90,0),
(8,1,103,500),(8,2,98,500),(8,3,101,0);

-- SAVED QUERIES (умные папки: запросы в синтаксисе панели поиска)
INSERT INTO saved_queries(id, user_id, name, query_text) VALUES
(1, 1, 'Осторожные команды',            'tag:cleanup OR tag:rollback'),
(2, 1, 'Недавние Linux-команды',        'tag:linux tag:bash -docker'),
(3, 2, 'Дампы и бэкапы',                'tag:backup'),
(4, 3, 'Всё по Kubernetes',             'cat:kubernetes'),
(5, 4, 'Мониторинг и логи',             'tag:monitoring OR tag:logs'),
(6, 6, 'Все макросы',                   'tag:macros'),
(7, 6, 'Ввод и валидация',              'tag:macros "INPUT"'),
(8, 6, 'Автоматизация и клавиши',       'tag:macros tag:automation'),
(9, 6, 'Локальные макросы',             'tag:macros "LOCAL"');

-- RUN HISTORY
INSERT INTO snippet_runs(snippet_id, run_at, executed_by_user_id) VALUES
(1,  strftime('%s','now')-86400*30, 1),(1,  strftime('%s','now')-86400*15, 1),(1,  strftime('%s','now')-86400*7,  1),(1,  strftime('%s','now')-3600,     2),
(2,  strftime('%s','now')-86400*20, 1),(2,  strftime('%s','now')-86400*3,  1),(2,  strftime('%s','now')-86400*1,  1),
(3,  strftime('%s','now')-86400*10, 1),(3,  strftime('%s','now')-86400*2,  1),
(4,  strftime('%s','now')-86400*5,  1),
(5,  strftime('%s','now')-86400*8,  2),(5,  strftime('%s','now')-86400*1,  2),
(6,  strftime('%s','now')-86400*12, 2),(6,  strftime('%s','now')-86400*4,  2),
(7,  strftime('%s','now')-86400*6,  3),(7,  strftime('%s','now')-86400*2,  3),
(8,  strftime('%s','now')-86400*3,  4),
(9,  strftime('%s','now')-86400*14, 1),(9,  strftime('%s','now')-86400*2,  1),(9,  strftime('%s','now')-7200,     1),
(10, strftime('%s','now')-86400*9,  1),(11, strftime('%s','now')-86400*7,  1),(11, strftime('%s','now')-86400*1,  4),
(12, strftime('%s','now')-86400*4,  2),(13, strftime('%s','now')-86400*6,  3),(13, strftime('%s','now')-86400*1,  3),
(14, strftime('%s','now')-86400*3,  4),(15, strftime('%s','now')-86400*25, 2),(15, strftime('%s','now')-86400*1,  2),
(16, strftime('%s','now')-86400*18, 2),(16, strftime('%s','now')-3000,     2),(17, strftime('%s','now')-86400*5,  2),
(17, strftime('%s','now')-86400*1,  2),(18, strftime('%s','now')-86400*8,  3),(19, strftime('%s','now')-86400*3,  2),
(19, strftime('%s','now')-86400*1,  2),(20, strftime('%s','now')-86400*10, 4),(21, strftime('%s','now')-86400*2,  5),
(22, strftime('%s','now')-86400*20, 1),(22, strftime('%s','now')-6000,     1),(22, strftime('%s','now')-5000,     1),
(22, strftime('%s','now')-4000,     1),(22, strftime('%s','now')-3000,     1),(23, strftime('%s','now')-86400*12, 1),
(23, strftime('%s','now')-2500,     3),(24, strftime('%s','now')-86400*7,  4),(24, strftime('%s','now')-86400*2,  4),
(25, strftime('%s','now')-86400*4,  3),(25, strftime('%s','now')-86400*1,  4),(26, strftime('%s','now')-86400*6,  3),
(27, strftime('%s','now')-86400*3,  4),(28, strftime('%s','now')-86400*5,  4),(28, strftime('%s','now')-86400*1,  4),
(29, strftime('%s','now')-86400*2,  4),(30, strftime('%s','now')-86400*28, 1),(30, strftime('%s','now')-86400*10, 1),
(30, strftime('%s','now')-86400*5,  1),(30, strftime('%s','now')-86400*1,  5),(31, strftime('%s','now')-86400*8,  5),
(31, strftime('%s','now')-86400*2,  5),(32, strftime('%s','now')-86400*6,  5),(33, strftime('%s','now')-86400*4,  5),
(33, strftime('%s','now')-86400*1,  5),(34, strftime('%s','now')-86400*3,  5),(35, strftime('%s','now')-86400*9,  5),
(36, strftime('%s','now')-86400*15, 1),(36, strftime('%s','now')-1800,     1),(37, strftime('%s','now')-86400*7,  1),
(38, strftime('%s','now')-86400*3,  5),(39, strftime('%s','now')-86400*5,  5),(40, strftime('%s','now')-86400*20, 5),
(40, strftime('%s','now')-86400*5,  5),(41, strftime('%s','now')-86400*3,  5),(41, strftime('%s','now')-86400*1,  5),
(42, strftime('%s','now')-86400*8,  5),(43, strftime('%s','now')-86400*4,  5),(44, strftime('%s','now')-86400*2,  5),
(45, strftime('%s','now')-86400*6,  5),(45, strftime('%s','now')-86400*1,  5),(46, strftime('%s','now')-86400*3,  5),
(49, strftime('%s','now')-86400*25, 1),(49, strftime('%s','now')-86400*10, 1),(49, strftime('%s','now')-1200,     3),
(50, strftime('%s','now')-86400*12, 1),(50, strftime('%s','now')-86400*3,  4),(51, strftime('%s','now')-86400*5,  4),
(51, strftime('%s','now')-86400*1,  4),(52, strftime('%s','now')-86400*3,  4),(54, strftime('%s','now')-86400*7,  4),
(54, strftime('%s','now')-86400*2,  4),(55, strftime('%s','now')-86400*4,  4),(56, strftime('%s','now')-86400*15, 3),
(56, strftime('%s','now')-86400*5,  3),(57, strftime('%s','now')-86400*8,  3),(58, strftime('%s','now')-86400*10, 3),
(59, strftime('%s','now')-86400*3,  3),(60, strftime('%s','now')-86400*20, 3),(61, strftime('%s','now')-86400*6,  3),
(62, strftime('%s','now')-86400*4,  3),(63, strftime('%s','now')-86400*12, 2),(64, strftime('%s','now')-86400*5,  2),
(66, strftime('%s','now')-86400*8,  2),(66, strftime('%s','now')-86400*2,  2),(68, strftime('%s','now')-86400*6,  4),
(69, strftime('%s','now')-86400*3,  4),(70, strftime('%s','now')-86400*10, 4),(70, strftime('%s','now')-86400*2,  4),
(71, strftime('%s','now')-86400*1,  4),(73, strftime('%s','now')-86400*15, 3),(73, strftime('%s','now')-86400*5,  3),
(74, strftime('%s','now')-86400*8,  3),(75, strftime('%s','now')-86400*3,  3),(75, strftime('%s','now')-86400*1,  3),
(76, strftime('%s','now')-86400*6,  3),(77, strftime('%s','now')-86400*18, 2),(77, strftime('%s','now')-1000,     2),
(77, strftime('%s','now')-500,       2),(77, strftime('%s','now')-100,       2),(78, strftime('%s','now')-86400*7,  1),
(79, strftime('%s','now')-86400*10, 1),(80, strftime('%s','now')-86400*5,  3),(81, strftime('%s','now')-86400*3,  4),
(82, strftime('%s','now')-86400*2,  4),(83, strftime('%s','now')-86400*1,  4),(84, strftime('%s','now')-86400*4,  4),
(85, strftime('%s','now')-86400*2,  6),(86, strftime('%s','now')-86400*6,  6),(87, strftime('%s','now')-86400*1,  6),
(88, strftime('%s','now')-86400*3,  6),(89, strftime('%s','now')-86400*4,  6),(90, strftime('%s','now')-86400*2,  6),
(91, strftime('%s','now')-86400*5,  6),(92, strftime('%s','now')-86400*1,  6),(93, strftime('%s','now')-86400*2,  6),
(94, strftime('%s','now')-86400*3,  6),(95, strftime('%s','now')-86400*4,  6),(96, strftime('%s','now')-86400*9,  6),
(97, strftime('%s','now')-86400*2,  6),(98, strftime('%s','now')-86400*5,  6),(99, strftime('%s','now')-86400*1,  6),
(100, strftime('%s','now')-86400*4, 6),(101, strftime('%s','now')-86400*7, 6),(102, strftime('%s','now')-86400*3, 6),
(103, strftime('%s','now')-86400*1, 6),(103, strftime('%s','now')-7200,     6),
(104, strftime('%s','now')-1800,     6),(105, strftime('%s','now')-7200,     6),
(106, strftime('%s','now')-10800,    6),(107, strftime('%s','now')-14400,    6);