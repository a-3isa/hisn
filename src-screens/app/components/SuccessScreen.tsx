import React, { useEffect } from 'react';

interface SuccessScreenProps {
  onClose: () => void;
}

export function SuccessScreen({ onClose }: SuccessScreenProps) {
  useEffect(() => {
    const timer = setTimeout(() => {
      onClose();
    }, 3000);

    return () => clearTimeout(timer);
  }, [onClose]);

  const suggestions = [
    { icon: '📖', text: 'Read one page of Quran' },
    { icon: '🤲', text: 'Make a dua' },
    { icon: '🚶', text: 'Take a mindful walk' },
    { icon: '☕', text: 'Drink water mindfully' }
  ];

  return (
    <div className="min-h-screen bg-gradient-to-br from-[#0D7C66] via-[#2a9d8f] to-[#41B3A3] flex flex-col items-center justify-center py-12 px-6 relative overflow-hidden">
      {/* Background Confetti Pattern */}
      <div className="absolute inset-0 overflow-hidden">
        {[...Array(20)].map((_, i) => (
          <div
            key={i}
            className="absolute animate-pulse"
            style={{
              width: Math.random() * 8 + 4 + 'px',
              height: Math.random() * 8 + 4 + 'px',
              backgroundColor: ['#FFD700', '#FFA500', '#FF6B6B', '#4ECDC4', '#95E1D3'][Math.floor(Math.random() * 5)],
              top: Math.random() * 100 + '%',
              left: Math.random() * 100 + '%',
              opacity: Math.random() * 0.3 + 0.1,
              borderRadius: Math.random() > 0.5 ? '50%' : '0',
              animationDelay: Math.random() * 2 + 's',
              animationDuration: Math.random() * 3 + 2 + 's'
            }}
          />
        ))}
        
        {/* Light rays */}
        <div className="absolute inset-0 bg-gradient-to-b from-yellow-200/10 via-transparent to-transparent"></div>
      </div>

      {/* Content */}
      <div className="relative z-10 flex flex-col items-center space-y-8 w-full max-w-md mx-auto">
        {/* Star */}
        <div className="text-8xl animate-bounce">✨</div>

        {/* Headline */}
        <div className="text-center space-y-3">
          <h1 className="text-white text-3xl">
            🌟 Masha'Allah! Excellent Choice
          </h1>
          <p 
            className="text-white/90 text-xl"
            style={{ fontFamily: 'Georgia, serif' }}
          >
            May Allah bless your discipline
          </p>
        </div>

        {/* Suggestions Card */}
        <div className="bg-white/95 backdrop-blur-sm rounded-3xl p-8 w-full shadow-2xl">
          <h2 className="text-gray-800 text-center mb-6">
            Instead, you could:
          </h2>
          <div className="space-y-4">
            {suggestions.map((suggestion, index) => (
              <div
                key={index}
                className="flex items-center gap-4 bg-emerald-50 rounded-xl p-4 border border-emerald-100 hover:bg-emerald-100 transition-colors"
              >
                <span className="text-3xl">{suggestion.icon}</span>
                <span className="text-gray-700">{suggestion.text}</span>
              </div>
            ))}
          </div>
        </div>

        {/* Auto-dismiss note */}
        <p className="text-white/80 text-sm text-center animate-pulse">
          Closing in 3 seconds...
        </p>
      </div>
    </div>
  );
}
