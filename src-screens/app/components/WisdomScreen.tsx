import React from 'react';
import { TimerProgress } from './TimerProgress';
import { ActionButtons } from './ActionButtons';
import { AdBanner } from './AdBanner';

interface WisdomScreenProps {
  quote: string;
  author: string;
  badge: string;
  badgeIcon: string;
  duration: number;
  onClose: () => void;
  onContinue: () => void;
}

export function WisdomScreen({
  quote,
  author,
  badge,
  badgeIcon,
  duration,
  onClose,
  onContinue
}: WisdomScreenProps) {
  return (
    <div className="min-h-screen bg-gradient-to-b from-[#0f1729] via-[#050a1a] to-black flex flex-col items-center justify-between py-8 px-6 relative overflow-hidden">
      {/* Background Stars and Moon */}
      <div className="absolute inset-0 overflow-hidden">
        {/* Crescent Moon */}
        <div className="absolute top-20 right-10 w-16 h-16 rounded-full bg-gradient-to-br from-yellow-200 to-yellow-300 opacity-20"
             style={{ clipPath: 'circle(50% at 60% 50%)' }}></div>
        
        {/* Stars */}
        {[...Array(30)].map((_, i) => (
          <div
            key={i}
            className="absolute bg-white rounded-full animate-pulse"
            style={{
              width: Math.random() * 3 + 1 + 'px',
              height: Math.random() * 3 + 1 + 'px',
              top: Math.random() * 100 + '%',
              left: Math.random() * 100 + '%',
              opacity: Math.random() * 0.5 + 0.2,
              animationDelay: Math.random() * 3 + 's',
              animationDuration: Math.random() * 2 + 2 + 's'
            }}
          />
        ))}
      </div>

      {/* Content */}
      <div className="relative z-10 flex flex-col items-center justify-between h-full w-full max-w-md mx-auto">
        {/* Header */}
        <div className="text-center space-y-2">
          <div className="w-12 h-12 mx-auto mb-2 bg-blue-900/30 rounded-full flex items-center justify-center backdrop-blur-sm border border-blue-500/20">
            <span className="text-2xl">💭</span>
          </div>
          <h2 className="text-white/90 text-sm tracking-wide">HESN</h2>
        </div>

        {/* Main Content */}
        <div className="flex-1 flex flex-col items-center justify-center space-y-8 w-full my-8">
          {/* Header */}
          <h1 className="text-white text-xl text-center flex items-center gap-2">
            <span>💭</span>
            <span>WISDOM</span>
          </h1>

          {/* Quote */}
          <div className="text-center px-6 space-y-4">
            <div className="text-blue-300/40 text-6xl leading-none">"</div>
            <p className="text-white text-2xl leading-relaxed -mt-8" style={{ fontFamily: 'Georgia, serif' }}>
              {quote}
            </p>
            <div className="text-blue-300/40 text-6xl leading-none text-right -mt-4">"</div>
          </div>

          {/* Author */}
          <p className="text-white/70 text-center italic">
            {author}
          </p>

          {/* Badge */}
          <div className="bg-blue-900/20 backdrop-blur-sm px-6 py-2 rounded-full border border-blue-500/20">
            <span className="text-white text-sm">{badgeIcon} {badge}</span>
          </div>

          {/* Timer */}
          <TimerProgress duration={duration} color="#3b82f6" onComplete={onContinue} />
        </div>

        {/* Bottom Section */}
        <div className="w-full space-y-4">
          <ActionButtons onClose={onClose} onContinue={onContinue} />
          <div className="text-center text-white/50 text-xs pb-2">Easy on eyes for night viewing</div>
        </div>
      </div>
    </div>
  );
}
