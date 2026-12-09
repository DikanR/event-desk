<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->boolean('is_organizer')->default(false);
        });
        Schema::create('access_tokens', function (Blueprint $table) {
            $table->char('digest', 64)->primary();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
        });
        Schema::create('events', function (Blueprint $table) {
            $table->id();
            $table->foreignId('organizer_id')->constrained('users');
            $table->enum('type', ['conference', 'seminar', 'workshop'])->nullable();
            $table->string('title')->nullable();
            $table->text('description')->nullable();
            $table->string('venue')->nullable();
            $table->string('timezone')->nullable();
            foreach (['starts_at', 'ends_at', 'registration_deadline', 'check_in_opens_at', 'check_in_closes_at', 'published_at'] as $column) {
                $table->dateTime($column)->nullable();
            }
            $table->unsignedInteger('capacity')->nullable();
            $table->index(['starts_at', 'published_at']);
        });
        Schema::create('registrations', function (Blueprint $table) {
            $table->id();
            $table->foreignId('event_id')->constrained();
            $table->foreignId('user_id')->constrained();
            $table->string('booking_reference', 20)->unique();
            $table->char('pass_digest', 64)->unique();
            $table->text('encrypted_pass');
            $table->dateTime('registered_at');
            $table->unique(['event_id', 'user_id']);
        });
        Schema::create('check_ins', function (Blueprint $table) {
            $table->id();
            $table->foreignId('registration_id')->unique()->constrained();
            $table->foreignId('organizer_id')->constrained('users');
            $table->enum('method', ['qr', 'manual']);
            $table->dateTime('admitted_at');
        });
    }

    public function down(): void
    {
        foreach (['check_ins', 'registrations', 'events', 'access_tokens'] as $table) {
            Schema::dropIfExists($table);
        }
        Schema::table('users', fn (Blueprint $table) => $table->dropColumn('is_organizer'));
    }
};
