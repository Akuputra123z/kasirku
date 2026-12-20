<?php

use App\Models\Tenant;
use App\Models\User;
use App\Notifications\PasswordResetOtpNotification;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification;

it('resets password via mobile 6-digit email otp and revokes old tokens', function () {
    Notification::fake();

    $tenant = Tenant::factory()->create([
        'name' => 'Mejakas Cafe',
        'subscription_status' => 'active',
    ]);

    $user = User::factory()->storeOwner($tenant)->create([
        'email' => 'owner@mejakas.com',
        'password' => Hash::make('oldpassword123'),
    ]);

    $user->createToken('old-device');
    expect($user->tokens()->count())->toBe(1);

    // 1. Request OTP
    $this->postJson('/api/v1/auth/forgot-password', [
        'email' => 'owner@mejakas.com',
    ])->assertOk();

    $otpCode = null;
    Notification::assertSentTo(
        $user,
        PasswordResetOtpNotification::class,
        function (PasswordResetOtpNotification $notification) use (&$otpCode) {
            $otpCode = $notification->code;

            return strlen($otpCode) === 6;
        }
    );

    expect($otpCode)->not->toBeNull();

    // 2. Reject wrong OTP
    $this->postJson('/api/v1/auth/reset-password', [
        'email' => 'owner@mejakas.com',
        'code' => '000000',
        'password' => 'newpassword123',
        'password_confirmation' => 'newpassword123',
    ])->assertStatus(422);

    // 3. Accept valid OTP & revoke old tokens
    $this->postJson('/api/v1/auth/reset-password', [
        'email' => 'owner@mejakas.com',
        'code' => $otpCode,
        'password' => 'newpassword123',
        'password_confirmation' => 'newpassword123',
    ])->assertOk();

    expect(Hash::check('newpassword123', $user->fresh()->password))->toBeTrue();
    expect($user->fresh()->tokens()->count())->toBe(0);
});
