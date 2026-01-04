import { ArrowLeft, Heart } from "lucide-react";
import { useState } from "react";

export function SettingsScreen({ onBack }: { onBack: () => void }) {
  const [frequency, setFrequency] = useState("Every time");
  const [duration, setDuration] = useState(7);
  const [quranEnabled, setQuranEnabled] = useState(true);
  const [hadithEnabled, setHadithEnabled] = useState(true);
  const [wisdomEnabled, setWisdomEnabled] = useState(true);
  const [language, setLanguage] = useState("Arabic+English");
  const [theme, setTheme] = useState("Dark");
  const [smartTiming, setSmartTiming] = useState(true);

  return (
    <div className="min-h-screen w-full bg-[#0A1128] text-white">
      <div className="max-w-md mx-auto">
        {/* Header */}
        <div className="flex items-center gap-4 p-6 border-b border-white/10">
          <button 
            onClick={onBack}
            className="p-2 hover:bg-white/5 rounded-lg transition-colors"
          >
            <ArrowLeft size={24} />
          </button>
          <h1 className="text-2xl">Settings</h1>
        </div>
        
        <div className="p-6 space-y-8">
          {/* Interruption Frequency */}
          <div>
            <h3 className="text-sm text-[#B8C5D6] mb-3 uppercase tracking-wide">Interruption Frequency</h3>
            <div className="space-y-2">
              {["Every time", "3/day", "5/day", "10/day"].map((option) => (
                <label 
                  key={option}
                  className="flex items-center gap-3 p-4 bg-white/5 rounded-xl hover:bg-white/10 cursor-pointer transition-colors"
                >
                  <div className="relative">
                    <input
                      type="radio"
                      name="frequency"
                      checked={frequency === option}
                      onChange={() => setFrequency(option)}
                      className="sr-only"
                    />
                    <div className={`w-5 h-5 rounded-full border-2 flex items-center justify-center ${
                      frequency === option ? 'border-[#0D7C66]' : 'border-white/30'
                    }`}>
                      {frequency === option && (
                        <div className="w-3 h-3 rounded-full bg-[#0D7C66]" />
                      )}
                    </div>
                  </div>
                  <span>{option}</span>
                </label>
              ))}
            </div>
          </div>
          
          {/* Display Duration */}
          <div>
            <div className="flex justify-between items-center mb-3">
              <h3 className="text-sm text-[#B8C5D6] uppercase tracking-wide">Display Duration</h3>
              <span className="text-[#D4AF37]">{duration}s</span>
            </div>
            <input
              type="range"
              min="3"
              max="15"
              value={duration}
              onChange={(e) => setDuration(Number(e.target.value))}
              className="w-full h-2 bg-white/10 rounded-full appearance-none cursor-pointer"
              style={{
                background: `linear-gradient(to right, #0D7C66 0%, #0D7C66 ${((duration - 3) / 12) * 100}%, rgba(255,255,255,0.1) ${((duration - 3) / 12) * 100}%, rgba(255,255,255,0.1) 100%)`
              }}
            />
            <div className="flex justify-between text-xs text-[#B8C5D6] mt-1">
              <span>3s</span>
              <span>15s</span>
            </div>
          </div>
          
          {/* Content Preferences */}
          <div>
            <h3 className="text-sm text-[#B8C5D6] mb-3 uppercase tracking-wide">Content Preferences</h3>
            <div className="space-y-2">
              {[
                { label: "Quran", enabled: quranEnabled, setEnabled: setQuranEnabled },
                { label: "Hadith", enabled: hadithEnabled, setEnabled: setHadithEnabled },
                { label: "Wisdom", enabled: wisdomEnabled, setEnabled: setWisdomEnabled },
              ].map((item) => (
                <label 
                  key={item.label}
                  className="flex items-center justify-between p-4 bg-white/5 rounded-xl hover:bg-white/10 cursor-pointer transition-colors"
                >
                  <span>{item.label}</span>
                  <div 
                    className={`w-5 h-5 rounded flex items-center justify-center border-2 transition-colors ${
                      item.enabled ? 'bg-[#0D7C66] border-[#0D7C66]' : 'border-white/30'
                    }`}
                    onClick={() => item.setEnabled(!item.enabled)}
                  >
                    {item.enabled && (
                      <svg width="12" height="10" viewBox="0 0 12 10" fill="none">
                        <path d="M1 5L4.5 8.5L11 1.5" stroke="white" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                      </svg>
                    )}
                  </div>
                </label>
              ))}
            </div>
          </div>
          
          {/* Language */}
          <div>
            <h3 className="text-sm text-[#B8C5D6] mb-3 uppercase tracking-wide">Language</h3>
            <div className="space-y-2">
              {["Arabic+English", "Arabic only", "English only"].map((option) => (
                <label 
                  key={option}
                  className="flex items-center gap-3 p-4 bg-white/5 rounded-xl hover:bg-white/10 cursor-pointer transition-colors"
                >
                  <div className="relative">
                    <input
                      type="radio"
                      name="language"
                      checked={language === option}
                      onChange={() => setLanguage(option)}
                      className="sr-only"
                    />
                    <div className={`w-5 h-5 rounded-full border-2 flex items-center justify-center ${
                      language === option ? 'border-[#0D7C66]' : 'border-white/30'
                    }`}>
                      {language === option && (
                        <div className="w-3 h-3 rounded-full bg-[#0D7C66]" />
                      )}
                    </div>
                  </div>
                  <span>{option}</span>
                </label>
              ))}
            </div>
          </div>
          
          {/* Theme */}
          <div>
            <h3 className="text-sm text-[#B8C5D6] mb-3 uppercase tracking-wide">Theme</h3>
            <div className="grid grid-cols-3 gap-2">
              {["Dark", "Light", "Auto"].map((option) => (
                <button
                  key={option}
                  onClick={() => setTheme(option)}
                  className={`p-3 rounded-xl transition-all ${
                    theme === option 
                      ? 'bg-[#0D7C66] text-white' 
                      : 'bg-white/5 text-[#B8C5D6] hover:bg-white/10'
                  }`}
                >
                  {option}
                </button>
              ))}
            </div>
          </div>
          
          {/* Smart Timing */}
          <div>
            <label className="flex items-center justify-between p-4 bg-white/5 rounded-xl hover:bg-white/10 cursor-pointer transition-colors">
              <div>
                <h3 className="text-sm uppercase tracking-wide mb-1">Smart Timing</h3>
                <p className="text-xs text-[#B8C5D6]">Adapt to your usage patterns</p>
              </div>
              <div 
                onClick={() => setSmartTiming(!smartTiming)}
                className={`w-12 h-6 rounded-full transition-colors relative ${
                  smartTiming ? 'bg-[#0D7C66]' : 'bg-white/20'
                }`}
              >
                <div 
                  className={`absolute top-0.5 w-5 h-5 bg-white rounded-full transition-transform ${
                    smartTiming ? 'translate-x-6' : 'translate-x-0.5'
                  }`}
                />
              </div>
            </label>
          </div>
          
          {/* Support Button */}
          <button className="w-full bg-gradient-to-r from-[#D4AF37] to-[#B8860B] text-white py-4 rounded-xl flex items-center justify-center gap-2 hover:shadow-lg hover:shadow-[#D4AF37]/30 transition-all mt-8">
            <Heart size={20} />
            <span>Support Hesn</span>
          </button>
        </div>
      </div>
    </div>
  );
}
