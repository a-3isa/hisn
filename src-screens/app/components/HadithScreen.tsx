import React from 'react';
import { TimerProgress } from './TimerProgress';
import { ActionButtons } from './ActionButtons';
import { AdBanner } from './AdBanner';

interface HadithScreenProps {
  source: string;
  arabicText: string;
  translation: string;
  badge: string;
  badgeIcon: string;
  reference: string;
  duration: number;
  onClose: () => void;
  onContinue: () => void;
}

export function HadithScreen({
  source,
  arabicText,
  translation,
  badge,
  badgeIcon,
  reference,
  duration,
  onClose,
  onContinue
}: HadithScreenProps) {
  return (
    <div className="min-h-screen bg-gradient-to-b from-[#0A1128] via-[#1a2744] to-[#0A1128] flex flex-col items-center justify-between py-8 px-6 relative overflow-hidden">
      {/* Background Pattern */}
      <div className="absolute inset-0 opacity-5">
        <svg className="w-full h-full" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <pattern id="hexagon-pattern" x="0" y="0" width="50" height="43.4" patternUnits="userSpaceOnUse">
              <path d="M25 0 L50 12.5 L50 37.5 L25 50 L0 37.5 L0 12.5 Z" 
                    fill="none" stroke="white" strokeWidth="0.5"/>
            </pattern>
          </defs>
          <rect width="100%" height="100%" fill="url(#hexagon-pattern)"/>
        </svg>
      </div>

      {/* Content */}
      <div className="relative z-10 flex flex-col items-center justify-between h-full w-full max-w-md mx-auto">
        {/* Header */}
        <div className="text-center space-y-2">
          <div className="w-12 h-12 mx-auto mb-2 bg-emerald-700/30 rounded-full flex items-center justify-center backdrop-blur-sm border border-emerald-500/30">
            <span className="text-2xl">📿</span>
          </div>
          <h2 className="text-white/90 text-sm tracking-wide">HESN</h2>
        </div>

        {/* Main Content */}
        <div className="flex-1 flex flex-col items-center justify-center space-y-6 w-full my-8">
          {/* Header */}
          <h1 className="text-white text-xl text-center flex items-center gap-2">
            <span>📿</span>
            <span>HADITH - {source}</span>
          </h1>

          {/* Arabic Text */}
          <div className="text-center px-4">
            <p 
              className="text-white text-4xl leading-[1.8]"
              style={{ 
                fontFamily: 'serif',
                direction: 'rtl',
                textShadow: '0 2px 10px rgba(0,0,0,0.3)'
              }}
            >
              {arabicText}
            </p>
          </div>

          {/* Translation */}
          <div className="bg-emerald-900/20 backdrop-blur-sm px-6 py-6 rounded-2xl border border-emerald-500/20 mx-4">
            <p className="text-white text-center leading-relaxed">
              "{translation}"
            </p>
          </div>

          {/* Reference */}
          <p className="text-white/60 text-center italic text-sm">
            {reference}
          </p>

          {/* Badge */}
          <div className="bg-emerald-700/20 backdrop-blur-sm px-6 py-2 rounded-full border border-emerald-500/30">
            <span className="text-white text-sm">{badgeIcon} {badge}</span>
          </div>

          {/* Timer */}
          <TimerProgress duration={duration} color="#10b981" onComplete={onContinue} />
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
