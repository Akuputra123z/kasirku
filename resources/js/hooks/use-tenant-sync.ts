import { router } from '@inertiajs/react';
import { useEffect, useRef } from 'react';

interface SyncStateResponse {
    tenant_id?: number;
    version?: number;
    transactions?: number;
    catalog?: number;
    shifts?: number;
    store?: number;
}

const POLL_INTERVAL_MS = 5000;

function isUserEditing(): boolean {
    const active = document.activeElement;
    if (
        active &&
        (active.tagName === 'INPUT' ||
            active.tagName === 'TEXTAREA' ||
            active.tagName === 'SELECT' ||
            (active as HTMLElement).isContentEditable)
    ) {
        return true;
    }

    return Boolean(document.querySelector('[role="dialog"][data-state="open"]'));
}

export function useTenantSync(): void {
    const lastVersionRef = useRef<number | null>(null);
    const pendingReloadRef = useRef(false);
    const reloadingRef = useRef(false);

    useEffect(() => {
        let cancelled = false;

        const triggerReload = () => {
            if (reloadingRef.current || cancelled) return;
            if (isUserEditing()) {
                pendingReloadRef.current = true;
                return;
            }

            pendingReloadRef.current = false;
            reloadingRef.current = true;
            router.reload({
                onFinish: () => {
                    reloadingRef.current = false;
                },
            });
        };

        const checkSync = async () => {
            if (cancelled || document.visibilityState !== 'visible') {
                return;
            }

            if (pendingReloadRef.current && !isUserEditing()) {
                triggerReload();
                return;
            }

            try {
                const response = await fetch('/sync-state', {
                    method: 'GET',
                    headers: {
                        Accept: 'application/json',
                        'X-Requested-With': 'XMLHttpRequest',
                    },
                    credentials: 'same-origin',
                    cache: 'no-store',
                });

                if (!response.ok || cancelled) {
                    return;
                }

                const data = (await response.json()) as SyncStateResponse;
                const version = Number(data.version ?? 0);

                if (lastVersionRef.current === null) {
                    lastVersionRef.current = version;
                    return;
                }

                if (version > 0 && version !== lastVersionRef.current) {
                    lastVersionRef.current = version;
                    triggerReload();
                }
            } catch {
                // Abaikan error jaringan sementara; akan dicoba lagi pada interval berikutnya.
            }
        };

        void checkSync();

        const intervalId = window.setInterval(() => {
            void checkSync();
        }, POLL_INTERVAL_MS);

        const handleVisibilityChange = () => {
            if (document.visibilityState === 'visible') {
                void checkSync();
            }
        };

        document.addEventListener('visibilitychange', handleVisibilityChange);

        return () => {
            cancelled = true;
            window.clearInterval(intervalId);
            document.removeEventListener(
                'visibilitychange',
                handleVisibilityChange,
            );
        };
    }, []);
}
