"use client";

import { useEffect, useState } from "react";
import { supabase } from "@/lib/supabaseClient";
import { FriendsPanel } from "./FriendsPanel";
import { ProfileMenu } from "./ProfileMenu";
import { useProfile } from "@/contexts/ProfileContext";

type Channel = {
  channel_id: string;
  channel_name: string;
  channel_description: string | null;
  user_role: string;
  member_count: number;
  last_message_at: string | null;
  unread_count?: number;
};

type Props = {
  selectedChannelId: string | null;
  onSelect: (channelId: string, channelName: string) => void;
  userEmail?: string | null;
  userName?: string | null;
  onSignOut?: () => void;
  onStartDirectMessage?: (friendEmail: string, friendName: string) => void;
};

export function ChannelSidebar({ selectedChannelId, onSelect, userEmail, userName, onSignOut, onStartDirectMessage }: Props) {
  const { getProfilePicture } = useProfile();
  const [channels, setChannels] = useState<Channel[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [showCreateForm, setShowCreateForm] = useState(false);
  const [newChannelName, setNewChannelName] = useState("");
  const [newChannelDesc, setNewChannelDesc] = useState("");
  const [creating, setCreating] = useState(false);
  const [unreadCounts, setUnreadCounts] = useState<Record<string, number>>({});
  const [searchQuery, setSearchQuery] = useState("");
  const [showProfileMenu, setShowProfileMenu] = useState(false);

  // Load user's channels
  async function loadChannels() {
    if (!userEmail) {
      setChannels([]);
      setLoading(false);
      return;
    }

    try {
      setLoading(true);
      setError(null);
      
      const { data, error } = await supabase.rpc("get_user_channels", { user_email_param: userEmail });
      
      if (error) {
        console.error("Error loading channels:", error);
        setError(`Failed to load channels: ${error.message}`);
        setChannels([]);
      } else {
        setChannels(data || []);
        console.log("Channels loaded:", data);
      }
    } catch (err) {
      console.error("Unexpected error loading channels:", err);
      setError(`Unexpected error: ${err instanceof Error ? err.message : 'Unknown error'}`);
      setChannels([]);
    } finally {
      setLoading(false);
    }
  }

  // Create a new channel
  async function createChannel() {
    if (!newChannelName.trim()) {
      setError("Channel name is required");
      return;
    }

    if (!userEmail) {
      setError("User email is required");
      return;
    }

    try {
      setCreating(true);
      setError(null);
      
      const { data, error } = await supabase.rpc("create_channel", {
        channel_name: newChannelName,
        channel_description: newChannelDesc || null,
        creator_email: userEmail
      });
      
      if (error) {
        console.error("Error creating channel:", error);
        setError(`Failed to create channel: ${error.message}`);
      } else {
        console.log("Channel created successfully:", data);
        setNewChannelName("");
        setNewChannelDesc("");
        setShowCreateForm(false);
        
        
        // Reload channels
        await loadChannels();
        
        // Select the new channel
        if (data) {
          onSelect(data, newChannelName);
        }
      }
    } catch (err) {
      console.error("Unexpected error creating channel:", err);
      setError(`Unexpected error: ${err instanceof Error ? err.message : 'Unknown error'}`);
    } finally {
      setCreating(false);
    }
  }

  // Check for unread messages
  async function checkUnreadMessages() {
    if (!userEmail || channels.length === 0) return;

    try {
      const unreadData: Record<string, number> = {};
      
      // For now, we'll simulate unread counts
      // In a real app, you'd query the database for unread messages
      channels.forEach(channel => {
        // Simulate some channels having unread messages
        if (Math.random() > 0.7) {
          unreadData[channel.channel_id] = Math.floor(Math.random() * 10) + 1;
        }
      });
      
      setUnreadCounts(unreadData);
    } catch (error) {
      console.error("Error checking unread messages:", error);
    }
  }

  useEffect(() => {
    loadChannels();
  }, [userEmail]);

  useEffect(() => {
    if (channels.length > 0) {
      checkUnreadMessages();
    }
  }, [channels]);

  // Filter channels based on search query
  const filteredChannels = channels.filter(channel => 
    channel.channel_name.toLowerCase().includes(searchQuery.toLowerCase())
  );

  // Separate channels from direct messages
  const regularChannels = filteredChannels.filter(channel => 
    !channel.channel_name.startsWith('DM:')
  );
  
  const directMessages = filteredChannels.filter(channel => 
    channel.channel_name.startsWith('DM:')
  );

  return (
    <aside className="w-80 bg-gray-900 h-screen flex flex-col text-white">
      {/* Header */}
      <div className="p-4 border-b border-gray-700">
        <div className="flex items-center justify-between mb-4">
          <h1 className="text-lg font-semibold">Sipher Connect</h1>
        </div>
        
        {/* Search */}
        <div className="relative">
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search channels..."
            className="w-full px-3 py-2 pl-8 bg-gray-800 text-white placeholder-gray-400 rounded-md focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
          <svg className="w-4 h-4 absolute left-2.5 top-2.5 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
          </svg>
          {searchQuery && (
            <button
              onClick={() => setSearchQuery("")}
              className="absolute right-2.5 top-2.5 text-gray-400 hover:text-white"
            >
              <svg className="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
              </svg>
            </button>
          )}
        </div>
      </div>

      {/* Channels Section */}
      <div className="flex-1 overflow-y-auto p-4">
        {/* Regular Channels */}
        <div className="flex items-center justify-between mb-3">
          <h2 className="text-xs font-semibold text-gray-400 uppercase tracking-wider">Group Chats</h2>
          <button
            onClick={() => setShowCreateForm(true)}
            className="text-gray-400 hover:text-white transition-colors"
            title="Create Group Chat"
          >
            <svg className="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 6v6m0 0v6m0-6h6m-6 0H6" />
            </svg>
          </button>
        </div>

        {/* Error Message */}
        {error && (
          <div className="mb-3 p-2 bg-red-900/50 border border-red-700 rounded text-red-200 text-sm">
            {error}
          </div>
        )}

        {/* Create Channel Form */}
        {showCreateForm && (
          <div className="mb-4 p-3 bg-gray-800 rounded-lg border border-gray-700">
            <h3 className="text-sm font-medium mb-2">Create Group Chat</h3>
            <input
              type="text"
              value={newChannelName}
              onChange={(e) => setNewChannelName(e.target.value)}
              placeholder="Group chat name"
              className="w-full px-3 py-2 mb-2 bg-gray-700 text-white placeholder-gray-400 rounded focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
            <input
              type="text"
              value={newChannelDesc}
              onChange={(e) => setNewChannelDesc(e.target.value)}
              placeholder="Description (optional)"
              className="w-full px-3 py-2 mb-2 bg-gray-700 text-white placeholder-gray-400 rounded focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
            <div className="flex gap-2">
              <button
                onClick={createChannel}
                disabled={creating || !newChannelName.trim()}
                className="flex-1 px-3 py-1 bg-blue-600 hover:bg-blue-700 text-white rounded text-sm disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
              >
                {creating ? "Creating..." : "Create"}
              </button>
              <button
                onClick={() => {
                  setShowCreateForm(false);
                  setNewChannelName("");
                  setNewChannelDesc("");
                  setError(null);
                }}
                className="px-3 py-1 bg-gray-600 hover:bg-gray-500 text-white rounded text-sm transition-colors"
              >
                Cancel
              </button>
            </div>
          </div>
        )}

        {/* Regular Channels List */}
        {loading ? (
          <div className="text-gray-400 text-sm">Loading channels...</div>
        ) : regularChannels.length === 0 ? (
          <div className="text-gray-400 text-sm">No group chats yet. Create one to get started!</div>
        ) : (
          <div className="space-y-1 mb-6">
            {regularChannels.map((channel) => (
              <button
                key={channel.channel_id}
                onClick={() => {
                  onSelect(channel.channel_id, channel.channel_name);
                  // Clear unread count when channel is selected
                  if (unreadCounts[channel.channel_id]) {
                    setUnreadCounts(prev => ({
                      ...prev,
                      [channel.channel_id]: 0
                    }));
                  }
                }}
                className={`w-full text-left px-3 py-2 rounded-md text-sm transition-all duration-200 flex items-center justify-between group relative ${
                  selectedChannelId === channel.channel_id
                    ? "bg-gradient-to-r from-purple-500 to-pink-500 text-white shadow-lg"
                    : "text-gray-300 hover:bg-gray-800 hover:text-white"
                }`}
              >
                <div className="flex items-center flex-1 min-w-0">
                  <span className="mr-2">#</span>
                  <span className="truncate">{channel.channel_name}</span>
                </div>
                {/* Unread message indicator */}
                {unreadCounts[channel.channel_id] && unreadCounts[channel.channel_id] > 0 && (
                  <div className="flex items-center">
                    <div className="bg-red-500 text-white text-xs rounded-full px-2 py-1 min-w-[20px] h-5 flex items-center justify-center font-medium animate-pulse">
                      {unreadCounts[channel.channel_id] > 99 ? '99+' : unreadCounts[channel.channel_id]}
                    </div>
                  </div>
                )}
              </button>
            ))}
          </div>
        )}

        {/* Direct Messages Section */}
        <div className="flex items-center justify-between mb-3">
          <h2 className="text-xs font-semibold text-gray-400 uppercase tracking-wider">Direct Messages</h2>
        </div>

        {/* Direct Messages List */}
        {directMessages.length === 0 ? (
          <div className="text-gray-400 text-sm">No direct messages yet.</div>
        ) : (
          <div className="space-y-1">
            {directMessages.map((channel) => (
              <button
                key={channel.channel_id}
                onClick={() => {
                  onSelect(channel.channel_id, channel.channel_name);
                  // Clear unread count when channel is selected
                  if (unreadCounts[channel.channel_id]) {
                    setUnreadCounts(prev => ({
                      ...prev,
                      [channel.channel_id]: 0
                    }));
                  }
                }}
                className={`w-full text-left px-3 py-2 rounded-md text-sm transition-all duration-200 flex items-center justify-between group relative ${
                  selectedChannelId === channel.channel_id
                    ? "bg-gradient-to-r from-purple-500 to-pink-500 text-white shadow-lg"
                    : "text-gray-300 hover:bg-gray-800 hover:text-white"
                }`}
              >
                <div className="flex items-center flex-1 min-w-0">
                  <span className="mr-2">💬</span>
                  <span className="truncate">{channel.channel_name.replace('DM: ', '')}</span>
                </div>
                {/* Unread message indicator */}
                {unreadCounts[channel.channel_id] && unreadCounts[channel.channel_id] > 0 && (
                  <div className="flex items-center">
                    <div className="bg-red-500 text-white text-xs rounded-full px-2 py-1 min-w-[20px] h-5 flex items-center justify-center font-medium animate-pulse">
                      {unreadCounts[channel.channel_id] > 99 ? '99+' : unreadCounts[channel.channel_id]}
                    </div>
                  </div>
                )}
              </button>
            ))}
          </div>
        )}
      </div>

      {/* Friends Section */}
      <div className="border-t border-gray-700 p-4">
        <h2 className="text-xs font-semibold text-gray-400 uppercase tracking-wider mb-3">Friends</h2>
        <FriendsPanel userEmail={userEmail} onStartDirectMessage={onStartDirectMessage} />
      </div>

      {/* User Info */}
      <div className="p-4 border-t border-gray-700 bg-gray-900">
        <div className="flex items-center justify-center space-x-3">
          <button
            onClick={() => setShowProfileMenu(true)}
            className="w-10 h-10 rounded-full flex items-center justify-center hover:opacity-80 transition-all duration-200 shadow-lg overflow-hidden"
          >
            {userEmail && getProfilePicture(userEmail) ? (
              <img
                src={getProfilePicture(userEmail) || undefined}
                alt="Profile"
                className="w-10 h-10 rounded-full object-cover"
              />
            ) : (
              <div className="w-10 h-10 bg-gradient-to-br from-purple-500 to-pink-500 rounded-full flex items-center justify-center">
                <span className="text-white text-sm font-medium">
                  {userName ? userName.charAt(0).toUpperCase() : userEmail?.split('@')[0].charAt(0).toUpperCase() || 'U'}
                </span>
              </div>
            )}
          </button>
          <div className="flex-1 min-w-0 text-center">
            <p className="text-sm font-medium truncate text-white">
              {userName || userEmail || 'User'}
            </p>
            <p className="text-xs text-gray-400 truncate">
              {userEmail || 'No email'}
            </p>
          </div>
          <button
            onClick={onSignOut}
            className="w-8 h-8 rounded-full bg-red-600 hover:bg-red-700 flex items-center justify-center transition-colors"
            title="Sign Out"
          >
            <svg className="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M17 16l4-4m0 0l-4-4m4 4H7m6 4v1a3 3 0 01-3 3H6a3 3 0 01-3-3V7a3 3 0 013-3h4a3 3 0 013 3v1" />
            </svg>
          </button>
        </div>
      </div>

      {/* Profile Menu */}
      <ProfileMenu
        userEmail={userEmail}
        userName={userName}
        onSignOut={onSignOut}
        isOpen={showProfileMenu}
        onClose={() => setShowProfileMenu(false)}
      />
    </aside>
  );
}
