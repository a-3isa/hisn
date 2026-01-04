import { ArrowLeft, Search, Check } from "lucide-react";
import { useState } from "react";
import { CornerPattern } from "./";

export function AppSelectionScreen({ onBack, onSave }: { onBack: () => void; onSave: () => void }) {
  const [selectedApps, setSelectedApps] = useState<string[]>(["Instagram", "TikTok", "Gaming"]);
  const [searchQuery, setSearchQuery] = useState("");

  const availableApps = [
    { name: "Instagram", color: "#E4405F", icon: "📷" },
    { name: "TikTok", color: "#000000", icon: "🎵" },
    { name: "Gaming", color: "#7289DA", icon: "🎮" },
    { name: "Twitter", color: "#1DA1F2", icon: "🐦" },
    { name: "YouTube", color: "#FF0000", icon: "📺" },
    { name: "Facebook", color: "#1877F2", icon: "👍" },
    { name: "Snapchat", color: "#FFFC00", icon: "👻" },
    { name: "Reddit", color: "#FF4500", icon: "🤖" },
    { name: "Netflix", color: "#E50914", icon: "🎬" },
    { name: "Twitch", color: "#9146FF", icon: "🎮" },
    { name: "Discord", color: "#5865F2", icon: "💬" },
    { name: "WhatsApp", color: "#25D366", icon: "💬" },
    { name: "Telegram", color: "#0088cc", icon: "✈️" },
    { name: "Spotify", color: "#1DB954", icon: "🎵" },
    { name: "Pinterest", color: "#E60023", icon: "📌" },
    { name: "LinkedIn", color: "#0A66C2", icon: "💼" },
    { name: "Messenger", color: "#00B2FF", icon: "💬" },
    { name: "Chrome", color: "#4285F4", icon: "🌐" },
    { name: "Amazon", color: "#FF9900", icon: "🛒" },
    { name: "Candy Crush", color: "#FF6B6B", icon: "🍬" },
  ];

  const filteredApps = availableApps.filter(app => 
    app.name.toLowerCase().includes(searchQuery.toLowerCase())
  );

  const toggleApp = (appName: string) => {
    if (selectedApps.includes(appName)) {
      setSelectedApps(selectedApps.filter(name => name !== appName));
    } else if (selectedApps.length < 3) {
      setSelectedApps([...selectedApps, appName]);
    }
  };

  return (
    <div className="min-h-screen w-full bg-[#0A1128] text-white relative overflow-hidden">
      <CornerPattern position="top-left" className="text-[#0D7C66]" />
      <CornerPattern position="bottom-right" className="text-[#0D7C66]" />
      
      <div className="max-w-md mx-auto relative z-10">
        {/* Header */}
        <div className="flex items-center gap-4 p-6 border-b border-white/10">
          <button 
            onClick={onBack}
            className="p-2 hover:bg-white/5 rounded-lg transition-colors"
          >
            <ArrowLeft size={24} />
          </button>
          <h1 className="text-xl">Choose Apps to Protect</h1>
        </div>
        
        {/* Search Bar */}
        <div className="p-6 pb-4">
          <div className="relative">
            <Search className="absolute left-4 top-1/2 -translate-y-1/2 text-[#B8C5D6]" size={20} />
            <input
              type="text"
              placeholder="Search apps..."
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              className="w-full bg-white/5 border border-white/10 rounded-xl pl-12 pr-4 py-3 text-white placeholder-[#B8C5D6]/50 focus:outline-none focus:border-[#0D7C66] transition-colors"
            />
          </div>
        </div>
        
        {/* Apps Grid */}
        <div className="px-6 pb-32">
          <div className="grid grid-cols-4 gap-4">
            {filteredApps.map((app) => {
              const isSelected = selectedApps.includes(app.name);
              return (
                <button
                  key={app.name}
                  onClick={() => toggleApp(app.name)}
                  className={`aspect-square rounded-2xl flex flex-col items-center justify-center gap-2 relative transition-all ${
                    isSelected 
                      ? 'bg-white/10 ring-2 ring-[#0D7C66]' 
                      : 'bg-white/5 hover:bg-white/10'
                  }`}
                >
                  {/* Glow effect for selected apps */}
                  {isSelected && (
                    <div className="absolute inset-0 bg-[#0D7C66] blur-xl opacity-20 rounded-2xl" />
                  )}
                  
                  <div 
                    className="w-12 h-12 rounded-xl flex items-center justify-center text-2xl relative z-10"
                    style={{ backgroundColor: app.color }}
                  >
                    {app.icon}
                  </div>
                  
                  <span className="text-xs text-center px-1 relative z-10 leading-tight">{app.name}</span>
                  
                  {/* Checkmark */}
                  {isSelected && (
                    <div className="absolute top-2 right-2 w-5 h-5 bg-[#0D7C66] rounded-full flex items-center justify-center z-10">
                      <Check size={14} className="text-white" />
                    </div>
                  )}
                </button>
              );
            })}
          </div>
        </div>
        
        {/* Bottom Fixed Section */}
        <div className="fixed bottom-0 left-0 right-0 bg-gradient-to-t from-[#0A1128] via-[#0A1128] to-transparent p-6 pt-8">
          <div className="max-w-md mx-auto">
            <p className="text-center text-[#B8C5D6] text-sm mb-4">
              {selectedApps.length} app{selectedApps.length !== 1 ? 's' : ''} selected (Free tier allows 3)
            </p>
            <button
              onClick={onSave}
              disabled={selectedApps.length === 0}
              className={`w-full py-4 rounded-xl transition-all ${
                selectedApps.length > 0
                  ? 'bg-[#0D7C66] text-white hover:shadow-lg hover:shadow-[#0D7C66]/30'
                  : 'bg-white/5 text-[#B8C5D6]/50 cursor-not-allowed'
              }`}
            >
              Save Selection
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
