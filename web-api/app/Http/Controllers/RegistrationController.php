<?php

namespace App\Http\Controllers;

use App\Models\Event;
use App\Models\Registration;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class RegistrationController extends Controller
{
    public function store(Request $request, Event $event)
    {
        return DB::transaction(function () use ($request, $event) {
            $event = Event::lockForUpdate()->findOrFail($event->id);
            abort_unless($event->published_at, 404);
            $existing = $event->registrations()->where('user_id', $request->user()->id)->first();
            if ($existing) {
                return response()->json($existing->pass());
            }
            abort_if(now()->gte($event->registration_deadline) || now()->gte($event->starts_at), 409, 'registration_closed');
            abort_if($event->registrations()->count() >= $event->capacity, 409, 'event_full');

            $pass = Str::random(48);
            $registration = new Registration;
            $registration->user_id = $request->user()->id;
            $registration->booking_reference = strtoupper(bin2hex(random_bytes(8)));
            $registration->pass_digest = hash('sha256', $pass);
            $registration->encrypted_pass = Crypt::encryptString($pass);
            $registration->registered_at = now()->toDateTimeString();
            $event->registrations()->save($registration);

            return response()->json($registration->pass(), 201);
        }, 3);
    }

    public function index(Request $request)
    {
        return Registration::with('event')->where('user_id', $request->user()->id)->latest('id')
            ->paginate(25)->through(fn ($registration) => $registration->pass());
    }

    public function show(Request $request, int $registration)
    {
        return Registration::with('event')->where('user_id', $request->user()->id)->findOrFail($registration)->pass();
    }
}
