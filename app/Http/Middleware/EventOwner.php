<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class EventOwner
{
    public function handle(Request $request, Closure $next)
    {
        abort_unless((int) $request->route('event')->organizer_id === $request->user()->id, 403, 'unauthorized');

        return $next($request);
    }
}
