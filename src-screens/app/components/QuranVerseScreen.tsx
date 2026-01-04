import React from 'react';
import { TimerProgress } from './TimerProgress';
import { ActionButtons } from './ActionButtons';
import { AdBanner } from './AdBanner';

interface QuranVerseScreenProps {
  surah: string;
  verseNumber: string;
  arabicText: string;
  transliteration: string;
  translation: string;
  badge: string;
  badgeIcon: string;
  duration: number;
  onClose: () => void;
  onContinue: () => void;
  variant: 'morning' | 'evening';
}

export function QuranVerseScreen({
  surah,
  verseNumber,
  arabicText,
  transliteration,
  translation,
  badge,
  badgeIcon,
  duration,
  onClose,
  onContinue,
  variant
}: QuranVerseScreenProps) {
  const bgGradient = variant === 'morning' 
    ? 'from-[#0D7C66] via-[#0A5347] to-[#0A1128]'
    : 'from-[#FF6B35] via-[#7B2D9E] to-[#2D1B4E]';
  
  const timerColor = variant === 'morning' ? '#10b981' : '#f59e0b';

  return (
    <div className={`min-h-screen bg-gradient-to-b ${bgGradient} flex flex-col items-center justify-between py-8 px-6 relative overflow-hidden`}>
      {/* Background Pattern */}
      <div className="absolute inset-0 opacity-10">
        <svg className="w-full h-full" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <pattern id="islamic-pattern" x="0" y="0" width="100" height="100" patternUnits="userSpaceOnUse">
              <path d="M50 0 L60 20 L80 20 L65 35 L70 55 L50 45 L30 55 L35 35 L20 20 L40 20 Z" 
                    fill="white" opacity="0.3"/>
              <circle cx="50" cy="50" r="15" fill="none" stroke="white" strokeWidth="1"/>
            </pattern>
          </defs>
          <rect width="100%" height="100%" fill="url(#islamic-pattern)"/>
        </svg>
      </div>

      {/* Content */}
      <div className="relative z-10 flex flex-col items-center justify-between h-full w-full max-w-md mx-auto">
        {/* Header */}
        <div className="text-center space-y-2">
          <div className="w-12 h-12 mx-auto mb-2 bg-white/10 rounded-full flex items-center justify-center backdrop-blur-sm">
            <span className="text-2xl">☪️</span>
          </div>
          <h2 className="text-white/90 text-sm tracking-wide">HESN - Your Spiritual Fortress</h2>
        </div>

        {/* Main Content */}
        <div className="flex-1 flex flex-col items-center justify-center space-y-8 w-full my-8">
          {/* Surah Header */}
          <h1 className="text-white text-xl text-center flex items-center gap-2">
            <span>☪️</span>
            <span>QURAN - {surah} ({verseNumber})</span>
          </h1>

          {/* Arabic Text */}
          <div className="text-center px-4">
            <p 
              className="text-white text-5xl leading-[1.8] tracking-wide"
              style={{ 
                fontFamily: 'serif',
                direction: 'rtl',
                textShadow: '0 2px 10px rgba(0,0,0,0.3)'
              }}
            >
              {arabicText}
            </p>
          </div>

          {/* Transliteration */}
          <p className="text-white/80 text-center italic px-6">
            {transliteration}
          </p>

          {/* Translation */}
          <p className="text-white text-center px-6 text-lg leading-relaxed">
            "{translation}"
          </p>

          {/* Badge */}
          <div className="bg-white/10 backdrop-blur-sm px-6 py-2 rounded-full border border-white/20">
            <span className="text-white text-sm">{badgeIcon} {badge}</span>
          </div>

          {/* Timer */}
          <TimerProgress duration={duration} color={timerColor} onComplete={onContinue} />
        </div>

        {/* Bottom Section */}
        <div className="w-full space-y-4">
          <ActionButtons onClose={onClose} onContinue={onContinue} />
          <AdBanner />
        </div>
      </div>
    </div>
  );
}
