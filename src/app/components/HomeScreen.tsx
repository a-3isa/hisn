import { FortressIcon, IslamicPattern, CornerPattern } from "./";
import { Settings, TrendingUp, Plus } from "lucide-react";

export function HomeScreen({ 
  onSettings, 
  onStats, 
  onAddApps 
}: { 
  onSettings: () => void; 
  onStats: () => void; 
  onAddApps: () => void;
}) {
  const protectedApps = [
    { name: "Instagram", color: "#E4405F", icon: "📷" },
    { name: "TikTok", color: "#000000", icon: "🎵" },
    { name: "Gaming", color: "#7289DA", icon: "🎮" },
  ];

  return (
    <div className="min-h-screen w-full bg-[#0A1128] text-white relative overflow-hidden">
      {/* Background pattern */}
      <IslamicPattern className="text-[#0D7C66]" opacity={0.03} />
      <CornerPattern position="top-left" className="text-[#0D7C66]" />
      <CornerPattern position="bottom-right" className="text-[#0D7C66]" />
      
      <div className="max-w-md mx-auto p-6 pb-8 relative z-10">
        {/* Header */}
        <div className="flex items-center justify-between mb-8">
          <div className="flex items-center gap-3">
            <FortressIcon size={40} className="text-[#0D7C66]" />
            <div>
              <h1 className="text-xl tracking-wider">HESN</h1>
              <p className="text-sm text-[#D4AF37]" dir="rtl">حصن</p>
            </div>
          </div>
          
          <div className="flex gap-3">
            <button 
              onClick={onStats}
              className="p-2 rounded-lg bg-white/5 hover:bg-white/10 transition-colors"
            >
              <TrendingUp size={20} className="text-[#0D7C66]" />
            </button>
            <button 
              onClick={onSettings}
              className="p-2 rounded-lg bg-white/5 hover:bg-white/10 transition-colors"
            >
              <Settings size={20} className="text-[#B8C5D6]" />
            </button>
          </div>
        </div>
        
        {/* Weekly Progress Card */}
        <div className="bg-gradient-to-br from-[#0D7C66]/20 to-[#41B3A3]/10 rounded-2xl p-6 mb-8 border border-[#0D7C66]/30 backdrop-blur-sm">
          <h2 className="text-lg mb-4 text-[#B8C5D6]">This Week</h2>
          
          <div className="space-y-4">
            {/* Interruptions */}
            <div>
              <div className="flex justify-between items-center mb-2">
                <span className="text-sm text-[#B8C5D6]">Interruptions</span>
                <span className="text-2xl">24</span>
              </div>
              <div className="h-2 bg-white/10 rounded-full overflow-hidden">
                <div className="h-full bg-[#0D7C66] rounded-full" style={{ width: '85%' }} />
              </div>
            </div>
            
            {/* Close Rate */}
            <div>
              <div className="flex justify-between items-center mb-2">
                <span className="text-sm text-[#B8C5D6]">Chose to close app</span>
                <span className="text-2xl text-[#D4AF37]">16 <span className="text-sm text-[#B8C5D6]">(67%)</span></span>
              </div>
              <div className="h-2 bg-white/10 rounded-full overflow-hidden">
                <div className="h-full bg-gradient-to-r from-[#D4AF37] to-[#0D7C66] rounded-full" style={{ width: '67%' }} />
              </div>
            </div>
            
            {/* Verses Read */}
            <div>
              <div className="flex justify-between items-center mb-2">
                <span className="text-sm text-[#B8C5D6]">Verses read</span>
                <span className="text-2xl">24</span>
              </div>
              <div className="h-2 bg-white/10 rounded-full overflow-hidden">
                <div className="h-full bg-[#41B3A3] rounded-full" style={{ width: '90%' }} />
              </div>
            </div>
          </div>
        </div>
        
        {/* Protected Apps Section */}
        <div className="mb-6">
          <h3 className="text-sm text-[#B8C5D6] mb-4 uppercase tracking-wide">Protected Apps</h3>
          
          <div className="grid grid-cols-3 gap-4 mb-6">
            {protectedApps.map((app, index) => (
              <div 
                key={index}
                className="aspect-square bg-gradient-to-br from-white/10 to-white/5 rounded-2xl p-4 flex flex-col items-center justify-center gap-2 border border-[#0D7C66]/20 relative overflow-hidden group"
              >
                {/* Glow effect */}
                <div className="absolute inset-0 bg-[#0D7C66] opacity-0 group-hover:opacity-10 blur-xl transition-opacity" />
                
                <div 
                  className="text-4xl w-14 h-14 rounded-xl flex items-center justify-center relative z-10"
                  style={{ backgroundColor: app.color }}
                >
                  {app.icon}
                </div>
                <span className="text-xs text-center text-[#B8C5D6] relative z-10">{app.name}</span>
              </div>
            ))}
          </div>
        </div>
        
        {/* Add More Apps Button */}
        <button
          onClick={onAddApps}
          className="w-full bg-gradient-to-r from-[#0D7C66] to-[#41B3A3] text-white py-4 rounded-xl flex items-center justify-center gap-2 hover:shadow-lg hover:shadow-[#0D7C66]/30 transition-all"
        >
          <Plus size={20} />
          <span>Add More Apps</span>
        </button>
        
        {/* Bottom tagline */}
        <p className="text-center text-[#B8C5D6]/50 text-xs mt-6">
          Building your spiritual fortress, one choice at a time
        </p>
      </div>
    </div>
  );
}
