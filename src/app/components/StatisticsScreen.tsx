import { ArrowLeft, Flame } from "lucide-react";
import { FortressIcon, IslamicPattern } from "./";

export function StatisticsScreen({ onBack }: { onBack: () => void }) {
  const dailyData = [
    { day: "Mon", value: 45 },
    { day: "Tue", value: 65 },
    { day: "Wed", value: 80 },
    { day: "Thu", value: 60 },
    { day: "Fri", value: 90 },
    { day: "Sat", value: 55 },
    { day: "Sun", value: 70 },
  ];

  const contentBreakdown = [
    { type: "Quran", count: 15, icon: "📖", color: "#0D7C66" },
    { type: "Hadith", count: 6, icon: "✨", color: "#41B3A3" },
    { type: "Wisdom", count: 3, icon: "💡", color: "#D4AF37" },
  ];

  return (
    <div className="min-h-screen w-full bg-[#0A1128] text-white relative overflow-hidden">
      <IslamicPattern className="text-[#0D7C66]" opacity={0.03} />
      
      <div className="max-w-md mx-auto relative z-10">
        {/* Header */}
        <div className="flex items-center gap-4 p-6 border-b border-white/10">
          <button 
            onClick={onBack}
            className="p-2 hover:bg-white/5 rounded-lg transition-colors"
          >
            <ArrowLeft size={24} />
          </button>
          <div className="flex items-center gap-2">
            <FortressIcon size={24} className="text-[#0D7C66]" />
            <h1 className="text-xl">Your Fortress This Week</h1>
          </div>
        </div>
        
        <div className="p-6 space-y-6">
          {/* Main Progress Circle */}
          <div className="bg-gradient-to-br from-white/5 to-white/[0.02] rounded-2xl p-8 border border-white/10 relative overflow-hidden">
            {/* Islamic geometric pattern in background */}
            <svg className="absolute inset-0 w-full h-full opacity-5" viewBox="0 0 200 200">
              <defs>
                <pattern id="stats-pattern" x="0" y="0" width="40" height="40" patternUnits="userSpaceOnUse">
                  <path d="M 20 0 L 24 16 L 40 20 L 24 24 L 20 40 L 16 24 L 0 20 L 16 16 Z" fill="currentColor" className="text-[#0D7C66]"/>
                </pattern>
              </defs>
              <rect width="200" height="200" fill="url(#stats-pattern)"/>
            </svg>
            
            <div className="flex flex-col items-center relative z-10">
              <div className="relative">
                {/* Circle progress */}
                <svg className="w-48 h-48 -rotate-90" viewBox="0 0 200 200">
                  <circle
                    cx="100"
                    cy="100"
                    r="85"
                    fill="none"
                    stroke="rgba(255,255,255,0.1)"
                    strokeWidth="12"
                  />
                  <circle
                    cx="100"
                    cy="100"
                    r="85"
                    fill="none"
                    stroke="url(#gradient)"
                    strokeWidth="12"
                    strokeDasharray="534.07"
                    strokeDashoffset="176.04"
                    strokeLinecap="round"
                  />
                  <defs>
                    <linearGradient id="gradient" x1="0%" y1="0%" x2="100%" y2="100%">
                      <stop offset="0%" stopColor="#D4AF37" />
                      <stop offset="50%" stopColor="#0D7C66" />
                      <stop offset="100%" stopColor="#41B3A3" />
                    </linearGradient>
                  </defs>
                </svg>
                
                <div className="absolute inset-0 flex flex-col items-center justify-center">
                  <div className="text-5xl mb-1">67%</div>
                  <div className="text-sm text-[#B8C5D6]">Close Rate</div>
                </div>
              </div>
              
              <p className="text-[#B8C5D6] mt-4 text-center">
                You chose productivity <span className="text-[#D4AF37]">16 out of 24 times</span>
              </p>
            </div>
          </div>
          
          {/* Daily Activity Chart */}
          <div className="bg-gradient-to-br from-white/5 to-white/[0.02] rounded-2xl p-6 border border-white/10">
            <h3 className="text-sm text-[#B8C5D6] mb-6 uppercase tracking-wide">Daily Activity</h3>
            
            <div className="flex items-end justify-between gap-2 h-32">
              {dailyData.map((item, index) => (
                <div key={index} className="flex-1 flex flex-col items-center gap-2">
                  <div className="w-full bg-white/10 rounded-t-lg relative overflow-hidden" style={{ height: `${item.value}%` }}>
                    <div 
                      className="absolute bottom-0 left-0 right-0 bg-gradient-to-t from-[#0D7C66] to-[#41B3A3] rounded-t-lg"
                      style={{ height: '100%' }}
                    />
                  </div>
                  <span className="text-xs text-[#B8C5D6]">{item.day}</span>
                </div>
              ))}
            </div>
          </div>
          
          {/* Content Breakdown */}
          <div className="bg-gradient-to-br from-white/5 to-white/[0.02] rounded-2xl p-6 border border-white/10">
            <h3 className="text-sm text-[#B8C5D6] mb-4 uppercase tracking-wide">Content Breakdown</h3>
            
            <div className="space-y-3">
              {contentBreakdown.map((item, index) => (
                <div key={index} className="flex items-center gap-4">
                  <div 
                    className="w-10 h-10 rounded-lg flex items-center justify-center text-xl"
                    style={{ backgroundColor: `${item.color}20` }}
                  >
                    {item.icon}
                  </div>
                  <div className="flex-1">
                    <div className="flex justify-between items-center mb-1">
                      <span className="text-sm">{item.type}</span>
                      <span className="text-sm" style={{ color: item.color }}>{item.count}</span>
                    </div>
                    <div className="h-1.5 bg-white/10 rounded-full overflow-hidden">
                      <div 
                        className="h-full rounded-full"
                        style={{ 
                          width: `${(item.count / 24) * 100}%`,
                          backgroundColor: item.color
                        }}
                      />
                    </div>
                  </div>
                </div>
              ))}
            </div>
          </div>
          
          {/* Longest Streak Badge */}
          <div className="bg-gradient-to-r from-[#D4AF37]/20 to-[#0D7C66]/20 rounded-2xl p-6 border border-[#D4AF37]/30 flex items-center justify-between">
            <div>
              <p className="text-sm text-[#B8C5D6] mb-1">Longest Streak</p>
              <p className="text-3xl">5 days</p>
            </div>
            <div className="text-5xl">
              <Flame className="text-[#D4AF37]" size={48} />
            </div>
          </div>
          
          {/* Encouragement */}
          <div className="text-center py-4">
            <p className="text-[#B8C5D6] italic">
              "Every choice to close the app strengthens your fortress"
            </p>
          </div>
        </div>
      </div>
    </div>
  );
}
