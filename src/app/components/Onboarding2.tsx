import { ArrowRight, ArrowLeft } from "lucide-react";

export function Onboarding2({ onNext, onBack }: { onNext: () => void; onBack: () => void }) {
  return (
    <div className="h-screen w-full bg-gradient-to-br from-white to-[#F0FDF4] flex flex-col items-center justify-between p-8 max-w-md mx-auto relative overflow-hidden">
      {/* Subtle pattern */}
      <div className="absolute inset-0 opacity-5">
        <svg width="100%" height="100%" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <pattern id="onboarding-pattern" x="0" y="0" width="60" height="60" patternUnits="userSpaceOnUse">
              <circle cx="30" cy="30" r="2" fill="#0D7C66"/>
            </pattern>
          </defs>
          <rect width="100%" height="100%" fill="url(#onboarding-pattern)"/>
        </svg>
      </div>
      
      {/* Progress dots */}
      <div className="flex gap-2 pt-8 z-10">
        <div className="w-2 h-2 rounded-full bg-gray-400" />
        <div className="w-8 h-2 rounded-full bg-[#0D7C66]" />
        <div className="w-2 h-2 rounded-full bg-gray-300" />
      </div>
      
      {/* Illustration */}
      <div className="flex-1 flex items-center justify-center z-10">
        <svg width="280" height="280" viewBox="0 0 280 280" fill="none" xmlns="http://www.w3.org/2000/svg">
          {/* Person at center */}
          <g transform="translate(140, 140)">
            <circle cx="0" cy="-40" r="24" fill="#FFD7BE"/>
            <path d="M -20 -20 Q 0 -30 20 -20 L 20 20 Q 20 30 10 30 L -10 30 Q -20 30 -20 20 Z" fill="#41B3A3"/>
          </g>
          
          {/* Left path - productivity */}
          <g transform="translate(50, 140)">
            {/* Path arrow */}
            <path d="M 0 0 Q -20 -40 -30 -80" stroke="#0D7C66" strokeWidth="4" strokeDasharray="6 4" fill="none" strokeLinecap="round"/>
            <path d="M -30 -80 L -25 -70 L -35 -75 Z" fill="#0D7C66"/>
            
            {/* Book icon */}
            <g transform="translate(-30, -110)">
              <rect x="-12" y="-8" width="24" height="16" rx="2" fill="#0D7C66"/>
              <line x1="-8" y1="-4" x2="8" y2="-4" stroke="white" strokeWidth="1.5"/>
              <line x1="-8" y1="0" x2="8" y2="0" stroke="white" strokeWidth="1.5"/>
              <line x1="-8" y1="4" x2="4" y2="4" stroke="white" strokeWidth="1.5"/>
            </g>
            
            {/* Sparkles */}
            <circle cx="-15" cy="-90" r="3" fill="#D4AF37"/>
            <circle cx="-40" cy="-100" r="2" fill="#D4AF37"/>
          </g>
          
          {/* Right path - distraction */}
          <g transform="translate(230, 140)">
            {/* Path arrow */}
            <path d="M 0 0 Q 20 -40 30 -80" stroke="#9CA3AF" strokeWidth="4" strokeDasharray="6 4" fill="none" strokeLinecap="round"/>
            <path d="M 30 -80 L 25 -70 L 35 -75 Z" fill="#9CA3AF"/>
            
            {/* Phone icon */}
            <g transform="translate(30, -110)">
              <rect x="-10" y="-14" width="20" height="28" rx="3" fill="#4A4A4A"/>
              <rect x="-7" y="-11" width="14" height="20" rx="1" fill="#60A5FA"/>
              <circle cx="0" cy="11" r="2" fill="#9CA3AF"/>
            </g>
          </g>
          
          {/* Fork in road base */}
          <path d="M 140 180 L 50 220 M 140 180 L 230 220" stroke="#CBD5E1" strokeWidth="8" strokeLinecap="round"/>
        </svg>
      </div>
      
      {/* Content */}
      <div className="text-center space-y-4 mb-8 z-10">
        <h2 className="text-3xl text-gray-900">You Choose Your Path</h2>
        <p className="text-gray-600 text-lg leading-relaxed">
          Close the app and be productive, or continue. No judgment, just mindful awareness.
        </p>
      </div>
      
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
          onClick={onNext}
          className="flex-1 bg-[#0D7C66] text-white py-4 rounded-xl flex items-center justify-center gap-2 hover:bg-[#0a5f4f] transition-colors"
        >
          <span>Next</span>
          <ArrowRight size={20} />
        </button>
      </div>
    </div>
  );
}
