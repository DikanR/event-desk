<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Crypt;

class Registration extends Model
{
    public $timestamps = false;

    protected $hidden = ['encrypted_pass', 'pass_digest'];

    public function event(): BelongsTo
    {
        return $this->belongsTo(Event::class);
    }

    public function pass(): array
    {
        return ['id' => $this->id, 'event' => $this->event, 'booking_reference' => $this->booking_reference,
            'qr_payload' => Crypt::decryptString($this->encrypted_pass), 'registered_at' => str_replace(' ', 'T', $this->registered_at).'Z'];
    }
}
