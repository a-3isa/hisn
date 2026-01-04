import { ArrowLeft, Sparkles } from "lucide-react";

export function Onboarding3({ onGetStarted, onBack }: { onGetStarted: () => void; onBack: () => void }) {
  return (
    <div className="h-screen w-full bg-gradient-to-br from-[#F0FDF4] to-[#FEF3C7] flex flex-col items-center justify-between p-8 max-w-md mx-auto relative overflow-hidden">
      {/* Celebration particles */}
      <div className="absolute inset-0 pointer-events-none">
        <div className="absolute top-20 left-10 w-2 h-2 bg-[#D4AF37] rounded-full animate-pulse" />
        <div className="absolute top-40 right-16 w-3 h-3 bg-[#0D7C66] rounded-full animate-pulse" style={{ animationDelay: '0.5s' }} />
        <div className="absolute bottom-40 left-20 w-2 h-2 bg-[#D4AF37] rounded-full animate-pulse" style={{ animationDelay: '1s' }} />
        <div className="absolute top-60 right-24 w-2 h-2 bg-[#0D7C66] rounded-full animate-pulse" style={{ animationDelay: '1.5s' }} />
      </div>
      
      {/* Progress dots */}
      <div className="flex gap-2 pt-8 z-10">
        <div className="w-2 h-2 rounded-full bg-gray-400" />
        <div className="w-2 h-2 rounded-full bg-gray-400" />
        <div className="w-8 h-2 rounded-full bg-[#0D7C66]" />
      </div>
      
      {/* Illustration */}
      <div className="flex-1 flex items-center justify-center z-10">
        <svg width="280" height="280" viewBox="0 0 280 280" fill="none" xmlns="http://www.w3.org/2000/svg">
          {/* Calendar/Chart background */}
          <rect x="40" y="60" width="200" height="160" rx="12" fill="white" stroke="#E5E7EB" strokeWidth="2"/>
          
          {/* Chart grid */}
          <line x1="60" y1="100" x2="220" y2="100" stroke="#F3F4F6" strokeWidth="1"/>
          <line x1="60" y1="130" x2="220" y2="130" stroke="#F3F4F6" strokeWidth="1"/>
          <line x1="60" y1="160" x2="220" y2="160" stroke="#F3F4F6" strokeWidth="1"/>
          <line x1="60" y1="190" x2="220" y2="190" stroke="#F3F4F6" strokeWidth="1"/>
          
          {/* Growth bars */}
          <rect x="70" y="150" width="18" height="40" rx="2" fill="#D1D5DB"/>
          <rect x="95" y="140" width="18" height="50" rx="2" fill="#9CA3AF"/>
          <rect x="120" y="125" width="18" height="65" rx="2" fill="#6B7280"/>
          <rect x="145" y="110" width="18" height="80" rx="2" fill="#41B3A3"/>
          <rect x="170" y="90" width="18" height="100" rx="2" fill="#0D7C66"/>
          <rect x="195" y="70" width="18" height="120" rx="2" fill="#0D7C66"/>
          
          {/* Upward trend arrow */}
          <path d="M 65 155 L 110 125 L 155 100 L 205 65" stroke="#D4AF37" strokeWidth="3" fill="none" strokeLinecap="round" strokeLinejoin="round"/>
          <path d="M 205 65 L 195 70 L 200 80 Z" fill="#D4AF37"/>
          
          {/* Header area */}
          <rect x="40" y="60" width="200" height="30" rx="12" fill="#0D7C66"/>
          <circle cx="60" cy="75" r="4" fill="white" opacity="0.6"/>
          <circle cx="72" cy="75" r="4" fill="white" opacity="0.6"/>
          <circle cx="84" cy="75" r="4" fill="white" opacity="0.6"/>
          
          {/* Success badge */}
          <g transform="translate(220, 50)">
            <circle cx="0" cy="0" r="20" fill="#D4AF37"/>
            <circle cx="0" cy="0" r="16" fill="#FEF3C7"/>
            <text x="0" y="6" textAnchor="middle" fontSize="20" fill="#D4AF37">✓</text>
          </g>
          
          {/* Sparkle effects */}
          <g fill="#D4AF37">
            <path d="M 230 90 L 232 95 L 237 97 L 232 99 L 230 104 L 228 99 L 223 97 L 228 95 Z"/>
            <path d="M 35 190 L 37 195 L 42 197 L 37 199 L 35 204 L 33 199 L 28 197 L 33 195 Z"/>
            <path d="M 245 140 L 247 143 L 250 145 L 247 147 L 245 150 L 243 147 L 240 145 L 243 143 Z"/>
          </g>
        </svg>
      </div>
      
      {/* Content */}
      <div className="text-center space-y-4 mb-8 z-10">
        <h2 className="text-3xl text-gray-900">Watch Yourself Grow</h2>
        <p className="text-gray-600 text-lg leading-relaxed">
          Track your progress, build better habits, strengthen your discipline.
        </p>
      </div>
      
      {/* Skip option */}
      <button
        onClick={onGetStarted}
        className="absolute top-8 right-8 text-gray-500 hover:text-gray-700 text-sm z-20"
      >
        Skip
      </button>
      
      {/* Navigation buttons */}
      <div className="w-full flex gap-3 z-10">
        <button
          onClick={onBack}
          className="flex-1 bg-gray-100 text-gray-700 py-4 rounded-xl flex items-center justify-center gap-2 hover:bg-gray-200 transition-colors"
        >
          <ArrowLeft size={20} />
          <span>Back</span>
        </button>
        <button
          onClick={onGetStarted}
          className="flex-[2] bg-[#0D7C66] text-white py-4 rounded-xl flex items-center justify-center gap-2 hover:bg-[#0a5f4f] transition-colors"
        >
          <Sparkles size={20} />
          <span>Get Started</span>
        </button>
      </div>
    </div>
  );
}
