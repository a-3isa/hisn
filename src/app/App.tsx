import { useState, useEffect } from "react";
import {
  SplashScreen,
  Onboarding1,
  Onboarding2,
  Onboarding3,
  HomeScreen,
  SettingsScreen,
  AppSelectionScreen,
  StatisticsScreen,
  ColorPalette,
  TypographySystem,
  AppIcon
} from "./components";

type Screen = 
  | "splash"
  | "onboarding1"
  | "onboarding2"
  | "onboarding3"
  | "home"
  | "settings"
  | "appSelection"
  | "statistics"
  | "colorPalette"
  | "typography"
  | "appIcon";

export default function App() {
  const [currentScreen, setCurrentScreen] = useState<Screen>("splash");

  // Simulate splash screen duration
  useEffect(() => {
    if (currentScreen === "splash") {
      const timer = setTimeout(() => {
        setCurrentScreen("onboarding1");
      }, 2500);
      return () => clearTimeout(timer);
    }
  }, [currentScreen]);

  const renderScreen = () => {
    switch (currentScreen) {
      case "splash":
        return <SplashScreen />;
      
      case "onboarding1":
        return <Onboarding1 onNext={() => setCurrentScreen("onboarding2")} />;
      
      case "onboarding2":
        return (
          <Onboarding2
            onNext={() => setCurrentScreen("onboarding3")}
            onBack={() => setCurrentScreen("onboarding1")}
          />
        );
      
      case "onboarding3":
        return (
          <Onboarding3
            onGetStarted={() => setCurrentScreen("home")}
            onBack={() => setCurrentScreen("onboarding2")}
          />
        );
      
      case "home":
        return (
          <HomeScreen
            onSettings={() => setCurrentScreen("settings")}
            onStats={() => setCurrentScreen("statistics")}
            onAddApps={() => setCurrentScreen("appSelection")}
          />
        );
      
      case "settings":
        return <SettingsScreen onBack={() => setCurrentScreen("home")} />;
      
      case "appSelection":
        return (
          <AppSelectionScreen
            onBack={() => setCurrentScreen("home")}
            onSave={() => setCurrentScreen("home")}
          />
        );
      
      case "statistics":
        return <StatisticsScreen onBack={() => setCurrentScreen("home")} />;
      
      case "colorPalette":
        return <ColorPalette />;
      
      case "typography":
        return <TypographySystem />;
      
      case "appIcon":
        return (
          <div className="min-h-screen w-full bg-gray-100 flex items-center justify-center p-8">
            <div className="bg-white rounded-3xl shadow-2xl p-12">
              <AppIcon size={512} />
            </div>
          </div>
        );
      
      default:
        return <HomeScreen
          onSettings={() => setCurrentScreen("settings")}
          onStats={() => setCurrentScreen("statistics")}
          onAddApps={() => setCurrentScreen("appSelection")}
        />;
    }
  };

  return (
    <div className="size-full relative">
      {renderScreen()}
      
      {/* Navigation Menu for Demo - Bottom Right */}
      {!["splash", "colorPalette", "typography", "appIcon"].includes(currentScreen) && (
        <div className="fixed bottom-6 right-6 z-50">
          <div className="bg-white/10 backdrop-blur-lg rounded-2xl p-4 shadow-2xl border border-white/20">
            <p className="text-white text-xs mb-3 text-center opacity-70">Quick Nav</p>
            <div className="flex flex-col gap-2">
              <button
                onClick={() => setCurrentScreen("home")}
                className={`px-4 py-2 rounded-lg text-xs transition-colors ${
                  currentScreen === "home"
                    ? "bg-[#0D7C66] text-white"
                    : "bg-white/10 text-white hover:bg-white/20"
                }`}
              >
                Home
              </button>
              <button
                onClick={() => setCurrentScreen("statistics")}
                className={`px-4 py-2 rounded-lg text-xs transition-colors ${
                  currentScreen === "statistics"
                    ? "bg-[#0D7C66] text-white"
                    : "bg-white/10 text-white hover:bg-white/20"
                }`}
              >
                Stats
              </button>
              <button
                onClick={() => setCurrentScreen("appSelection")}
                className={`px-4 py-2 rounded-lg text-xs transition-colors ${
                  currentScreen === "appSelection"
                    ? "bg-[#0D7C66] text-white"
                    : "bg-white/10 text-white hover:bg-white/20"
                }`}
              >
                Apps
              </button>
              <button
                onClick={() => setCurrentScreen("settings")}
                className={`px-4 py-2 rounded-lg text-xs transition-colors ${
                  currentScreen === "settings"
                    ? "bg-[#0D7C66] text-white"
                    : "bg-white/10 text-white hover:bg-white/20"
                }`}
              >
                Settings
              </button>
              <div className="h-px bg-white/20 my-1" />
              <button
                onClick={() => setCurrentScreen("onboarding1")}
                className="px-4 py-2 rounded-lg text-xs bg-white/10 text-white hover:bg-white/20 transition-colors"
              >
                Onboarding
              </button>
              <button
                onClick={() => setCurrentScreen("appIcon")}
                className="px-4 py-2 rounded-lg text-xs bg-white/10 text-white hover:bg-white/20 transition-colors"
              >
                Icon
              </button>
              <button
                onClick={() => setCurrentScreen("colorPalette")}
                className="px-4 py-2 rounded-lg text-xs bg-white/10 text-white hover:bg-white/20 transition-colors"
              >
                Colors
              </button>
              <button
                onClick={() => setCurrentScreen("typography")}
                className="px-4 py-2 rounded-lg text-xs bg-white/10 text-white hover:bg-white/20 transition-colors"
              >
                Type
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
