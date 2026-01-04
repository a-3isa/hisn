import { Plus, Sprout } from "lucide-react";

export function EmptyAppsState({ onChooseApps }: { onChooseApps: () => void }) {
  return (
    <div className="min-h-[60vh] flex flex-col items-center justify-center p-8 text-center">
      {/* Empty fortress illustration */}
      <div className="mb-8">
        <svg width="200" height="200" viewBox="0 0 200 200" fill="none" xmlns="http://www.w3.org/2000/svg">
          {/* Dotted fortress outline */}
          <path 
            d="M 100 30 L 150 50 L 150 100 Q 150 140 100 170 Q 50 140 50 100 L 50 50 Z" 
            fill="none"
            stroke="#0D7C66"
            strokeWidth="3"
            strokeDasharray="8 6"
            opacity="0.3"
          />
          
          {/* Inner dotted outline */}
          <path 
            d="M 100 50 L 135 65 L 135 100 Q 135 130 100 150 Q 65 130 65 100 L 65 65 Z" 
            fill="none"
            stroke="#0D7C66"
            strokeWidth="2"
            strokeDasharray="6 4"
            opacity="0.2"
          />
          
          {/* Center icon suggestion */}
          <circle cx="100" cy="100" r="25" fill="#0D7C66" opacity="0.1"/>
          <text x="100" y="110" textAnchor="middle" fontSize="32" opacity="0.3">?</text>
          
          {/* Decorative elements */}
          <circle cx="100" cy="45" r="4" fill="#D4AF37" opacity="0.4"/>
          <circle cx="70" cy="60" r="3" fill="#D4AF37" opacity="0.3"/>
          <circle cx="130" cy="60" r="3" fill="#D4AF37" opacity="0.3"/>
        </svg>
      </div>
      
      <h2 className="text-2xl text-white mb-3">Your Fortress is Empty</h2>
      <p className="text-[#B8C5D6] mb-8 max-w-xs">
        Select apps you want to protect yourself from
      </p>
      
      <button
        onClick={onChooseApps}
        className="bg-[#0D7C66] text-white px-8 py-4 rounded-xl flex items-center gap-2 hover:bg-[#0a5f4f] transition-colors"
      >
        <Plus size={20} />
        <span>Choose Apps</span>
      </button>
    </div>
  );
}

export function EmptyStatsState() {
  return (
    <div className="min-h-[60vh] flex flex-col items-center justify-center p-8 text-center">
      {/* Seedling illustration */}
      <div className="mb-8">
        <svg width="200" height="200" viewBox="0 0 200 200" fill="none" xmlns="http://www.w3.org/2000/svg">
          {/* Soil */}
          <ellipse cx="100" cy="150" rx="60" ry="15" fill="#41B3A3" opacity="0.2"/>
          
          {/* Stem */}
          <path d="M 100 150 Q 95 120 100 90" stroke="#0D7C66" strokeWidth="4" strokeLinecap="round"/>
          
          {/* First leaf */}
          <path 
            d="M 100 110 Q 85 105 75 110 Q 80 115 100 115" 
            fill="#0D7C66" 
            opacity="0.6"
          />
          
          {/* Second leaf */}
          <path 
            d="M 100 100 Q 115 95 125 100 Q 120 105 100 105" 
            fill="#0D7C66" 
            opacity="0.8"
          />
          
          {/* Top leaves */}
          <path 
            d="M 100 90 Q 85 82 78 88 Q 84 94 100 92" 
            fill="#0D7C66"
          />
          <path 
            d="M 100 90 Q 115 82 122 88 Q 116 94 100 92" 
            fill="#0D7C66"
          />
          
          {/* Sparkle - growth indicator */}
          <g opacity="0.6" fill="#D4AF37">
            <path d="M 135 70 L 137 78 L 145 80 L 137 82 L 135 90 L 133 82 L 125 80 L 133 78 Z"/>
            <path d="M 155 95 L 156 100 L 161 101 L 156 102 L 155 107 L 154 102 L 149 101 L 154 100 Z" opacity="0.7"/>
            <path d="M 60 85 L 61 89 L 65 90 L 61 91 L 60 95 L 59 91 L 55 90 L 59 89 Z" opacity="0.7"/>
          </g>
          
          {/* Roots hint */}
          <path d="M 100 150 Q 90 160 85 170" stroke="#0D7C66" strokeWidth="2" opacity="0.2" strokeLinecap="round"/>
          <path d="M 100 150 Q 110 160 115 170" stroke="#0D7C66" strokeWidth="2" opacity="0.2" strokeLinecap="round"/>
        </svg>
      </div>
      
      <h2 className="text-2xl text-white mb-3">Your Journey Begins</h2>
      <p className="text-[#B8C5D6] max-w-xs">
        Use Hesn for a few days to see your progress here
      </p>
    </div>
  );
}

export function ColorPalette() {
  const colors = [
    { name: "Primary", hex: "#0D7C66", usage: "Main actions, CTAs", contrast: "AAA" },
    { name: "Gold Accent", hex: "#D4AF37", usage: "Highlights, achievements", contrast: "AAA" },
    { name: "Background Dark", hex: "#0A1128", usage: "Main background", contrast: "-" },
    { name: "Background Mid", hex: "#41B3A3", usage: "Cards, highlights", contrast: "AAA" },
    { name: "Text Primary", hex: "#FFFFFF", usage: "Primary text", contrast: "AAA" },
    { name: "Text Secondary", hex: "#B8C5D6", usage: "Secondary text", contrast: "AA" },
    { name: "Success", hex: "#10B981", usage: "Success states", contrast: "AAA" },
    { name: "Warning", hex: "#F59E0B", usage: "Warning states", contrast: "AAA" },
    { name: "Error", hex: "#EF4444", usage: "Error states", contrast: "AAA" },
  ];

  return (
    <div className="min-h-screen w-full bg-white p-8">
      <div className="max-w-4xl mx-auto">
        <h1 className="text-4xl mb-2">Hesn Color System</h1>
        <p className="text-gray-600 mb-8">Islamic productivity app palette</p>
        
        <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
          {colors.map((color, index) => (
            <div key={index} className="border rounded-xl overflow-hidden shadow-sm">
              <div 
                className="h-32 flex items-center justify-center text-white text-2xl"
                style={{ backgroundColor: color.hex }}
              >
                {color.hex}
              </div>
              <div className="p-4 bg-gray-50">
                <h3 className="text-lg mb-1">{color.name}</h3>
                <p className="text-sm text-gray-600 mb-2">{color.usage}</p>
                <div className="flex items-center gap-2 text-xs">
                  <span className="bg-gray-200 px-2 py-1 rounded">WCAG {color.contrast}</span>
                  <span className="text-gray-500">{color.hex}</span>
                </div>
              </div>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}

export function TypographySystem() {
  return (
    <div className="min-h-screen w-full bg-white p-8">
      <div className="max-w-4xl mx-auto">
        <h1 className="text-4xl mb-2">Hesn Typography System</h1>
        <p className="text-gray-600 mb-12">Bilingual design for Arabic and English</p>
        
        {/* Arabic Typography */}
        <div className="mb-16">
          <h2 className="text-2xl mb-6 pb-2 border-b">Arabic Typography</h2>
          
          <div className="space-y-8">
            <div>
              <p className="text-sm text-gray-500 mb-2">Quranic Text - 32pt, Serif (Amiri/Scheherazade)</p>
              <p className="text-4xl" dir="rtl" style={{ fontFamily: 'Georgia, serif', lineHeight: 1.8 }}>
                بِسْمِ ٱللَّٰهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ
              </p>
            </div>
            
            <div>
              <p className="text-sm text-gray-500 mb-2">App Name - 24pt, Serif</p>
              <p className="text-3xl" dir="rtl" style={{ fontFamily: 'Georgia, serif' }}>
                حصن
              </p>
            </div>
            
            <div>
              <p className="text-sm text-gray-500 mb-2">Body Text - 16pt, Sans-serif</p>
              <p className="text-base" dir="rtl" style={{ fontFamily: 'system-ui, sans-serif', lineHeight: 1.6 }}>
                تطبيق حصن يساعدك على بناء عادات أفضل من خلال تذكيرك بآيات القرآن والأحاديث النبوية
              </p>
            </div>
          </div>
        </div>
        
        {/* English Typography */}
        <div className="mb-16">
          <h2 className="text-2xl mb-6 pb-2 border-b">English Typography</h2>
          
          <div className="space-y-6">
            <div>
              <p className="text-sm text-gray-500 mb-2">Heading 1 - Bold, 32pt</p>
              <h1 className="text-4xl">Your Spiritual Fortress</h1>
            </div>
            
            <div>
              <p className="text-sm text-gray-500 mb-2">Heading 2 - Bold, 24pt</p>
              <h2 className="text-3xl">Transform Every Scroll Into Growth</h2>
            </div>
            
            <div>
              <p className="text-sm text-gray-500 mb-2">Heading 3 - Medium, 20pt</p>
              <h3 className="text-xl" style={{ fontWeight: 500 }}>Weekly Progress</h3>
            </div>
            
            <div>
              <p className="text-sm text-gray-500 mb-2">Body - Regular, 16pt</p>
              <p className="text-base" style={{ lineHeight: 1.6 }}>
                Every time you open distracting apps, see beautiful Quran verses, Hadith, and wisdom instead. Build mindful awareness and strengthen your spiritual discipline.
              </p>
            </div>
            
            <div>
              <p className="text-sm text-gray-500 mb-2">Caption - Regular, 14pt</p>
              <p className="text-sm text-gray-600">Building your spiritual fortress, one choice at a time</p>
            </div>
          </div>
        </div>
        
        {/* Font Families */}
        <div>
          <h2 className="text-2xl mb-6 pb-2 border-b">Recommended Fonts</h2>
          
          <div className="grid md:grid-cols-2 gap-6">
            <div className="border rounded-lg p-6">
              <h3 className="text-lg mb-2">Arabic</h3>
              <ul className="space-y-2 text-sm text-gray-600">
                <li>• Amiri (Quranic text)</li>
                <li>• Scheherazade (Quranic text)</li>
                <li>• System UI sans-serif (Interface)</li>
              </ul>
            </div>
            
            <div className="border rounded-lg p-6">
              <h3 className="text-lg mb-2">English</h3>
              <ul className="space-y-2 text-sm text-gray-600">
                <li>• Inter (Primary UI)</li>
                <li>• SF Pro (iOS alternative)</li>
                <li>• System UI sans-serif (Fallback)</li>
              </ul>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
