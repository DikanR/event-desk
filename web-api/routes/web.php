<?php

use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return response()->json(['api' => 'v1', 'events' => url('/api/v1/events')]);
});
