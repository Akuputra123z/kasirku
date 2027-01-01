<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class AccountDeletionOtpNotification extends Notification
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
            ->subject('Kode OTP Hapus Akun Permanen - MejaKas')
            ->greeting('Halo '.$notifiable->name.'!')
            ->line('Kami menerima permintaan untuk menghapus akun MejaKas Anda secara permanen.')
            ->line('Gunakan kode OTP 6 digit berikut untuk mengonfirmasi penghapusan akun:')
            ->line('**'.$this->code.'**')
            ->line('Kode ini berlaku selama 10 menit dan hanya dapat digunakan satu kali.')
            ->line('Jika Anda tidak meminta penghapusan akun, segera abaikan email ini dan amankan kata sandi Anda.');
    }
}
