"use client";

import { createContext, useContext, useState, useEffect, ReactNode } from "react";

type ProfileContextType = {
  profilePictures: Record<string, string>;
  setProfilePicture: (userEmail: string, pictureUrl: string) => void;
  getProfilePicture: (userEmail: string) => string | null;
};

const ProfileContext = createContext<ProfileContextType | undefined>(undefined);

export function ProfileProvider({ children }: { children: ReactNode }) {
  const [profilePictures, setProfilePictures] = useState<Record<string, string>>({});

  const setProfilePicture = (userEmail: string, pictureUrl: string) => {
    setProfilePictures(prev => ({
      ...prev,
      [userEmail]: pictureUrl
    }));
    
    // Store in localStorage for persistence
    localStorage.setItem('profilePictures', JSON.stringify({
      ...profilePictures,
      [userEmail]: pictureUrl
    }));
  };

  const getProfilePicture = (userEmail: string) => {
    return profilePictures[userEmail] || null;
  };

  // Load from localStorage on mount
  useEffect(() => {
    const stored = localStorage.getItem('profilePictures');
    if (stored) {
      try {
        setProfilePictures(JSON.parse(stored));
      } catch (error) {
        console.error('Error loading profile pictures from localStorage:', error);
      }
    }
  }, []);

  return (
    <ProfileContext.Provider value={{
      profilePictures,
      setProfilePicture,
      getProfilePicture
    }}>
      {children}
    </ProfileContext.Provider>
  );
}

export function useProfile() {
  const context = useContext(ProfileContext);
  if (context === undefined) {
    throw new Error('useProfile must be used within a ProfileProvider');
  }
  return context;
}
