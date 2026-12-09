<?php

namespace App\Http\Controllers;

use App\Models\Event;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class AttendanceController extends Controller
{
    private function rows(Event $event)
    {
        return DB::table('registrations as r')->where('r.event_id', $event->id)
            ->join('users as u', 'u.id', '=', 'r.user_id')
            ->leftJoin('check_ins as c', 'c.registration_id', '=', 'r.id');
    }

    public function roster(Request $request, Event $event)
    {
        $data = $request->validate(['search' => 'string|max:255']);
        $rows = $this->rows($event);
        if (isset($data['search'])) {
            $rows->where(fn ($q) => $q->whereLike('u.name', '%'.$data['search'].'%')->orWhere('r.booking_reference', $data['search']));
        }

        return $rows->orderBy('u.name')->orderBy('r.id')->paginate(25, ['r.id', 'r.booking_reference', 'u.name', 'u.email', 'c.admitted_at', 'c.method'])
            ->withQueryString()->through(function ($row) {
                [$local, $domain] = explode('@', $row->email, 2);
                $row->masked_email = Str::substr($local, 0, 1).'***@'.$domain;
                unset($row->email);
                if ($row->admitted_at) {
                    $row->admitted_at = str_replace(' ', 'T', $row->admitted_at).'Z';
                }

                return $row;
            });
    }

    public function summary(Event $event)
    {
        $counts = $this->rows($event)->selectRaw('COUNT(*) as registered, COUNT(c.id) as checked_in')->first();

        return ['registered' => (int) $counts->registered, 'checked_in' => (int) $counts->checked_in,
            'yet_to_arrive' => $counts->registered - $counts->checked_in,
            'turnout' => $counts->registered ? $counts->checked_in / $counts->registered : null];
    }

    public function checkIn(Request $request, Event $event)
    {
        $data = $request->validate(['method' => 'required|in:qr,manual', 'qr_payload' => 'required_if:method,qr|string|max:256',
            'registration_id' => 'required_if:method,manual|integer|min:1']);
        $method = $data['method'];

        return DB::transaction(function () use ($event, $data, $method, $request) {
            $bookings = $event->registrations();
            if ($method === 'qr') {
                $bookings->where('pass_digest', hash('sha256', $data['qr_payload']));
            } else {
                $bookings->whereKey($data['registration_id']);
            }
            $booking = $bookings->lockForUpdate()->first();
            if (! $booking) {
                return response()->json(['outcome' => 'invalid_for_event'], 404);
            }
            $entry = DB::table('check_ins')->where('registration_id', $booking->id)->first();
            $time = now('UTC');
            if ($entry) {
                $outcome = 'already_admitted';
            } else {
                if ($time->lt($event->check_in_opens_at) || $time->gte($event->check_in_closes_at)) {
                    return response()->json(['outcome' => 'window_closed'], 409);
                }
                $entry = (object) ['registration_id' => $booking->id, 'organizer_id' => $request->user()->id,
                    'admitted_at' => $time->toDateTimeString(), 'method' => $method];
                DB::table('check_ins')->insert((array) $entry);
                $outcome = 'accepted';
            }

            return response()->json(['outcome' => $outcome, 'name' => DB::table('users')->where('id', $booking->user_id)->value('name'),
                'admitted_at' => str_replace(' ', 'T', $entry->admitted_at).'Z', 'method' => $entry->method], $outcome === 'accepted' ? 201 : 200);
        }, 3);
    }
}
