<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Services\TenantAnalyticsService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Inertia\Inertia;
use Inertia\Response;

class TenantAnalyticsController extends Controller
{
    public function __construct(
        private TenantAnalyticsService $analytics,
    ) {}

    public function index(Request $request): Response
    {
        $validated = $request->validate([
            'segment' => ['nullable', 'string', Rule::in(TenantAnalyticsService::VALID_SEGMENTS)],
            'search' => ['nullable', 'string', 'max:100'],
            'sort' => ['nullable', 'string', Rule::in(TenantAnalyticsService::VALID_SORTS)],
            'refresh' => ['nullable', 'boolean'],
        ]);

        $segment = $validated['segment'] ?? 'all';
        $search = trim((string) ($validated['search'] ?? ''));
        $sort = $validated['sort'] ?? 'newest';
        $forceRefresh = (bool) ($validated['refresh'] ?? false);

        return Inertia::render('admin/tenant-analytics', [
            'summary' => $this->analytics->getSummary($forceRefresh),
            'tenants' => $this->analytics->getTenantRows(
                segment: $segment,
                search: $search,
                sort: $sort,
                perPage: 15,
            ),
            'topTenants' => $this->analytics->getTopTenants(5),
            'filters' => [
                'segment' => $segment,
                'search' => $search,
                'sort' => $sort,
            ],
        ]);
    }
}
