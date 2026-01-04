// Subtle Islamic geometric pattern component
export function IslamicPattern({ className = "", opacity = 0.05 }: { className?: string; opacity?: number }) {
  return (
    <div className={`absolute inset-0 overflow-hidden pointer-events-none ${className}`} style={{ opacity }}>
      <svg className="w-full h-full" xmlns="http://www.w3.org/2000/svg">
        <defs>
          <pattern id="islamic-pattern" x="0" y="0" width="100" height="100" patternUnits="userSpaceOnUse">
            {/* 8-pointed star pattern */}
            <g transform="translate(50, 50)">
              <path 
                d="M 0,-30 L 7,-7 L 30,0 L 7,7 L 0,30 L -7,7 L -30,0 L -7,-7 Z" 
                fill="currentColor"
                stroke="currentColor"
                strokeWidth="0.5"
              />
              <circle cx="0" cy="0" r="3" fill="currentColor"/>
            </g>
            
            {/* Corner accents */}
            <circle cx="0" cy="0" r="2" fill="currentColor"/>
            <circle cx="100" cy="0" r="2" fill="currentColor"/>
            <circle cx="0" cy="100" r="2" fill="currentColor"/>
            <circle cx="100" cy="100" r="2" fill="currentColor"/>
          </pattern>
        </defs>
        <rect width="100%" height="100%" fill="url(#islamic-pattern)" />
      </svg>
    </div>
  );
}

// Corner accent pattern
export function CornerPattern({ position = "top-left", className = "" }: { position?: "top-left" | "top-right" | "bottom-left" | "bottom-right"; className?: string }) {
  const positionClasses = {
    "top-left": "top-0 left-0",
    "top-right": "top-0 right-0 rotate-90",
    "bottom-left": "bottom-0 left-0 -rotate-90",
    "bottom-right": "bottom-0 right-0 rotate-180"
  };

  return (
    <div className={`absolute ${positionClasses[position]} pointer-events-none ${className}`}>
      <svg width="120" height="120" viewBox="0 0 120 120" fill="none" xmlns="http://www.w3.org/2000/svg">
        <g opacity="0.1">
          <path d="M 0 0 L 60 0 L 0 60 Z" fill="currentColor"/>
          <circle cx="20" cy="20" r="8" fill="none" stroke="currentColor" strokeWidth="1"/>
          <circle cx="40" cy="40" r="12" fill="none" stroke="currentColor" strokeWidth="1"/>
          <path d="M 10 10 L 30 10 L 10 30 Z" fill="currentColor" opacity="0.5"/>
        </g>
      </svg>
    </div>
  );
}
