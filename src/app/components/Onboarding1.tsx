import { ArrowRight } from "lucide-react";

export function Onboarding1({ onNext }: { onNext: () => void }) {
  return (
    <div className="h-screen w-full bg-white flex flex-col items-center justify-between p-8 max-w-md mx-auto">
      {/* Progress dots */}
      <div className="flex gap-2 pt-8">
        <div className="w-8 h-2 rounded-full bg-[#0D7C66]" />
        <div className="w-2 h-2 rounded-full bg-gray-300" />
        <div className="w-2 h-2 rounded-full bg-gray-300" />
      </div>
      
      {/* Illustration */}
      <div className="flex-1 flex items-center justify-center">
        <svg width="280" height="280" viewBox="0 0 280 280" fill="none" xmlns="http://www.w3.org/2000/svg">
          {/* Person */}
          <circle cx="140" cy="80" r="28" fill="#0D7C66" opacity="0.2"/>
          <circle cx="140" cy="75" r="22" fill="#FFD7BE"/>
          <path d="M 110 110 Q 140 95 170 110 L 170 180 Q 170 190 160 190 L 120 190 Q 110 190 110 180 Z" fill="#0D7C66"/>
          
          {/* Phone in hand */}
          <rect x="155" y="130" width="35" height="60" rx="4" fill="#1a1a1a"/>
          <rect x="160" y="135" width="25" height="45" rx="2" fill="#4A90E2"/>
          <circle cx="172.5" cy="185" r="3" fill="#ffffff" opacity="0.3"/>
          
          {/* Thought bubble */}
          <circle cx="90" cy="60" r="35" fill="#F0F4F8"/>
          <circle cx="110" cy="75" r="22" fill="#F0F4F8"/>
          <circle cx="120" cy="85" r="8" fill="#F0F4F8"/>
          <circle cx="125" cy="95" r="4" fill="#F0F4F8"/>
          
          {/* Quran in thought bubble */}
          <g transform="translate(90, 60)">
            <rect x="-20" y="-12" width="18" height="24" rx="2" fill="#0D7C66"/>
            <rect x="2" y="-12" width="18" height="24" rx="2" fill="#0D7C66"/>
            <rect x="-1" y="-12" width="3" height="24" fill="#D4AF37"/>
            <line x1="-15" y1="-5" x2="-5" y2="-5" stroke="white" strokeWidth="1.5"/>
            <line x1="-15" y1="0" x2="-5" y2="0" stroke="white" strokeWidth="1.5"/>
            <line x1="-15" y1="5" x2="-5" y2="5" stroke="white" strokeWidth="1.5"/>
            <line x1="7" y1="-5" x2="15" y2="-5" stroke="white" strokeWidth="1.5"/>
            <line x1="7" y1="0" x2="15" y2="0" stroke="white" strokeWidth="1.5"/>
            <line x1="7" y1="5" x2="15" y2="5" stroke="white" strokeWidth="1.5"/>
          </g>
          
          {/* Islamic pattern accent */}
          <g opacity="0.1" fill="#0D7C66">
            <circle cx="40" cy="200" r="4"/>
            <circle cx="240" cy="100" r="4"/>
            <circle cx="60" cy="160" r="3"/>
            <circle cx="220" cy="180" r="3"/>
          </g>
        </svg>
      </div>
      
      {/* Content */}
      <div className="text-center space-y-4 mb-8">
        <h2 className="text-3xl text-gray-900">Transform Every Scroll Into Growth</h2>
        <p className="text-gray-600 text-lg leading-relaxed">
          Every time you open distracting apps, see beautiful Quran verses, Hadith, and wisdom instead.
        </p>
      </div>
      
      {/* Next button */}
      <button
        onClick={onNext}
        className="w-full bg-[#0D7C66] text-white py-4 rounded-xl flex items-center justify-center gap-2 hover:bg-[#0a5f4f] transition-colors"
      >
        <span>Next</span>
        <ArrowRight size={20} />
      </button>
    </div>
  );
}
