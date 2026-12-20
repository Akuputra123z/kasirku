<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class PasswordResetOtpNotification extends Notification
{
    use Queueable;

    public function __construct(
        public string $code,
    ) {}

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Kode Reset Kata Sandi - Mejakas')
            ->greeting('Halo '.$notifiable->name.'!')
            ->line('Kami menerima permintaan untuk mereset kata sandi akun Mejakas Anda.')
            ->line('Gunakan kode OTP 6 digit berikut:')
            ->line('**'.$this->code.'**')
            ->line('Kode ini berlaku selama 10 menit dan hanya dapat digunakan sekali.')
            ->line('Jika Anda tidak merasa meminta reset kata sandi, abaikan email ini.');
    }
}
