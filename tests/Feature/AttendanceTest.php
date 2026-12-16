<?php

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Date;

uses(RefreshDatabase::class);

test('a registrant can choose the organizer account type', function () {
    $response = $this->postJson('/api/v1/auth/register', [
        'name' => 'Event Host',
        'email' => 'host@example.test',
        'password' => 'example-password',
        'account_type' => 'organizer',
    ])->assertCreated()->assertJsonPath('user.is_organizer', true);

    $this->getJson('/api/v1/organizer/events', [
        'Authorization' => 'Bearer '.$response->json('token'),
    ])->assertOk();

    $this->postJson('/api/v1/auth/register', [
        'name' => 'Attendee',
        'email' => 'attendee@example.test',
        'password' => 'example-password',
    ])->assertCreated()->assertJsonPath('user.is_organizer', false);
});

test('an attendee can retrieve a personal pass and only its organizer can admit it once', function () {
    $this->travelTo(Date::parse('2031-01-01 00:00:00', 'UTC'));
    $api = '/api/v1';
    $signup = function ($name) use ($api) {
        return $this->postJson("$api/auth/register", ['name' => $name, 'email' => "$name@example.test", 'password' => 'example-password', 'is_organizer' => true])
            ->assertCreated()->assertJsonPath('user.is_organizer', false)->json('token');
    };
    $owner = ['Authorization' => 'Bearer '.$signup('owner')];
    $guest = ['Authorization' => 'Bearer '.$signup('guest')];
    $other = ['Authorization' => 'Bearer '.$signup('other')];
    $manage = "$api/organizer/events";
    $this->postJson($manage, [], $owner)->assertForbidden();
    $this->artisan('organizer:approve', ['email' => 'owner@example.test'])->assertSuccessful();
    $this->artisan('organizer:approve', ['email' => 'other@example.test'])->assertSuccessful();
    $id = $this->postJson($manage, [], $owner)->assertCreated()->json('id');
    $this->getJson("$api/events/$id")->assertNotFound();
    $this->postJson("$manage/$id/publish", [], $owner)->assertUnprocessable();
    $this->patchJson("$manage/$id", ['title' => 'Campus', 'type' => 'workshop', 'venue' => 'A', 'description' => 'Lab',
        'timezone' => 'Asia/Makassar', 'starts_at' => '2031-01-02T09:00:00+08:00', 'ends_at' => '2031-01-02T10:00:00+08:00',
        'registration_deadline' => '2031-01-02T00:00:00Z', 'check_in_opens_at' => '2031-01-02T00:00:00Z',
        'check_in_closes_at' => '2031-01-02T02:00:00Z', 'capacity' => 1], $owner)->assertOk();
    $this->postJson("$manage/$id/publish", [], $owner)->assertOk();
    $this->getJson("$api/events?search=camp&type=workshop")->assertJsonPath('total', 1);
    $this->getJson("$api/events?type=conference")->assertJsonPath('total', 0);
    $book = "$api/events/$id/registrations";
    $pass = $this->postJson($book, [], $guest)->assertCreated()->json();
    $this->postJson($book, [], $other)->assertConflict()->assertJsonPath('message', 'event_full');
    $this->postJson($book, [], $guest)->assertOk()->assertJsonPath('qr_payload', $pass['qr_payload']);
    $this->getJson("$api/me/registrations/".$pass['id'], $other)->assertNotFound();
    $this->getJson("$api/me/registrations", $guest)->assertJsonPath('data.0.qr_payload', $pass['qr_payload']);
    $this->getJson("$manage/$id/roster", $other)->assertForbidden();
    $this->getJson("$manage/$id/roster?search=".$pass['booking_reference'], $owner)->assertJsonPath('data.0.masked_email', 'g***@example.test');
    $scan = "$manage/$id/check-ins";
    $qr = ['method' => 'qr', 'qr_payload' => $pass['qr_payload']];
    $this->postJson($scan, $qr, $owner)->assertConflict()->assertJsonPath('outcome', 'window_closed');
    $this->travelTo(Date::parse('2031-01-02 00:00:00', 'UTC'));
    $this->postJson($book, [], $other)->assertConflict()->assertJsonPath('message', 'registration_closed');
    $this->postJson($scan, ['method' => 'qr', 'qr_payload' => 'unknown'], $owner)->assertNotFound()->assertJsonPath('outcome', 'invalid_for_event');
    $time = $this->postJson($scan, ['method' => 'manual', 'registration_id' => $pass['id']], $owner)->assertCreated()
        ->assertJsonPath('outcome', 'accepted')->json('admitted_at');
    $this->postJson($scan, $qr, $owner)->assertOk()->assertJsonPath('outcome', 'already_admitted')->assertJsonPath('admitted_at', $time)->assertJsonPath('method', 'manual');
    $this->getJson("$manage/$id/summary", $owner)->assertJsonPath('registered', 1)->assertJsonPath('checked_in', 1)->assertJsonPath('yet_to_arrive', 0);
    $this->postJson("$api/auth/logout", [], $guest)->assertNoContent();
    $this->getJson("$api/me/registrations", $guest)->assertUnauthorized();
    $this->postJson("$api/auth/login", ['email' => 'guest@example.test', 'password' => 'example-password'])->assertOk()->assertJsonStructure(['token']);
});
