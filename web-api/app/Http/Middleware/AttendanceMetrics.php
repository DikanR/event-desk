<?php

namespace App\Http\Middleware;

use App\Models\Event;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;

class AttendanceMetrics
{
    public function handle(Request $request, Closure $next)
    {
        $request->attributes->set('metrics_start', hrtime(true));

        return $next($request);
    }

    public function terminate(Request $request, Response $response): void
    {
        $start = $request->attributes->get('metrics_start');
        if (! $start) {
            return;
        }
        $event = $request->route('event');
        $payload = method_exists($response, 'getData') ? $response->getData(true) : [];
        $method = $request->input('method');
        Log::info('attendance.api', [
            'operation' => $request->route()->getActionMethod(),
            'event_id' => $event instanceof Event ? $event->id : ($payload['event']['id'] ?? null),
            'method' => in_array($method, ['qr', 'manual'], true) ? $method : null,
            'status' => $response->getStatusCode(),
            'outcome' => $payload['outcome'] ?? null,
            'duration_ms' => round((hrtime(true) - $start) / 1e6, 2),
        ]);
    }
}
