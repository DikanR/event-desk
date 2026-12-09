<?php

use App\Http\Controllers\AccountController;
use App\Http\Controllers\AttendanceController;
use App\Http\Controllers\EventController;
use App\Http\Controllers\RegistrationController;
use App\Http\Middleware\EventOwner;
use App\Http\Middleware\AttendanceMetrics;
use App\Http\Middleware\MobileAccess;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->middleware(AttendanceMetrics::class)->group(function () {
    Route::middleware('throttle:10,1')->group(function () {
        Route::post('auth/register', [AccountController::class, 'register']);
        Route::post('auth/login', [AccountController::class, 'login']);
    });
    Route::get('events', [EventController::class, 'index']);
    Route::get('events/{event}', [EventController::class, 'show']);

    Route::middleware(MobileAccess::class)->group(function () {
        Route::post('auth/logout', [AccountController::class, 'logout']);
        Route::post('events/{event}/registrations', [RegistrationController::class, 'store']);
        Route::get('me/registrations', [RegistrationController::class, 'index']);
        Route::get('me/registrations/{registration}', [RegistrationController::class, 'show'])->whereNumber('registration');
    });

    Route::prefix('organizer/events')->middleware(MobileAccess::class.':organizer')->group(function () {
        Route::get('/', [EventController::class, 'managed']);
        Route::post('/', [EventController::class, 'store']);
        Route::prefix('{event}')->middleware(EventOwner::class)->group(function () {
            Route::get('/', [EventController::class, 'draft']);
            Route::patch('/', [EventController::class, 'update']);
            Route::post('publish', [EventController::class, 'publish']);
            Route::get('roster', [AttendanceController::class, 'roster']);
            Route::get('summary', [AttendanceController::class, 'summary']);
            Route::post('check-ins', [AttendanceController::class, 'checkIn']);
        });
    });
});
