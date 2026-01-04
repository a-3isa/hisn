// Hesn App Icon - Minimalist fortress/shield with Quran book
export function AppIcon({ size = 1024 }: { size?: number }) {
  return (
    <svg 
      width={size} 
      height={size} 
      viewBox="0 0 1024 1024" 
      fill="none" 
      xmlns="http://www.w3.org/2000/svg"
    >
      {/* Background */}
      <rect width="1024" height="1024" fill="white"/>
      
      {/* Fortress Shield - Main shape */}
      <path 
        d="M512 150 L750 250 L750 450 Q750 700 512 850 Q274 700 274 450 L274 250 Z" 
        fill="#0D7C66"
        stroke="#0D7C66"
        strokeWidth="2"
      />
      
      {/* Inner shield detail */}
      <path 
        d="M512 200 L700 280 L700 450 Q700 660 512 780 Q324 660 324 450 L324 280 Z" 
        fill="#ffffff"
        fillOpacity="0.15"
      />
      
      {/* Open Quran book in center */}
      <g transform="translate(512, 480)">
        {/* Left page */}
        <rect 
          x="-140" 
          y="-100" 
          width="130" 
          height="180" 
          rx="4" 
          fill="white"
        />
        {/* Right page */}
        <rect 
          x="10" 
          y="-100" 
          width="130" 
          height="180" 
          rx="4" 
          fill="white"
        />
        
        {/* Book binding/center */}
        <rect 
          x="-5" 
          y="-100" 
          width="10" 
          height="180" 
          fill="#D4AF37"
        />
        
        {/* Arabic text lines on left page */}
        <line x1="-120" y1="-70" x2="-30" y2="-70" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="-120" y1="-40" x2="-30" y2="-40" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="-120" y1="-10" x2="-30" y2="-10" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="-120" y1="20" x2="-30" y2="20" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="-120" y1="50" x2="-60" y2="50" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        
        {/* Arabic text lines on right page */}
        <line x1="30" y1="-70" x2="120" y2="-70" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="30" y1="-40" x2="120" y2="-40" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="30" y1="-10" x2="120" y2="-10" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="30" y1="20" x2="120" y2="20" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
        <line x1="60" y1="50" x2="120" y2="50" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
      </g>
      
      {/* Geometric pattern accent - top */}
      <circle cx="512" cy="220" r="12" fill="#D4AF37" opacity="0.8"/>
      <circle cx="480" cy="240" r="6" fill="#D4AF37" opacity="0.5"/>
      <circle cx="544" cy="240" r="6" fill="#D4AF37" opacity="0.5"/>
    </svg>
  );
}

// Simplified logo version for use in app
export function FortressIcon({ size = 48, className = "" }: { size?: number; className?: string }) {
  return (
    <svg 
      width={size} 
      height={size} 
      viewBox="0 0 100 100" 
      fill="none" 
      className={className}
      xmlns="http://www.w3.org/2000/svg"
    >
      {/* Fortress Shield */}
      <path 
        d="M50 10 L80 20 L80 45 Q80 70 50 90 Q20 70 20 45 L20 20 Z" 
        fill="currentColor"
      />
      
      {/* Inner detail */}
      <path 
        d="M50 20 L72 28 L72 45 Q72 65 50 80 Q28 65 28 45 L28 28 Z" 
        fill="white"
        fillOpacity="0.2"
      />
      
      {/* Center book accent */}
      <rect x="43" y="40" width="14" height="20" rx="1" fill="white" fillOpacity="0.9"/>
      <rect x="48" y="40" width="4" height="20" fill="#D4AF37"/>
    </svg>
  );
}
