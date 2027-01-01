'use client';

import { Head, useForm } from '@inertiajs/react';
import { Lock, LogIn, ShieldCheck } from 'lucide-react';
import { useEffect, useRef, type FormEventHandler } from 'react';
import InputError from '@/components/input-error';
import PasswordInput from '@/components/password-input';
import { Button } from '@/components/ui/button';
import {
    Card,
    CardContent,
    CardDescription,
    CardHeader,
    CardTitle,
} from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Spinner } from '@/components/ui/spinner';

declare global {
    interface Window {
        turnstile?: {
            render: (
                container: HTMLElement,
                options: {
                    sitekey: string;
                    action?: string;
                    theme?: 'light' | 'dark' | 'auto';
                    callback?: (token: string) => void;
                    'expired-callback'?: () => void;
                    'error-callback'?: () => void;
                },
            ) => string;
            reset: (widgetId?: string) => void;
            remove: (widgetId?: string) => void;
        };
    }
}

interface AdminLoginProps {
    turnstileSiteKey?: string | null;
    loginUrl?: string;
}

export default function AdminLogin({
    turnstileSiteKey,
    loginUrl = '/admin/login',
}: AdminLoginProps) {
    const widgetContainerRef = useRef<HTMLDivElement | null>(null);
    const widgetIdRef = useRef<string | null>(null);

    const { data, setData, post, processing, errors } = useForm({
        email: '',
        password: '',
        cf_turnstile_response: '',
    });

    useEffect(() => {
        if (!turnstileSiteKey || !widgetContainerRef.current) {
            return;
        }

        const renderWidget = () => {
            if (
                !window.turnstile ||
                !widgetContainerRef.current ||
                widgetIdRef.current
            ) {
                return;
            }
            widgetIdRef.current = window.turnstile.render(
                widgetContainerRef.current,
                {
                    sitekey: turnstileSiteKey,
                    action: 'admin_login',
                    theme: 'light',
                    callback: (token: string) =>
                        setData('cf_turnstile_response', token),
                    'expired-callback': () =>
                        setData('cf_turnstile_response', ''),
                    'error-callback': () =>
                        setData('cf_turnstile_response', ''),
                },
            );
        };

        if (window.turnstile) {
            renderWidget();
        } else {
            const existing = document.querySelector<HTMLScriptElement>(
                'script[data-cf-turnstile="true"]',
            );
            if (existing) {
                existing.addEventListener('load', renderWidget);
            } else {
                const script = document.createElement('script');
                script.src =
                    'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
                script.async = true;
                script.defer = true;
                script.dataset.cfTurnstile = 'true';
                script.addEventListener('load', renderWidget);
                document.head.appendChild(script);
            }
        }

        return () => {
            if (widgetIdRef.current && window.turnstile) {
                try {
                    window.turnstile.remove(widgetIdRef.current);
                } catch {
                    // ignore cleanup race
                }
                widgetIdRef.current = null;
            }
        };
    }, [turnstileSiteKey, setData]);

    const submit: FormEventHandler = (e) => {
        e.preventDefault();
        post(loginUrl, {
            onError: () => {
                setData('cf_turnstile_response', '');
                if (widgetIdRef.current && window.turnstile) {
                    try {
                        window.turnstile.reset(widgetIdRef.current);
                    } catch {
                        // ignore
                    }
                }
            },
        });
    };

    const requiresTurnstile = Boolean(turnstileSiteKey);
    const submitDisabled =
        processing || (requiresTurnstile && !data.cf_turnstile_response);

    return (
        <>
            <Head title="Panel Admin — Masuk Aman" />

            <Card className="w-full max-w-md border-slate-200 shadow-xl shadow-slate-900/5">
                <CardHeader className="text-center">
                    <div className="mx-auto mb-3 flex size-14 items-center justify-center rounded-2xl bg-[#131A38] shadow-sm">
                        <ShieldCheck className="size-7 text-[#F4B942]" />
                    </div>
                    <CardTitle className="text-xl font-extrabold text-[#131A38]">
                        Panel Admin Pusat
                    </CardTitle>
                    <CardDescription className="text-slate-500">
                        Akses terbatas administrator MejaKas · Dilindungi
                        Cloudflare & Audit Log
                    </CardDescription>
                </CardHeader>
                <CardContent>
                    <form onSubmit={submit} className="flex flex-col gap-4">
                        <div className="grid gap-1.5">
                            <Label htmlFor="email">Email Administrator</Label>
                            <Input
                                id="email"
                                type="email"
                                value={data.email}
                                onChange={(e) =>
                                    setData('email', e.target.value)
                                }
                                required
                                autoFocus
                                autoComplete="email"
                                placeholder="admin@mejakas.com"
                                className="border-slate-200 focus:border-[#131A38]"
                            />
                            <InputError message={errors.email} />
                        </div>

                        <div className="grid gap-1.5">
                            <Label htmlFor="password">Password</Label>
                            <PasswordInput
                                id="password"
                                value={data.password}
                                onChange={(e) =>
                                    setData('password', e.target.value)
                                }
                                required
                                autoComplete="current-password"
                                placeholder="Masukkan password"
                                className="border-slate-200 focus:border-[#131A38]"
                            />
                            <InputError message={errors.password} />
                        </div>

                        {requiresTurnstile && (
                            <div className="space-y-1.5">
                                <div
                                    ref={widgetContainerRef}
                                    className="flex min-h-[65px] items-center justify-center rounded-xl border border-slate-200 bg-slate-50/70 p-2"
                                />
                                <InputError
                                    message={errors.cf_turnstile_response}
                                />
                            </div>
                        )}

                        <div className="flex items-center gap-2 rounded-xl border border-slate-200/80 bg-slate-50 px-3 py-2 text-[11.5px] text-slate-600">
                            <Lock className="size-3.5 shrink-0 text-[#131A38]" />
                            <span>
                                Sesi otomatis keluar setelah 30 menit tidak
                                aktif. Remember Me dinonaktifkan.
                            </span>
                        </div>

                        <Button
                            type="submit"
                            className="w-full gap-2 bg-[#131A38] py-2.5 text-white transition hover:bg-[#1E2852]"
                            disabled={submitDisabled}
                        >
                            {processing ? (
                                <Spinner />
                            ) : (
                                <LogIn className="size-4 text-[#F4B942]" />
                            )}
                            {processing ? 'Memverifikasi...' : 'Masuk Panel Admin'}
                        </Button>

                        {typeof errors === 'string' && (
                            <p className="text-center text-sm text-red-600">
                                {errors}
                            </p>
                        )}
                    </form>

                    <div className="mt-6 text-center text-sm text-muted-foreground">
                        Login pemilik toko?{' '}
                        <a
                            href="/login"
                            className="font-bold text-[#131A38] underline-offset-4 hover:underline"
                        >
                            Masuk di sini
                        </a>
                    </div>
                </CardContent>
            </Card>
        </>
    );
}

AdminLogin.layout = {
    title: 'Panel Admin Pusat',
    description: 'Akses keamanan tinggi administrator MejaKas',
};
