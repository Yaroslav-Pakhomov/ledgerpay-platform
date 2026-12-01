# Профилирование SQL

LedgerPay предоставляет команду для выполнения `EXPLAIN ANALYZE` с ограниченным набором поддерживаемых запросов.

## Предварительные требования

Используйте базу данных, не относящуюся к production-окружению.

Установите переменную окружения:

```dotenv
PERFORMANCE_TOOLING_ENABLED=true
```

## Команды

```bash
php artisan performance:explain transactions-latest
php artisan performance:explain failed-transactions
php artisan performance:explain ledger-by-account
php artisan performance:explain outbox-pending
php artisan performance:explain inbox-pending
php artisan performance:explain account-summary-read-model
php artisan performance:explain transaction-summary-read-model
```

## Анализ

Фиксируйте следующие показатели:

- Время выполнения (Execution Time)
- Время планирования (Planning Time)
- Количество попаданий в буферный кэш (Buffer Hits)
- Количество чтений блоков (Buffer Reads)
- Метод сортировки (Sort Method)
- Количество просканированных строк
- Количество строк, исключённых фильтром (Rows Removed by Filter)
- Выбор индексов

Не считайте любое последовательное сканирование (Sequential Scan) проблемой производительности.

Сравнивайте планы выполнения запросов на таблицах с реалистичным объёмом данных.

Перед проведением тестов производительности убедитесь, что статистика PostgreSQL актуальна.

## Сравнение с моделью чтения (Read Model)

Сравните исходный запрос с `JOIN` к транзакционным таблицам с эквивалентным запросом к модели чтения (Read Model).

Используйте один и тот же набор данных и одинаковые критерии фильтрации.

Фиксируйте следующие показатели:

- Задержка выполнения запросов p95
- Задержка выполнения запросов p99
- Количество чтений блоков (Buffer Reads)
- Затраты процессорных ресурсов (CPU Cost)
- План выполнения запроса
- Количество возвращённых строк

Улучшения производительности SQL-запросов должны подтверждаться результатами измерений, а не только предположениями, основанными на архитектуре.
