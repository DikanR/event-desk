<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MobileAccess
{
    public function handle(Request $request, Closure $next, ?string $role = null)
    {
        $digest = hash('sha256', $request->bearerToken() ?? '');
        $id = DB::table('access_tokens')->where('digest', $digest)->value('user_id');
        $user = $id ? User::find($id) : null;
        abort_unless($user, 401, 'unauthorized');
        abort_if($role === 'organizer' && ! $user->is_organizer, 403, 'unauthorized');
        $request->setUserResolver(fn () => $user);

        return $next($request);
    }
}
