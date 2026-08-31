import { Link, usePage } from '@inertiajs/react';
import { ArrowRight, ChevronLeft, ChevronRight } from 'lucide-react';
import { useState, useEffect, useCallback } from 'react';

export default function HeroBanner() {
    const { landingPageBanners = [] } = usePage().props as any;

    const [currentIndex, setCurrentIndex] = useState(0);
    const [isHovered, setIsHovered] = useState(false);

    const slides = landingPageBanners.length > 0 
        ? landingPageBanners.map((url: string) => ({ url, isCustom: true }))
        : [
            {
                url: "https://lh3.googleusercontent.com/aida-public/AB6AXuDI3UMv0zVZq6TwK-3VNjm47c5TeNZOf0V4YU8VcaPrQn33A6yNwN34PwjQ8kmsIYKSV1QIQUwLEk5dPMMxV7GD4Is_eQ6ejZZ34dJyeET_koaCnfMpPDDhpO9Q5J-6V09GqmKp8mjjatnlLRnauUextsM8nH4F4UB2Bsw5D7Z7sU-Gb9gm977aOnBGcjxZmGhfa9F-v9af6JsC969o04Pr8zwQxt880XoskQlMZeecRT-6_9cMpMEXDK0iqIiENPrNqEfkO-RalFld",
                isCustom: false
            }
        ];

    const nextSlide = useCallback(() => {
        setCurrentIndex((prevIndex) => 
            prevIndex === slides.length - 1 ? 0 : prevIndex + 1
        );
    }, [slides.length]);

    const prevSlide = () => {
        setCurrentIndex((prevIndex) => 
            prevIndex === 0 ? slides.length - 1 : prevIndex - 1
        );
    };

    // Autoplay logic
    useEffect(() => {
        if (slides.length <= 1 || isHovered) return;

        const interval = setInterval(nextSlide, 5000); // slides every 5 seconds
        return () => clearInterval(interval);
    }, [slides.length, isHovered, nextSlide]);

    return (
        <div 
            className="relative rounded-2xl overflow-hidden aspect-[21/9] md:aspect-[3/1] shadow-xl group bg-slate-900"
            onMouseEnter={() => setIsHovered(true)}
            onMouseLeave={() => setIsHovered(false)}
        >
            {/* Slides container */}
            <div className="relative w-full h-full">
                {slides.map((slide, idx) => (
                    <div
                        key={idx}
                        className={`absolute inset-0 transition-opacity duration-1000 ease-in-out ${
                            idx === currentIndex ? 'opacity-100 z-10' : 'opacity-0 z-0'
                        }`}
                    >
                        <img
                            alt={`Promotional Banner ${idx + 1}`}
                            className="w-full h-full object-cover"
                            src={slide.url}
                        />

                        {/* Render default overlay text ONLY for the default fallback slide */}
                        {!slide.isCustom && (
                            <div className="absolute inset-0 bg-gradient-to-r from-emerald-900/60 to-transparent flex flex-col justify-center p-8 md:p-16">
                                <span className="bg-yellow-400 text-slate-900 text-xs font-bold px-3 py-1 rounded-full w-max mb-4">
                                    PROMO SPESIAL
                                </span>
                                <h1 className="text-3xl md:text-5xl font-bold text-white mb-2 leading-tight">
                                    Produk UMKM Lokal<br />
                                    <span className="text-emerald-300">Kualitas Dunia</span>
                                </h1>
                                <p className="text-emerald-50 mb-6 max-w-md">
                                    Dapatkan diskon hingga 75% untuk produk kesehatan dan kecantikan pilihan hari ini.
                                </p>
                                <Link href="/all-products" className="bg-white text-emerald-900 px-8 py-3 rounded-xl font-bold w-max hover:bg-emerald-50 transition-all flex items-center">
                                    Lihat Promo Lainnya <ArrowRight className="ml-2 size-5" />
                                </Link>
                            </div>
                        )}
                    </div>
                ))}
            </div>

            {/* Slider arrows navigation - only visible if multiple slides exist */}
            {slides.length > 1 && (
                <>
                    <button
                        onClick={prevSlide}
                        className="absolute left-4 top-1/2 -translate-y-1/2 z-20 p-2 rounded-full bg-black/30 hover:bg-black/50 text-white opacity-0 group-hover:opacity-100 transition-opacity duration-300"
                        aria-label="Previous Slide"
                    >
                        <ChevronLeft className="h-5 w-5" />
                    </button>
                    <button
                        onClick={nextSlide}
                        className="absolute right-4 top-1/2 -translate-y-1/2 z-20 p-2 rounded-full bg-black/30 hover:bg-black/50 text-white opacity-0 group-hover:opacity-100 transition-opacity duration-300"
                        aria-label="Next Slide"
                    >
                        <ChevronRight className="h-5 w-5" />
                    </button>
                </>
            )}

            {/* Slider Indicator dots - only visible if multiple slides exist */}
            {slides.length > 1 && (
                <div className="absolute bottom-4 left-1/2 -translate-x-1/2 z-20 flex gap-2">
                    {slides.map((_, idx) => (
                        <button
                            key={idx}
                            onClick={() => setCurrentIndex(idx)}
                            className={`h-2 rounded-full transition-all duration-300 ${
                                idx === currentIndex ? 'w-6 bg-white' : 'w-2 bg-white/50'
                            }`}
                            aria-label={`Go to slide ${idx + 1}`}
                        />
                    ))}
                </div>
            )}
        </div>
    );
}
