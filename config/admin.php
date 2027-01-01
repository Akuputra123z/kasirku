<?php

return [
    /*
    |--------------------------------------------------------------------------
    | Secret Admin Login Path
    |--------------------------------------------------------------------------
    | Ubah melalui ADMIN_LOGIN_PATH di file .env (mis. "portal-mk-9482").
    | Saat diubah, URL default /admin/login otomatis mengembalikan 404 Not Found.
    */
    'login_path' => trim((string) env('ADMIN_LOGIN_PATH', 'admin/login'), '/') ?: 'admin/login',
];
