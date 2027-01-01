'use client';

import { useEffect, useRef } from 'react';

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

interface TurnstileWidgetProps {
    siteKey: string;
    action: string;
    resetKey?: number;
    onToken: (token: string) => void;
}

export default function TurnstileWidget({
    siteKey,
    action,
    resetKey = 0,
    onToken,
}: TurnstileWidgetProps) {
    const containerRef = useRef<HTMLDivElement | null>(null);
    const widgetIdRef = useRef<string | null>(null);
    const onTokenRef = useRef(onToken);
    onTokenRef.current = onToken;

    useEffect(() => {
        if (!siteKey || !containerRef.current) {
            return;
        }

        const renderWidget = () => {
            if (!window.turnstile || !containerRef.current || widgetIdRef.current) {
                return;
            }
            widgetIdRef.current = window.turnstile.render(containerRef.current, {
                sitekey: siteKey,
                action,
                theme: 'light',
                callback: (token: string) => onTokenRef.current(token),
                'expired-callback': () => onTokenRef.current(''),
                'error-callback': () => onTokenRef.current(''),
            });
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
    }, [siteKey, action]);

    useEffect(() => {
        if (resetKey > 0 && widgetIdRef.current && window.turnstile) {
            try {
                window.turnstile.reset(widgetIdRef.current);
            } catch {
                // ignore
            }
        }
    }, [resetKey]);

    return (
        <div
            ref={containerRef}
            className="flex min-h-[65px] items-center justify-center rounded-lg border border-[#d7d4e7] bg-[#f8f9fc] p-2"
        />
    );
}
