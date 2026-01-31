"use client";

import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { supabase } from "@/lib/supabaseClient";
import { ChannelSidebar } from "@/components/ChannelSidebar";
import { ChannelChat } from "@/components/ChannelChat";
import { ProfileProvider } from "@/contexts/ProfileContext";

export default function HomePage() {
  const router = useRouter();
  const [email, setEmail] = useState<string | null>(null);
  const [userName, setUserName] = useState<string | null>(null);
  const [selectedChannelId, setSelectedChannelId] = useState<string | null>(null);
  const [selectedChannelName, setSelectedChannelName] = useState<string | null>(null);
  
  console.log("🏠 HomePage rendered with selectedChannelId:", selectedChannelId);

  useEffect(() => {
    async function loadUserData() {
      const { data: sessionData } = await supabase.auth.getSession();
      if (!sessionData.session) {
        router.replace("/login");
        return;
      }
      setEmail(sessionData.session.user.email ?? null);
      
      // Load user profile to get full name
      const { data: profileData } = await supabase
        .from("profiles")
        .select("full_name")
        .eq("id", sessionData.session.user.id)
        .single();
      
      if (profileData?.full_name) {
        setUserName(profileData.full_name);
        console.log("Loaded user name:", profileData.full_name);
      } else {
        console.log("No full name found for user:", sessionData.session.user.id);
        // Try to create a profile entry if it doesn't exist
        const fullName = sessionData.session.user.user_metadata?.full_name || 
                        sessionData.session.user.email?.split('@')[0] || 
                        'User';
        const { data: newProfile } = await supabase
          .from("profiles")
          .insert({ 
            id: sessionData.session.user.id, 
            full_name: fullName
          })
          .select("full_name")
          .single();
        
        if (newProfile?.full_name) {
          setUserName(newProfile.full_name);
          console.log("Created profile with name:", newProfile.full_name);
        }
      }
    }
    loadUserData();
  }, [router]);


  async function handleSignOut() {
    await supabase.auth.signOut();
    router.replace("/login");
  }

  async function handleStartDirectMessage(friendEmail: string, friendName: string) {
    if (!email) return;
    
    try {
      // Create a DM channel name
      const dmChannelName = `DM: ${friendName}`;
      
      // Check if DM channel already exists
      const { data: existingChannels } = await supabase.rpc("get_user_channels", { user_email_param: email });
      const existingDM = existingChannels?.find((ch: any) => ch.channel_name === dmChannelName);
      
      if (existingDM) {
        // Select existing DM channel
        setSelectedChannelId(existingDM.channel_id);
        setSelectedChannelName(existingDM.channel_name);
        return;
      }
      
      // Create new DM channel
      const { data: newChannelId, error } = await supabase.rpc("create_channel", {
        channel_name: dmChannelName,
        channel_description: `Direct message with ${friendName}`,
        creator_email: email
      });
      
      if (error) {
        console.error("Error creating DM channel:", error);
        return;
      }
      
      // Add friend to the DM channel
      await supabase.rpc("add_channel_member", {
        target_channel_id: newChannelId,
        member_email: friendEmail,
        member_role: "member"
      });
      
      // Select the new DM channel
      setSelectedChannelId(newChannelId);
      setSelectedChannelName(dmChannelName);
      
    } catch (error) {
      console.error("Error starting direct message:", error);
    }
  }

  return (
    <ProfileProvider>
      <main className="h-screen flex overflow-hidden">
        <ChannelSidebar selectedChannelId={selectedChannelId} onSelect={(channelId, channelName) => { 
          console.log("🎯 Channel selected:", { channelId, channelName });
          setSelectedChannelId(channelId); 
          setSelectedChannelName(channelName); 
        }} userEmail={email} userName={userName} onSignOut={handleSignOut} onStartDirectMessage={handleStartDirectMessage} />
        <div className="flex-1 flex flex-col h-full">
          <div className="flex-1 flex flex-col min-h-0">
            <ChannelChat channelId={selectedChannelId} channelName={selectedChannelName} userEmail={email} />
          </div>
        </div>
      </main>
    </ProfileProvider>
  );
}


