function getCsrfToken(): string {
    if (typeof document === 'undefined') return '';
    const meta = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]');
    if (meta?.content) return meta.content;

    const match = document.cookie.match(/XSRF-TOKEN=([^;]+)/);
    return match ? decodeURIComponent(match[1]) : '';
}

/**
 * Perform a native full-page POST logout so the browser cleanly reloads "/"
 * without Inertia SPA layout-swap or stale React state white screens.
 */
export function submitLogout(action = '/logout'): void {
    if (typeof document === 'undefined') return;

    const token = getCsrfToken();

    if (token) {
        const form = document.createElement('form');
        form.method = 'POST';
        form.action = action;
        form.style.display = 'none';

        const input = document.createElement('input');
        input.type = 'hidden';
        input.name = '_token';
        input.value = token;
        form.appendChild(input);

        document.body.appendChild(form);
        form.submit();
        return;
    }

    fetch(action, {
        method: 'POST',
        credentials: 'same-origin',
        headers: {
            'X-Requested-With': 'XMLHttpRequest',
        },
    }).finally(() => {
        window.location.assign('/');
    });
}
