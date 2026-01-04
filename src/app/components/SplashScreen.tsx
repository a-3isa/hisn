import { FortressIcon, IslamicPattern } from "./";

export function SplashScreen() {
  return (
    <div className="h-screen w-full bg-gradient-to-b from-[#0A1128] to-black flex items-center justify-center relative overflow-hidden">
      {/* Animated Islamic pattern */}
      <IslamicPattern opacity={0.08} className="text-[#0D7C66] animate-pulse" />
      
      {/* Main content */}
      <div className="z-10 flex flex-col items-center gap-6">
        {/* App Icon */}
        <div className="relative">
          <FortressIcon size={120} className="text-[#0D7C66]" />
          
          {/* Subtle glow effect */}
          <div className="absolute inset-0 bg-[#0D7C66] blur-3xl opacity-20 animate-pulse" />
        </div>
        
        {/* App Name */}
        <div className="text-center space-y-2">
          <h1 className="text-5xl tracking-wider text-white" style={{ fontFamily: 'system-ui, sans-serif' }}>HESN</h1>
          
          {/* Arabic name */}
          <p className="text-4xl text-[#D4AF37]" dir="rtl" style={{ fontFamily: 'serif' }}>حصن</p>
        </div>
        
        {/* Tagline */}
        <p className="text-[#B8C5D6] text-lg">Your Spiritual Fortress</p>
        
        {/* Loading indicator */}
        <div className="mt-8">
          <svg className="w-16 h-16 -rotate-90" viewBox="0 0 64 64">
            <circle 
              cx="32" 
              cy="32" 
              r="28" 
              fill="none" 
              stroke="#1a2238" 
              strokeWidth="4"
            />
            <circle 
              cx="32" 
              cy="32" 
              r="28" 
              fill="none" 
              stroke="#D4AF37" 
              strokeWidth="4"
              strokeDasharray="175.929"
              strokeDashoffset="44"
              strokeLinecap="round"
              className="animate-spin"
              style={{ animationDuration: '2s' }}
            />
          </svg>
        </div>
      </div>
      
      {/* Bottom accent */}
      <div className="absolute bottom-0 left-0 right-0 h-1 bg-gradient-to-r from-transparent via-[#0D7C66] to-transparent opacity-30" />
    </div>
  );
}
