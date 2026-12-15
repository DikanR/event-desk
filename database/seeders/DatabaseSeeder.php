<?php

namespace Database\Seeders;

use App\Models\Event;
use App\Models\Registration;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Crypt;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database with realistic accounts, events, passes, and check-ins.
     */
    public function run(): void
    {
        $now = CarbonImmutable::now('UTC');

        $organizer1 = $this->upsertUser('Raka Pratama', 'organizer@eventdesk.test', isOrganizer: true);
        $organizer2 = $this->upsertUser('Siti Rahayu', 'panitia@eventdesk.test', isOrganizer: true);

        $attendee = $this->upsertUser('Budi Santoso', 'attendee@eventdesk.test');
        $dewiA = $this->upsertUser('Dewi Lestari', 'dewi.a@eventdesk.test');
        $dewiB = $this->upsertUser('Dewi Lestari', 'dewi.b@eventdesk.test');
        $andi = $this->upsertUser('Andi Wijaya', 'andi@eventdesk.test');
        $citra = $this->upsertUser('Citra Kusuma', 'citra@eventdesk.test');
        $dimas = $this->upsertUser('Dimas Nugroho', 'dimas@eventdesk.test');
        $eka = $this->upsertUser('Eka Putri', 'eka@eventdesk.test');

        // 1. Workshop dengan window check-in yang sedang aktif sekarang (siap untuk uji QR scan & manual check-in).
        $activeCheckInEvent = $this->upsertEvent(
            $organizer1,
            [
                'type' => 'workshop',
                'title' => 'Flutter State & QR Workshop',
                'description' => 'Praktik membangun aplikasi mobile dengan Flutter, manajemen state, dan pemindaian QR code secara real-time.',
                'venue' => 'Lab Terpadu Lt. 3, Gedung Teknik',
                'timezone' => 'Asia/Makassar',
                'starts_at' => $now->addHour(),
                'ends_at' => $now->addHours(4),
                'registration_deadline' => $now->subMinutes(30),
                'check_in_opens_at' => $now->subMinutes(30),
                'check_in_closes_at' => $now->addHours(3),
                'capacity' => 25,
            ],
            publishedAt: $now->subDays(5),
        );

        $this->seedRegistration($activeCheckInEvent, $attendee, $now->subDays(2));
        $regDewiA = $this->seedRegistration($activeCheckInEvent, $dewiA, $now->subDays(2));
        $this->seedRegistration($activeCheckInEvent, $dewiB, $now->subDay());
        $regAndi = $this->seedRegistration($activeCheckInEvent, $andi, $now->subDay());
        $this->seedRegistration($activeCheckInEvent, $citra, $now->subHours(12));
        $this->seedRegistration($activeCheckInEvent, $dimas, $now->subHours(6));

        $this->seedCheckIn($regDewiA, $organizer1, 'qr', $now->subMinutes(15));
        $this->seedCheckIn($regAndi, $organizer1, 'manual', $now->subMinutes(10));

        // 2. Workshop terbuka untuk reservasi (attendee utama belum terdaftar, cocok untuk uji Reserve a seat).
        $openWorkshop = $this->upsertEvent(
            $organizer1,
            [
                'type' => 'workshop',
                'title' => 'Flutter Studio: Mobile Architecture',
                'description' => 'Membahas struktur proyek Flutter yang bersih, integrasi REST API Laravel, dan pengujian widget.',
                'venue' => 'Aula Inovasi Kampus',
                'timezone' => 'Asia/Makassar',
                'starts_at' => $now->addDays(2),
                'ends_at' => $now->addDays(2)->addHours(3),
                'registration_deadline' => $now->addDay(),
                'check_in_opens_at' => $now->addDays(2)->subHour(),
                'check_in_closes_at' => $now->addDays(2)->addHours(2),
                'capacity' => 30,
            ],
            publishedAt: $now->subDays(3),
        );

        $this->seedRegistration($openWorkshop, $dewiA, $now->subDay());
        $this->seedRegistration($openWorkshop, $andi, $now->subHours(10));

        // 3. Conference terbuka untuk reservasi (attendee utama sudah terdaftar untuk melihat banyak pass di My Events).
        $openConference = $this->upsertEvent(
            $organizer1,
            [
                'type' => 'conference',
                'title' => 'Indonesia Mobile Dev Summit 2026',
                'description' => 'Konferensi tahunan pengembang mobile membahas Android, Flutter, performa aplikasi, dan keamanan API.',
                'venue' => 'Ballroom Convention Center',
                'timezone' => 'Asia/Jakarta',
                'starts_at' => $now->addDays(7),
                'ends_at' => $now->addDays(7)->addHours(8),
                'registration_deadline' => $now->addDays(6),
                'check_in_opens_at' => $now->addDays(7)->subHour(),
                'check_in_closes_at' => $now->addDays(7)->addHours(4),
                'capacity' => 150,
            ],
            publishedAt: $now->subDays(4),
        );

        $this->seedRegistration($openConference, $attendee, $now->subDay());
        $this->seedRegistration($openConference, $citra, $now->subHours(8));
        $this->seedRegistration($openConference, $eka, $now->subHours(4));

        // 4. Seminar penuh (kapasitas 2/2) milik Organizer 2 (untuk uji status Full & isolasi EventOwner).
        $fullSeminar = $this->upsertEvent(
            $organizer2,
            [
                'type' => 'seminar',
                'title' => 'Keamanan API & Enkripsi Mobile',
                'description' => 'Studi kasus pengamanan token autentikasi, enkripsi payload QR, dan pencegahan race condition.',
                'venue' => 'Ruang Seminar C2',
                'timezone' => 'Asia/Jakarta',
                'starts_at' => $now->addDays(4),
                'ends_at' => $now->addDays(4)->addHours(2),
                'registration_deadline' => $now->addDays(3),
                'check_in_opens_at' => $now->addDays(4)->subMinutes(30),
                'check_in_closes_at' => $now->addDays(4)->addHour(),
                'capacity' => 2,
            ],
            publishedAt: $now->subDays(2),
        );

        $this->seedRegistration($fullSeminar, $dewiB, $now->subDay());
        $this->seedRegistration($fullSeminar, $dimas, $now->subHours(18));

        // 5. Seminar dengan pendaftaran sudah tutup & check-in belum buka (untuk uji status Closed & window_closed).
        $closedSeminar = $this->upsertEvent(
            $organizer1,
            [
                'type' => 'seminar',
                'title' => 'UI/UX Accessibility untuk Aplikasi Publik',
                'description' => 'Panduan kontras warna, label semantik screen reader, dan target sentuh pada aplikasi mobile.',
                'venue' => 'Auditorium Fakultas Ilmu Komputer',
                'timezone' => 'Asia/Makassar',
                'starts_at' => $now->addHours(6),
                'ends_at' => $now->addHours(8),
                'registration_deadline' => $now->subHour(),
                'check_in_opens_at' => $now->addHours(5),
                'check_in_closes_at' => $now->addHours(7),
                'capacity' => 40,
            ],
            publishedAt: $now->subDays(6),
        );

        $this->seedRegistration($closedSeminar, $attendee, $now->subDays(2));
        $this->seedRegistration($closedSeminar, $eka, $now->subDay());

        // 6. Draft event milik Organizer 1 (hanya tampil di tab Manage untuk uji Edit & Publish).
        $this->upsertEvent(
            $organizer1,
            [
                'type' => 'conference',
                'title' => 'Campus Tech Expo (Draft)',
                'description' => 'Pameran proyek mahasiswa, demo aplikasi mobile, dan sesi mentoring industri.',
                'venue' => 'Hall Utama Kampus',
                'timezone' => 'Asia/Makassar',
                'starts_at' => $now->addDays(14),
                'ends_at' => $now->addDays(14)->addHours(6),
                'registration_deadline' => $now->addDays(13),
                'check_in_opens_at' => $now->addDays(14)->subHour(),
                'check_in_closes_at' => $now->addDays(14)->addHours(3),
                'capacity' => 80,
            ],
            publishedAt: null,
        );
    }

    private function upsertUser(string $name, string $email, bool $isOrganizer = false): User
    {
        $user = User::firstOrNew(['email' => $email]);
        $user->name = $name;
        if (! $user->exists) {
            $user->password = 'password123';
        }
        $user->is_organizer = $isOrganizer;
        $user->save();

        return $user;
    }

    private function upsertEvent(User $organizer, array $attributes, ?CarbonImmutable $publishedAt): Event
    {
        $event = Event::firstOrNew([
            'organizer_id' => $organizer->id,
            'title' => $attributes['title'],
        ]);
        $event->fill($attributes);
        $event->organizer_id = $organizer->id;
        $event->published_at = $publishedAt;
        $event->save();

        return $event;
    }

    private function seedRegistration(Event $event, User $user, CarbonImmutable $registeredAt): Registration
    {
        $existing = Registration::where('event_id', $event->id)
            ->where('user_id', $user->id)
            ->first();
        if ($existing) {
            return $existing;
        }

        $pass = Str::random(48);
        $registration = new Registration;
        $registration->event_id = $event->id;
        $registration->user_id = $user->id;
        $registration->booking_reference = strtoupper(bin2hex(random_bytes(8)));
        $registration->pass_digest = hash('sha256', $pass);
        $registration->encrypted_pass = Crypt::encryptString($pass);
        $registration->registered_at = $registeredAt->utc()->toDateTimeString();
        $registration->save();

        return $registration;
    }

    private function seedCheckIn(Registration $registration, User $organizer, string $method, CarbonImmutable $admittedAt): void
    {
        DB::table('check_ins')->insertOrIgnore([
            'registration_id' => $registration->id,
            'organizer_id' => $organizer->id,
            'method' => $method,
            'admitted_at' => $admittedAt->utc()->toDateTimeString(),
        ]);
    }
}
