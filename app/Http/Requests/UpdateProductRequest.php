<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateProductRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    protected function prepareForValidation(): void
    {
        $merge = [];
        if ($this->brand_id === '' || $this->brand_id === 'null' || $this->brand_id === 'none') {
            $merge['brand_id'] = null;
        }
        if ($this->has('variants') && is_array($this->input('variants'))) {
            $normalized = [];
            foreach ($this->input('variants') as $v) {
                if (! is_array($v)) {
                    continue;
                }
                $name = trim((string) ($v['name'] ?? ''));
                if ($name === '') {
                    continue;
                }
                $normalized[] = [
                    'id' => ($v['id'] ?? '') !== '' && $v['id'] !== 'null' ? $v['id'] : null,
                    'name' => $name,
                    'additional_price' => ($v['additional_price'] ?? '') !== '' ? $v['additional_price'] : 0,
                    'stock' => ($v['stock'] ?? '') !== '' ? $v['stock'] : 0,
                    'weight' => ($v['weight'] ?? '') !== '' ? $v['weight'] : 0,
                    'sku' => isset($v['sku']) && trim((string) $v['sku']) !== '' ? trim((string) $v['sku']) : null,
                ];
            }
            $merge['variants'] = $normalized;
        }
        if ($merge !== []) {
            $this->merge($merge);
        }
    }

    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'max:255'],
            'description' => ['nullable', 'string'],
            'price' => ['required', 'numeric', 'min:0'],
            'stock' => ['required', 'integer', 'min:0'],
            'unit' => ['nullable', 'string', 'max:30'],
            'category_id' => ['required', 'exists:categories,id'],
            'brand_id' => ['nullable', 'exists:brands,id'],
            'image' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:8192'],
            'barcode' => ['nullable', 'string', 'max:100', Rule::unique('products')->ignore($this->route('product'))->where(fn ($q) => $q->where('tenant_id', tenant_id()))],
            'cost_price' => ['nullable', 'numeric', 'min:0'],
            'status' => ['required', Rule::in(['active', 'inactive'])],
            'variants' => ['nullable', 'array'],
            'variants.*.id' => ['nullable', 'integer', 'exists:product_variants,id'],
            'variants.*.name' => ['required_with:variants', 'string', 'max:255'],
            'variants.*.additional_price' => ['nullable', 'numeric', 'min:0'],
            'variants.*.stock' => ['nullable', 'integer', 'min:0'],
            'variants.*.weight' => ['nullable', 'integer', 'min:0'],
            'variants.*.sku' => ['nullable', 'string', 'max:100'],
            'extras' => ['nullable', 'array'],
            'extras.*.id' => ['nullable', 'exists:product_extras,id'],
            'extras.*.name' => ['required_with:extras', 'string', 'max:255'],
            'extras.*.price' => ['required_with:extras', 'numeric', 'min:0'],
            'visible_online' => ['nullable', 'boolean'],
            'online_price' => ['nullable', 'numeric', 'min:0'],
            'stock_online' => ['nullable', 'integer', 'min:0'],
            'weight' => ['nullable', 'integer', 'min:0'],
        ];
    }
}
