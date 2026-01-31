"use client";

import { forwardRef, useState } from "react";

type Props = {
  id: number;
  authorLabel: string;
  content: string;
  canModify: boolean;
  onEdit: (id: number) => void;
  onDelete: (id: number) => void;
  timestamp?: string;
};

export const MessageItem = forwardRef<HTMLDivElement, Props>(function MessageItem({ id, authorLabel, content, canModify, onEdit, onDelete, timestamp }, ref) {
  const [menuOpen, setMenuOpen] = useState(false);
  return (
    <div ref={ref} data-message-id={id} className="flex items-start space-x-3 group">
      <div className="w-8 h-8 bg-purple-500 rounded-full flex items-center justify-center text-white text-sm font-medium flex-shrink-0">
        {authorLabel.charAt(0).toUpperCase()}
      </div>
      <div className="flex-1 min-w-0">
        <div className="flex items-baseline space-x-2">
          <span className="text-sm font-medium text-gray-900">{authorLabel}</span>
          <span className="text-xs text-gray-500">{timestamp || 'Just now'}</span>
        </div>
        <div className="mt-1 flex items-start justify-between">
          <p className="text-sm text-gray-700">{content}</p>
          {canModify && (
            <div className="relative ml-2">
              <button onClick={() => setMenuOpen((v) => !v)} className="opacity-0 group-hover:opacity-100 text-xs text-gray-400 hover:text-gray-600 transition-colors">•••</button>
              {menuOpen && (
                <div className="absolute right-0 mt-1 w-32 bg-white border border-gray-200 rounded-lg shadow-lg text-xs z-10">
                  <button onClick={() => { setMenuOpen(false); onEdit(id); }} className="block w-full text-left px-3 py-2 hover:bg-gray-50 text-gray-700 transition-colors">Edit</button>
                  <button onClick={() => { setMenuOpen(false); onDelete(id); }} className="block w-full text-left px-3 py-2 hover:bg-gray-50 text-red-600 transition-colors">Delete</button>
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  );
});


