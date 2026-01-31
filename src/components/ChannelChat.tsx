"use client";

import { useEffect, useState, useRef } from "react";
import { supabase } from "@/lib/supabaseClient";
import { useProfile } from "@/contexts/ProfileContext";
import { EmojiPicker } from "./EmojiPicker";

type Message = {
  message_id: number;
  user_email: string;
  content: string;
  created_at: string;
};

type Props = {
  channelId: string | null;
  channelName?: string | null;
  userEmail?: string | null;
};

export function ChannelChat({ channelId, channelName, userEmail }: Props) {
  const { getProfilePicture } = useProfile();
  const [messages, setMessages] = useState<Message[]>([]);
  const [newMessage, setNewMessage] = useState("");
  const [loading, setLoading] = useState(false);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [showEmojiPicker, setShowEmojiPicker] = useState(false);
  const [emojiPickerPosition, setEmojiPickerPosition] = useState({ top: 0, left: 0 });
  const messagesEndRef = useRef<HTMLDivElement>(null);
  const emojiButtonRef = useRef<HTMLButtonElement>(null);

  // Auto-scroll to bottom when new messages arrive
  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: "smooth" });
  };

  // Handle emoji button click
  const handleEmojiClick = () => {
    if (emojiButtonRef.current) {
      const rect = emojiButtonRef.current.getBoundingClientRect();
      setEmojiPickerPosition({
        top: rect.top - 400, // Position above the button
        left: rect.left - 150, // Center the picker
      });
    }
    setShowEmojiPicker(true);
  };

  // Handle emoji selection
  const handleEmojiSelect = (emoji: string) => {
    setNewMessage(prev => prev + emoji);
  };

  // Handle delete chat
  const handleDeleteChat = async () => {
    if (!channelId || !userEmail) return;

    if (!confirm(`Are you sure you want to delete this chat? This action cannot be undone.`)) {
      return;
    }

    setLoading(true);
    setError(null);
    
    try {
      // For direct messages, we need to delete the channel
      // For group chats, we need to remove the user from the channel
      if (channelName?.startsWith('DM:')) {
        // Delete the entire DM channel using direct SQL
        try {
          console.log("🗑️ Starting DM channel deletion for:", channelId);
          
          // First delete all messages (using old schema: group_id)
          const { error: messagesError } = await supabase
            .from('messages')
            .delete()
            .eq('group_id', channelId);
          
          if (messagesError) {
            console.error("Error deleting messages:", messagesError);
            throw messagesError;
          }
          console.log("✅ Messages deleted successfully");

          // Then delete all group members (using old schema: group_members)
          const { error: membersError } = await supabase
            .from('group_members')
            .delete()
            .eq('group_id', channelId);
          
          if (membersError) {
            console.error("Error deleting group members:", membersError);
            throw membersError;
          }
          console.log("✅ Group members deleted successfully");

          // Finally delete the group (using old schema: groups)
          const { error: groupError } = await supabase
            .from('groups')
            .delete()
            .eq('id', channelId);
          
          if (groupError) {
            console.error("Error deleting group:", groupError);
            throw groupError;
          }
          console.log("✅ Group deleted successfully");

          console.log("✅ DM channel deleted successfully");
          window.location.reload();
        } catch (error) {
          console.error("Error deleting DM channel:", error);
          setError(`Failed to delete chat: ${error instanceof Error ? error.message : 'Unknown error'}`);
        }
      } else {
        // Leave the group chat using direct SQL
        try {
          console.log("🚪 Leaving group chat:", channelId);
          // Get authenticated user and debug log
          const { data: { user } } = await supabase.auth.getUser();
          console.log("Supabase user before delete:", user);
          if (!user) {
            setError("Auth error: not signed in");
            return;
          }
          const email = user.email;
          console.log("Email used in delete:", email);

          // Remove user from channel (using channel_members)
          const { error: leaveError } = await supabase
            .from('channel_members')
            .delete()
            .eq('channel_id', channelId)
            .eq('user_email', email);

          if (leaveError) {
            console.error("Error leaving group:", JSON.stringify(leaveError, null, 2));
            setError("Failed to leave group: " + (leaveError.message || JSON.stringify(leaveError)));
            return;
          }
          console.log("✅ Left group successfully");

          // Check if channel is now empty and delete it if so
          const { data: remainingMembers } = await supabase
            .from('channel_members')
            .select('user_email')
            .eq('channel_id', channelId);

          if (!remainingMembers || remainingMembers.length === 0) {
            console.log("🗑️ Channel is empty, deleting it...");
            // Delete all messages
            await supabase
              .from('messages')
              .delete()
              .eq('channel_id', channelId);
            // Delete the channel
            await supabase
              .from('channels')
              .delete()
              .eq('id', channelId);
            console.log("✅ Empty channel deleted");
          }

          console.log("✅ Left channel successfully");
          window.location.reload();
        } catch (error) {
          console.error("Error leaving channel:", JSON.stringify(error, null, 2));
          setError(`Failed to leave chat: ${error instanceof Error ? error.message : JSON.stringify(error)}`);
        }
      }
    } catch (err) {
      console.error("Unexpected error deleting chat:", err);
      setError("Failed to delete chat");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  // Load messages for the current channel
  async function loadMessages(showLoading = true) {
    if (!channelId) {
      setMessages([]);
      return;
    }

    try {
      if (showLoading) {
        setLoading(true);
      }
      setError(null);
      
      const { data, error } = await supabase.rpc("get_channel_messages", { target_channel_id: channelId });
      
      if (error) {
        console.error("Error loading messages:", error);
        setError(`Failed to load messages: ${error.message}`);
        setMessages([]);
      } else {
        setMessages(data || []);
        console.log("Messages loaded:", data?.length || 0);
      }
    } catch (err) {
      console.error("Unexpected error loading messages:", err);
      setError(`Unexpected error: ${err instanceof Error ? err.message : 'Unknown error'}`);
      setMessages([]);
    } finally {
      if (showLoading) {
        setLoading(false);
      }
    }
  }

  // Send a new message
  async function sendMessage() {
    if (!newMessage.trim() || !channelId || !userEmail) {
      return;
    }

    const messageContent = newMessage.trim();
    setNewMessage("");

    try {
      setSending(true);
      setError(null);
      
      const { data, error } = await supabase.rpc("send_channel_message", {
        target_channel_id: channelId,
        message_content: messageContent,
        sender_email: userEmail
      });
      
      if (error) {
        console.error("Error sending message:", error);
        setError(`Failed to send message: ${error.message}`);
        // Restore the message if sending failed
        setNewMessage(messageContent);
      } else {
        console.log("Message sent successfully:", data);
        // Reload messages to show the new one
        await loadMessages();
      }
    } catch (err) {
      console.error("Unexpected error sending message:", err);
      setError(`Unexpected error: ${err instanceof Error ? err.message : 'Unknown error'}`);
      // Restore the message if sending failed
      setNewMessage(messageContent);
    } finally {
      setSending(false);
    }
  }

  // Handle Enter key press
  function handleKeyPress(e: React.KeyboardEvent) {
    if (e.key === 'Enter' && !e.shiftKey) {
      e.preventDefault();
      sendMessage();
    }
  }

  // Load messages when channel changes
  useEffect(() => {
    loadMessages();
  }, [channelId]);

  // Auto-refresh messages every 5 seconds (less frequent to reduce flicker)
  useEffect(() => {
    if (!channelId) return;

    const interval = setInterval(() => {
      // Only refresh if not currently loading to prevent flicker
      if (!loading) {
        loadMessages(false); // Silent refresh without loading indicator
      }
    }, 5000);

    return () => clearInterval(interval);
  }, [channelId, loading]);

  // Empty state
  if (!channelId) {
    return (
      <div className="flex-1 flex items-center justify-center bg-gray-50">
        <div className="text-center">
          <div className="w-16 h-16 bg-gray-200 rounded-full flex items-center justify-center mx-auto mb-4">
            <svg className="w-8 h-8 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M8 12h.01M12 12h.01M16 12h.01M21 12c0 4.418-4.03 8-9 8a9.863 9.863 0 01-4.255-.949L3 20l1.395-3.72C3.512 15.042 3 13.574 3 12c0-4.418 4.03-8 9-8s9 3.582 9 8z" />
            </svg>
          </div>
          <h2 className="text-xl font-semibold text-gray-900 mb-2">Welcome to Sipher Connect</h2>
          <p className="text-gray-600">Select a channel from the sidebar to start chatting</p>
        </div>
      </div>
    );
  }

  return (
    <div className="flex-1 flex flex-col bg-gray-900">
      {/* Chat Header */}
      <div className="border-b border-gray-700 p-4 bg-gray-800">
        <div className="flex items-center justify-between">
          <div className="flex items-center space-x-3">
            <div className="w-8 h-8 rounded-full bg-gradient-to-br from-purple-500 to-pink-500 flex items-center justify-center">
              <span className="text-white text-sm font-medium">
                {channelName?.startsWith('DM:') ? '💬' : '#'}
              </span>
            </div>
            <div>
              <h2 className="text-lg font-semibold text-white">
                {channelName?.startsWith('DM:') ? channelName.replace('DM: ', '') : channelName}
              </h2>
              <p className="text-sm text-gray-400">
                {channelName?.startsWith('DM:') ? 'Direct Message' : 'Group Chat'}
              </p>
            </div>
          </div>
          <button
            onClick={handleDeleteChat}
            disabled={loading}
            className="w-8 h-8 rounded-full bg-red-600 hover:bg-red-700 flex items-center justify-center transition-colors disabled:opacity-50"
            title={channelName?.startsWith('DM:') ? 'Delete Chat' : 'Leave Chat'}
          >
            <svg className="w-4 h-4 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16" />
            </svg>
          </button>
        </div>
      </div>

      {/* Messages */}
      <div className="flex-1 overflow-y-auto p-6">
        {loading ? (
          <div className="flex items-center justify-center h-full">
            <div className="text-center">
              <div className="animate-spin rounded-full h-8 w-8 border-b-2 border-blue-600 mx-auto mb-2"></div>
              <p className="text-gray-500">Loading messages...</p>
            </div>
          </div>
        ) : error ? (
          <div className="flex items-center justify-center h-full">
            <div className="text-center">
              <div className="w-12 h-12 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-3">
                <svg className="w-6 h-6 text-red-600" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
              <p className="text-red-600 font-medium">Error loading messages</p>
              <p className="text-gray-500 text-sm mt-1">{error}</p>
              <button
                onClick={() => loadMessages()}
                className="mt-3 px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 transition-colors"
              >
                Try Again
              </button>
            </div>
          </div>
        ) : messages.length === 0 ? (
          <div className="flex items-center justify-center h-full">
            <div className="text-center">
              <div className="w-12 h-12 bg-gray-100 rounded-full flex items-center justify-center mx-auto mb-3">
                <svg className="w-6 h-6 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M8 12h.01M12 12h.01M16 12h.01M21 12c0 4.418-4.03 8-9 8a9.863 9.863 0 01-4.255-.949L3 20l1.395-3.72C3.512 15.042 3 13.574 3 12c0-4.418 4.03-8 9-8s9 3.582 9 8z" />
                </svg>
              </div>
              <p className="text-gray-500 font-medium">No messages yet</p>
              <p className="text-gray-400 text-sm mt-1">Be the first to start the conversation!</p>
            </div>
          </div>
        ) : (
          <div className="space-y-6">
            {messages.map((message) => {
              const isCurrentUser = message.user_email === userEmail;
              return (
                <div key={message.message_id} className={`flex ${isCurrentUser ? 'justify-start' : 'justify-end'}`}>
                  <div className={`flex items-start space-x-3 max-w-[75%] ${isCurrentUser ? 'flex-row' : 'flex-row-reverse'}`}>
                    {/* Profile Picture */}
                    <div className="w-10 h-10 rounded-full flex items-center justify-center flex-shrink-0 shadow-lg overflow-hidden">
                      {getProfilePicture(message.user_email) ? (
                        <img
                          src={getProfilePicture(message.user_email) || undefined}
                          alt="Profile"
                          className="w-10 h-10 rounded-full object-cover"
                        />
                      ) : (
                        <div className={`w-10 h-10 rounded-full flex items-center justify-center ${
                          isCurrentUser 
                            ? 'bg-gradient-to-br from-purple-500 to-pink-500' 
                            : 'bg-gradient-to-br from-pink-500 to-red-500'
                        }`}>
                          <span className="text-white text-sm font-bold">
                            {message.user_email.split('@')[0].charAt(0).toUpperCase()}
                          </span>
                        </div>
                      )}
                    </div>
                    
                    {/* Message Content */}
                    <div className="flex flex-col">
                      {/* Name and Time */}
                      <div className={`flex items-center space-x-2 mb-2 ${isCurrentUser ? 'justify-start' : 'justify-end'}`}>
                        <span className="text-sm font-medium text-gray-300">
                          {message.user_email.split('@')[0]}
                        </span>
                        <span className="text-xs text-gray-500">
                          {new Date(message.created_at).toLocaleTimeString([], {
                            hour: '2-digit',
                            minute: '2-digit'
                          })}
                        </span>
                      </div>
                      
                      {/* Message Bubble */}
                      <div className={`relative rounded-2xl px-4 py-3 shadow-lg ${
                        isCurrentUser 
                          ? 'bg-gradient-to-r from-purple-500 to-pink-500 text-white' 
                          : 'bg-gradient-to-r from-pink-500 to-red-500 text-white'
                      }`}>
                        <p className="text-sm leading-relaxed break-words">{message.content}</p>
                        
                        {/* Glow effect */}
                        <div className={`absolute inset-0 rounded-2xl opacity-20 blur-sm ${
                          isCurrentUser 
                            ? 'bg-gradient-to-r from-purple-400 to-pink-400' 
                            : 'bg-gradient-to-r from-pink-400 to-red-400'
                        }`}></div>
                      </div>
                    </div>
                  </div>
                </div>
              );
            })}
            <div ref={messagesEndRef} />
          </div>
        )}
      </div>

      {/* Message Input */}
      <div className="border-t border-gray-700 p-6 bg-gray-800 relative">
        {error && (
          <div className="mb-4 p-3 bg-red-900/50 border border-red-700 rounded-lg">
            <p className="text-sm text-red-300">{error}</p>
          </div>
        )}
        <div className="flex space-x-4">
          <div className="flex-1 relative">
            <input
              type="text"
              value={newMessage}
              onChange={(e) => setNewMessage(e.target.value)}
              onKeyPress={handleKeyPress}
              placeholder={`Type a message...`}
              className="w-full px-4 py-3 bg-gray-700 text-white placeholder-gray-400 rounded-2xl focus:outline-none focus:ring-2 focus:ring-purple-500 focus:border-transparent border border-gray-600"
              disabled={sending}
            />
            <button
              ref={emojiButtonRef}
              type="button"
              className="absolute right-3 top-1/2 transform -translate-y-1/2 text-gray-400 hover:text-white transition-colors"
              onClick={handleEmojiClick}
            >
              <span className="text-lg">😊</span>
            </button>
          </div>
          <button
            onClick={sendMessage}
            disabled={!newMessage.trim() || sending}
            className="px-6 py-3 bg-gradient-to-r from-purple-500 to-pink-500 text-white rounded-2xl hover:from-purple-600 hover:to-pink-600 focus:outline-none focus:ring-2 focus:ring-purple-500 focus:ring-offset-2 focus:ring-offset-gray-800 disabled:opacity-50 disabled:cursor-not-allowed transition-all duration-200 flex items-center space-x-2 shadow-lg"
          >
            {sending ? (
              <>
                <div className="animate-spin rounded-full h-4 w-4 border-b-2 border-white"></div>
                <span>Sending...</span>
              </>
            ) : (
              <>
                <svg className="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M12 19l9 2-9-18-9 18 9-2zm0 0v-8" />
                </svg>
              </>
            )}
          </button>
        </div>
      </div>

      {/* Emoji Picker */}
      <EmojiPicker
        isOpen={showEmojiPicker}
        onClose={() => setShowEmojiPicker(false)}
        onEmojiSelect={handleEmojiSelect}
        position={emojiPickerPosition}
      />
    </div>
  );
}

