<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class AccountController extends Controller
{
    public function register(Request $request)
    {
        $data = $request->validate([
            'name' => 'required|string|max:255',
            'email' => 'required|email|max:255|unique:users,email',
            'password' => 'required|string|min:8|max:72',
            'account_type' => 'sometimes|in:attendee,organizer',
        ]);

        return DB::transaction(function () use ($data) {
            $user = User::create(collect($data)->except('account_type')->all());
            $user->is_organizer = ($data['account_type'] ?? 'attendee') === 'organizer';
            $user->save();

            return $this->session($user->refresh(), 201);
        });
    }

    public function login(Request $request)
    {
        $data = $request->validate(['email' => 'required|email', 'password' => 'required|string']);
        $user = User::where('email', $data['email'])->first();
        abort_unless($user && Hash::check($data['password'], $user->password), 401, 'Invalid credentials.');

        return $this->session($user, 200);
    }

    private function session(User $user, int $status)
    {
        $token = Str::random(64);
        DB::table('access_tokens')->insert(['user_id' => $user->id, 'digest' => hash('sha256', $token)]);

        return response()->json(['token' => $token, 'user' => $user->only('id', 'name', 'email', 'is_organizer')], $status);
    }

    public function logout(Request $request)
    {
        DB::table('access_tokens')->where('digest', hash('sha256', $request->bearerToken()))->delete();

        return response()->noContent();
    }
}
