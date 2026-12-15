# Правила анализа Laravel

Сначала изучи фактическую структуру проекта и версии зависимостей. Затем проверь применимые компоненты:
- маршруты, middleware и route model binding;
- controllers и Form Requests;
- Policies, Gates и проверки владельца/tenant;
- services, actions и доменные объекты;
- Eloquent models, casts, scopes, observers и relationships;
- DB transactions, locks, indexes и constraints;
- events, listeners, jobs, queues и retry;
- API Resources, validation и обработку исключений;
- внешние интеграции и клиенты провайдеров;
- тесты и фабрики.

Проверяй не только отдельный файл, но и путь выполнения от маршрута до побочного эффекта. Не навязывай стандартную структуру Laravel, если проект использует собственные соглашения. Не запускай команды, изменяющие код или состояние базы данных.
