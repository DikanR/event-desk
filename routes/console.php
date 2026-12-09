<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use App\Models\User;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Artisan::command('organizer:approve {email}', function () {
    $user = User::where('email', $this->argument('email'))->first();
    if (! $user) {
        $this->error('No account has this email address.');
        return 1;
    }
    $user->is_organizer = true;
    $user->save();
    $this->info('Organizer access granted.');
    return 0;
})->purpose('Grant organizer access to a registered account');
