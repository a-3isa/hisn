import React from 'react';

interface ActionButtonsProps {
  onClose: () => void;
  onContinue: () => void;
}

export function ActionButtons({ onClose, onContinue }: ActionButtonsProps) {
  return (
    <div className="flex gap-3 w-full px-6">
      <button
        onClick={onClose}
        className="flex-1 bg-emerald-600 hover:bg-emerald-700 text-white py-4 rounded-2xl font-medium transition-colors flex items-center justify-center gap-2 shadow-lg"
      >
        🏠 Close App
      </button>
      <button
        onClick={onContinue}
        className="flex-1 bg-gray-600 hover:bg-gray-700 text-white py-4 rounded-2xl font-medium transition-colors flex items-center justify-center gap-2 shadow-lg"
      >
        ➡️ Continue
      </button>
    </div>
  );
}
