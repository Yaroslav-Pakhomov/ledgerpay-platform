up:
	./vendor/bin/sail up -d

up-observability:
	./vendor/bin/sail --profile observability up -d

down:
	./vendor/bin/sail down

migrate:
	./vendor/bin/sail artisan migrate

fresh:
	./vendor/bin/sail artisan migrate:fresh --seed

test:
	./vendor/bin/sail artisan test

worker:
	./vendor/bin/sail artisan horizon

schedule:
	./vendor/bin/sail artisan schedule:work

kafka-up:
	./vendor/bin/sail up -d redpanda redpanda-console

kafka-topic:
	./vendor/bin/sail exec redpanda rpk topic create ledgerpay.domain-events || true

kafka-consume:
	./vendor/bin/sail exec redpanda rpk topic consume ledgerpay.domain-events -f

kafka-demo:
	./vendor/bin/sail artisan kafka:consume-demo

kafka-console:
	@echo "Redpanda Console: http://localhost:8081"

dev:
	./vendor/bin/sail npm run dev

vite: dev

build:
	./vendor/bin/sail npm run build

docs:
	@echo "Swagger UI: http://localhost/api/docs"

clear-cache:
	./vendor/bin/sail artisan optimize:clear

pint:
	./vendor/bin/sail pint

pint-test:
	./vendor/bin/sail pint --test

stan:
	./vendor/bin/sail php vendor/bin/phpstan analyse --memory-limit=1G

rector:
	./vendor/bin/sail php vendor/bin/rector process

rector-test:
	./vendor/bin/sail php vendor/bin/rector process --dry-run

horizon:
	./vendor/bin/sail artisan horizon

horizon-status:
	./vendor/bin/sail artisan horizon:status

horizon-terminate:
	./vendor/bin/sail artisan horizon:terminate

.PHONY: perf-smoke perf-read perf-money perf-hot perf-explain

K6 = docker compose --profile performance run --rm k6 run

k6-v:
	docker compose --profile performance run --rm k6 version

perf-smoke:
	$(K6) /app/load-tests/k6/smoke.js

perf-read:
	$(K6) /app/load-tests/k6/api-read.js

perf-money:
	$(K6) /app/load-tests/k6/money-movement.js

perf-hot:
	$(K6) /app/load-tests/k6/hot-account.js

perf-explain:
	./vendor/bin/sail artisan performance:explain transactions-latest

quality: pint-test stan rector-test

ci: quality test build

fix-perms:
	./vendor/bin/sail exec -u root laravel.test bash -c "chown -R sail:sail storage bootstrap/cache && chmod -R ug+rwx storage/framework/cache/rector"
