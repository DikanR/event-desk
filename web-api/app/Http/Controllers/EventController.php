<?php

namespace App\Http\Controllers;

use App\Models\Event;
use Carbon\CarbonImmutable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;

class EventController extends Controller
{
    private const DATES = ['starts_at', 'ends_at', 'registration_deadline', 'check_in_opens_at', 'check_in_closes_at'];
    private const TYPE = 'in:conference,seminar,workshop';

    public function index(Request $request)
    {
        $filter = $request->validate(['type' => self::TYPE, 'search' => 'string|max:255']);
        $events = Event::withCount('registrations')->whereNotNull('published_at')->where('starts_at', '>', now());
        if (isset($filter['type'])) {
            $events->where('type', $filter['type']);
        }
        if (isset($filter['search'])) {
            $events->whereLike('title', '%'.$filter['search'].'%');
        }

        return $events->orderBy('starts_at')->orderBy('id')->paginate(25)->withQueryString()->through(fn ($event) => $event->details());
    }

    public function show(Event $event)
    {
        abort_unless($event->published_at, 404);

        return $event->loadCount('registrations')->details();
    }

    public function managed(Request $request)
    {
        return Event::where('organizer_id', $request->user()->id)->withCount('registrations')->orderByDesc('id')
            ->paginate(25)->through(fn ($event) => $event->details());
    }

    public function draft(Event $event)
    {
        return $event->loadCount('registrations')->details();
    }

    public function store(Request $request)
    {
        $event = new Event($this->fields($request));
        $event->organizer_id = $request->user()->id;
        $event->save();

        return response()->json($event->refresh()->loadCount('registrations')->details(), 201);
    }

    public function update(Request $request, Event $event)
    {
        $data = $this->fields($request);

        return DB::transaction(function () use ($event, $data) {
            $draft = Event::lockForUpdate()->findOrFail($event->id);
            abort_if($draft->published_at, 409, 'Event already published.');
            $draft->update($data);

            return $draft->loadCount('registrations')->details();
        });
    }

    private function fields(Request $request): array
    {
        $rules = ['type' => self::TYPE, 'title' => 'string|max:255', 'description' => 'string|max:16000',
            'venue' => 'string|max:255', 'timezone' => 'timezone', 'capacity' => 'integer|min:1|max:2147483647'];
        foreach (self::DATES as $key) {
            $rules[$key] = ['date', 'regex:/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:Z|[+-]\d\d:\d\d)$/'];
        }
        $data = $request->validate($rules);
        foreach (self::DATES as $key) {
            if (isset($data[$key])) {
                $data[$key] = CarbonImmutable::parse($data[$key])->utc();
            }
        }

        return $data;
    }

    public function publish(Event $event)
    {
        return DB::transaction(function () use ($event) {
            $draft = Event::lockForUpdate()->findOrFail($event->id);
            if (! $draft->published_at) {
                Validator::make($draft->toArray(), array_fill_keys($draft->getFillable(), 'required'))->validate();
                if ($draft->ends_at <= $draft->starts_at || $draft->registration_deadline > $draft->check_in_opens_at
                    || $draft->check_in_closes_at <= $draft->check_in_opens_at || $draft->check_in_closes_at > $draft->ends_at) {
                    throw ValidationException::withMessages(['schedule' => 'Check the event dates, registration deadline and check-in window.']);
                }
                $draft->published_at = now();
                $draft->save();
            }

            return $draft->loadCount('registrations')->details();
        });
    }
}
