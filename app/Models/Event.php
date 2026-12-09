<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Event extends Model
{
    public $timestamps = false;

    protected $fillable = ['type', 'title', 'description', 'venue', 'timezone', 'starts_at', 'ends_at', 'registration_deadline', 'check_in_opens_at', 'check_in_closes_at', 'capacity'];

    protected function casts(): array
    {
        return array_fill_keys(['starts_at', 'ends_at', 'registration_deadline', 'check_in_opens_at', 'check_in_closes_at', 'published_at'], 'immutable_datetime');
    }

    public function registrations(): HasMany
    {
        return $this->hasMany(Registration::class);
    }

    public function details(): array
    {
        $remaining = max(0, $this->capacity - $this->registrations_count);
        $status = match (true) {
            ! $this->published_at => 'draft',
            now()->gte($this->registration_deadline), now()->gte($this->starts_at) => 'closed',
            $remaining === 0 => 'full',
            default => 'open',
        };

        return $this->toArray() + ['remaining_seats' => $remaining, 'availability' => $status,
            'local_starts_at' => $this->starts_at?->setTimezone($this->timezone ?? 'UTC')->toIso8601String(),
            'local_ends_at' => $this->ends_at?->setTimezone($this->timezone ?? 'UTC')->toIso8601String()];
    }
}
