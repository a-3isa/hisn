import React, { useState } from 'react';
import { QuranVerseScreen } from './components/QuranVerseScreen';
import { HadithScreen } from './components/HadithScreen';
import { WisdomScreen } from './components/WisdomScreen';
import { SuccessScreen } from './components/SuccessScreen';

type ScreenType = 'morning' | 'evening' | 'hadith' | 'wisdom' | 'success' | 'menu';

export default function App() {
  const [currentScreen, setCurrentScreen] = useState<ScreenType>('menu');

  const handleClose = () => {
    setCurrentScreen('success');
  };

  const handleContinue = () => {
    setCurrentScreen('menu');
  };

  const renderScreen = () => {
    switch (currentScreen) {
      case 'morning':
        return (
          <QuranVerseScreen
            surah="Ash-Sharh"
            verseNumber="94:5"
            arabicText="فَإِنَّ مَعَ ٱلْعُسْرِ يُسْرًا"
            transliteration="Fa inna ma'al 'usri yusra"
            translation="For indeed, with hardship comes ease"
            badge="Morning Reminder"
            badgeIcon="🌅"
            duration={5}
            onClose={handleClose}
            onContinue={handleContinue}
            variant="morning"
          />
        );
      
      case 'evening':
        return (
          <QuranVerseScreen
            surah="Al-Baqarah"
            verseNumber="2:152"
            arabicText="وَاذْكُرُونِي أَذْكُرْكُمْ"
            transliteration="Wadhkuroonee adhkurkum"
            translation="Remember Me, and I will remember you"
            badge="Evening Reflection"
            badgeIcon="🌆"
            duration={7}
            onClose={handleClose}
            onContinue={handleContinue}
            variant="evening"
          />
        );
      
      case 'hadith':
        return (
          <HadithScreen
            source="Sahih Bukhari 6114"
            arabicText="لَيْسَ الشَّدِيدُ بِالصُّرَعَةِ"
            translation="The strong person is not the one who can wrestle, but the one who controls himself when angry"
            badge="Afternoon Focus"
            badgeIcon="⚡"
            reference="Sahih Bukhari"
            duration={5}
            onClose={handleClose}
            onContinue={handleContinue}
          />
        );
      
      case 'wisdom':
        return (
          <WisdomScreen
            quote="Time you enjoy wasting is not wasted time"
            author="- Marthe Troly-Curtin"
            badge="Night Wisdom"
            badgeIcon="🌙"
            duration={10}
            onClose={handleClose}
            onContinue={handleContinue}
          />
        );
      
      case 'success':
        return <SuccessScreen onClose={() => setCurrentScreen('menu')} />;
      
      default:
        return (
          <div className="min-h-screen bg-gradient-to-br from-[#0D7C66] to-[#0A1128] flex items-center justify-center p-6">
            <div className="max-w-md w-full space-y-6">
              {/* Logo */}
              <div className="text-center space-y-3 mb-12">
                <div className="w-20 h-20 mx-auto bg-white/10 rounded-full flex items-center justify-center backdrop-blur-sm border-2 border-white/20">
                  <span className="text-5xl">☪️</span>
                </div>
                <h1 className="text-white text-3xl">HESN</h1>
                <p className="text-white/80">Your Spiritual Fortress</p>
              </div>

              {/* Menu Buttons */}
              <div className="space-y-4">
                <button
                  onClick={() => setCurrentScreen('morning')}
                  className="w-full bg-gradient-to-r from-emerald-600 to-teal-600 hover:from-emerald-700 hover:to-teal-700 text-white py-6 rounded-2xl font-medium transition-all shadow-xl hover:shadow-2xl transform hover:scale-[1.02]"
                >
                  <div className="flex items-center justify-center gap-3">
                    <span className="text-2xl">🌅</span>
                    <div className="text-left">
                      <div>Morning Quran</div>
                      <div className="text-sm text-white/80">Ash-Sharh 94:5</div>
                    </div>
                  </div>
                </button>

                <button
                  onClick={() => setCurrentScreen('evening')}
                  className="w-full bg-gradient-to-r from-orange-500 to-purple-600 hover:from-orange-600 hover:to-purple-700 text-white py-6 rounded-2xl font-medium transition-all shadow-xl hover:shadow-2xl transform hover:scale-[1.02]"
                >
                  <div className="flex items-center justify-center gap-3">
                    <span className="text-2xl">🌆</span>
                    <div className="text-left">
                      <div>Evening Quran</div>
                      <div className="text-sm text-white/80">Al-Baqarah 2:152</div>
                    </div>
                  </div>
                </button>

                <button
                  onClick={() => setCurrentScreen('hadith')}
                  className="w-full bg-gradient-to-r from-blue-900 to-emerald-800 hover:from-blue-950 hover:to-emerald-900 text-white py-6 rounded-2xl font-medium transition-all shadow-xl hover:shadow-2xl transform hover:scale-[1.02]"
                >
                  <div className="flex items-center justify-center gap-3">
                    <span className="text-2xl">📿</span>
                    <div className="text-left">
                      <div>Afternoon Hadith</div>
                      <div className="text-sm text-white/80">Sahih Bukhari 6114</div>
                    </div>
                  </div>
                </button>

                <button
                  onClick={() => setCurrentScreen('wisdom')}
                  className="w-full bg-gradient-to-r from-indigo-900 to-slate-900 hover:from-indigo-950 hover:to-black text-white py-6 rounded-2xl font-medium transition-all shadow-xl hover:shadow-2xl transform hover:scale-[1.02]"
                >
                  <div className="flex items-center justify-center gap-3">
                    <span className="text-2xl">🌙</span>
                    <div className="text-left">
                      <div>Night Wisdom</div>
                      <div className="text-sm text-white/80">Peaceful Quote</div>
                    </div>
                  </div>
                </button>

                <button
                  onClick={() => setCurrentScreen('success')}
                  className="w-full bg-gradient-to-r from-yellow-500 to-emerald-500 hover:from-yellow-600 hover:to-emerald-600 text-white py-6 rounded-2xl font-medium transition-all shadow-xl hover:shadow-2xl transform hover:scale-[1.02]"
                >
                  <div className="flex items-center justify-center gap-3">
                    <span className="text-2xl">✨</span>
                    <div className="text-left">
                      <div>Success Screen</div>
                      <div className="text-sm text-white/80">Celebration View</div>
                    </div>
                  </div>
                </button>
              </div>

              <p className="text-white/60 text-center text-sm pt-8">
                Select a screen to preview
              </p>
            </div>
          </div>
        );
    }
  };

  return (
    <div className="w-full h-screen overflow-hidden">
      {renderScreen()}
    </div>
  );
}
