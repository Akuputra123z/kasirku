<?php

it('renders public privacy policy and account deletion pages for Play Store', function () {
    $this->get('/privacy-policy')
        ->assertOk()
        ->assertSee('Kebijakan Privasi')
        ->assertSee('com.mejakas.pos');

    $this->get('/delete-account')
        ->assertOk()
        ->assertSee('Permintaan Penghapusan Akun');

    $this->post('/delete-account', [
        'email' => 'owner@mejakas.com',
        'store_name' => 'Mejakas Coffee',
        'reason' => 'Ingin menutup akun',
    ])->assertRedirect()
        ->assertSessionHas('status');
});
