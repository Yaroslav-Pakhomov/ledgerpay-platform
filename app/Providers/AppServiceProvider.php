<?php

declare(strict_types=1);

namespace App\Providers;

use App\Application\Outbox\Contracts\IKafkaMessageProducer;
use App\Application\Outbox\Services\KafkaMessageProducerService;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\Vite;
use Illuminate\Support\ServiceProvider;

final class AppServiceProvider extends ServiceProvider
{
    /**
     * Регистрация сервисов приложения.
     */
    #[\Override]
    public function register(): void
    {
        // Outbox Kafka transport: final KafkaMessageProducerService → интерфейс для DI и unit-тестов.
        $this->app->bind(IKafkaMessageProducer::class, KafkaMessageProducerService::class);

        if (
            $this->app->environment('local') &&
            class_exists(\Laravel\Telescope\TelescopeServiceProvider::class)
        ) {
            $this->app->register(\Laravel\Telescope\TelescopeServiceProvider::class);
            $this->app->register(TelescopeServiceProvider::class);
        }
    }

    /**
     * Инициализация сервисов приложения.
     */
    public function boot(): void
    {
        Vite::prefetch(concurrency: 3);
        $this->configureRateLimiting();
    }

    /**
     * Настраивает именованные ограничения частоты запросов для API.
     *
     * Лимиты разделяются по пользователю или IP-адресу в зависимости от контекста:
     * - api-global — общий лимит для API;
     * - auth — защита маршрутов аутентификации;
     * - money-movement — более строгие лимиты для финансовых операций;
     * - backoffice-heavy — ограничение ресурсоёмких операций backoffice.
     */
    private function configureRateLimiting(): void
    {
        $perfEnabled = (bool) config('performance.enabled', false);
        $relaxed     = $perfEnabled && (bool) config('performance.relaxed_rate_limits', false);

        // Общий лимит API:
        // авторизованные пользователи ограничиваются по идентификатору пользователя,
        // неавторизованные — по IP-адресу.
        RateLimiter::for('api-global', function (Request $request) use ($relaxed) {
            $userId    = $request->user()?->id;
            $perMinute = $relaxed ? (int) config('performance.rate_limits.api_global_per_minute', 6000) : 120;

            return Limit::perMinute($perMinute)->by($userId ? 'user:' . $userId : 'ip:' . $request->ip());
        });

        // Лимит для аутентификации.
        // Ключ формируется из email и IP, чтобы ограничивать
        // многократные попытки входа для конкретной учётной записи с одного адреса.
        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(10)
            ->by(strtolower((string) $request->input('email')) . '|' . $request->ip()));

        // Лимиты для операций движения денежных средств.
        // Одновременно применяются краткосрочное ограничение в минуту
        // и долгосрочное ограничение в час.
        RateLimiter::for('money-movement', function (Request $request) use ($relaxed) {
            $userId  = $request->user()?->id;
            $key     = $userId ? 'money:user:' . $userId : 'money:ip:' . $request->ip();
            $hourKey = $userId ? 'money-hour:user:' . $userId : 'money-hour:ip:' . $request->ip();

            if ($relaxed) {
                return [
                    Limit::perMinute((int) config('performance.rate_limits.money_movement_per_minute', 600))->by($key),
                    Limit::perHour((int) config('performance.rate_limits.money_movement_per_hour', 50000))->by($hourKey),
                ];
            }

            return [
                // Не более 20 финансовых операций в минуту.
                Limit::perMinute(20)->by($key),

                // Не более 200 финансовых операций в час.
                Limit::perHour(200)->by($hourKey),
            ];
        });

        // Лимит для ресурсоёмких операций backoffice.
        // Ограничение применяется отдельно для каждого авторизованного пользователя.
        RateLimiter::for('backoffice-heavy', fn (Request $request) => Limit::perMinute(30)
            ->by('backoffice:' . $request->user()?->id));
    }
}
