"use client";

import { useEffect, useState } from "react";
import { supabase } from "@/lib/supabaseClient";
import { useProfile } from "@/contexts/ProfileContext";

type Friend = { 
  friend_email: string; 
  friendship_created_at: string; 
};

type IncomingRequest = { 
  request_id: string; 
  from_email: string; 
  created_at: string; 
};

type OutgoingRequest = { 
  request_id: string; 
  to_email: string; 
  created_at: string; 
};

type Props = {
  userEmail?: string | null;
  onStartDirectMessage?: (friendEmail: string, friendName: string) => void;
};

export function FriendsPanel({ userEmail, onStartDirectMessage }: Props) {
  const { getProfilePicture } = useProfile();
  const [friends, setFriends] = useState<Friend[]>([]);
  const [incoming, setIncoming] = useState<IncomingRequest[]>([]);
  const [outgoing, setOutgoing] = useState<OutgoingRequest[]>([]);
  const [email, setEmail] = useState("");
  const [message, setMessage] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function load() {
    if (!userEmail) {
      setFriends([]);
      setIncoming([]);
      setOutgoing([]);
      return;
    }

    console.log("🔄 Loading friends and requests for:", userEmail);
    
    try {
      const [friendsResult, incomingResult, outgoingResult] = await Promise.all([
        supabase.rpc("list_friends", { user_email_param: userEmail }),
        supabase.rpc("list_incoming_requests", { user_email_param: userEmail }),
        supabase.rpc("list_outgoing_requests", { user_email_param: userEmail }),
      ]);
      
      console.log("📊 Friends result:", friendsResult);
      console.log("📊 Incoming requests result:", incomingResult);
      console.log("📊 Outgoing requests result:", outgoingResult);
      
      if (!friendsResult.error && friendsResult.data) {
        setFriends(friendsResult.data);
      } else {
        console.error("Error loading friends:", friendsResult.error);
        setFriends([]);
      }
      
      if (!incomingResult.error && incomingResult.data) {
        setIncoming(incomingResult.data);
      } else {
        console.error("Error loading incoming requests:", incomingResult.error);
        setIncoming([]);
      }
      
      if (!outgoingResult.error && outgoingResult.data) {
        setOutgoing(outgoingResult.data);
      } else {
        console.error("Error loading outgoing requests:", outgoingResult.error);
        setOutgoing([]);
      }
    } catch (error) {
      console.error("Unexpected error loading friends:", error);
      setFriends([]);
      setIncoming([]);
      setOutgoing([]);
    }
  }

  useEffect(() => {
    load();
  }, [userEmail]);

  async function sendRequest() {
    if (!userEmail || !email.trim()) {
      setMessage("Please enter a valid email address");
      return;
    }

    setMessage(null);
    setLoading(true);
    console.log("📤 Sending friend request from:", userEmail, "to:", email);
    
    try {
      const { data, error } = await supabase.rpc("send_friend_request", { 
        from_email_param: userEmail,
        to_email_param: email.trim()
      });
      
      console.log("📤 Friend request result:", { data, error });
      
      if (error) {
        setMessage(error.message);
        console.error("❌ Friend request error:", error);
      } else {
        setMessage("Friend request sent!");
        setEmail("");
        // Reload friends list after sending request
        await load();
        // Auto-hide success message after 3 seconds
        setTimeout(() => setMessage(null), 3000);
      }
    } catch (err) {
      console.error("Unexpected error sending friend request:", err);
      setMessage("Failed to send friend request");
    } finally {
      setLoading(false);
    }
  }

  async function respond(requestId: string, approve: boolean) {
    setMessage(null);
    console.log("📝 Responding to friend request:", { requestId, approve });
    
    try {
      const { error } = await supabase.rpc("respond_friend_request", { 
        request_id_param: requestId,
        approve_param: approve 
      });
      
      console.log("📝 Friend request response result:", { error });
      
      if (error) {
        setMessage(error.message);
        console.error("❌ Friend request response error:", error);
      } else {
        setMessage(approve ? "Friend request accepted!" : "Friend request declined.");
        setTimeout(() => setMessage(null), 3000);
      }
      
      await load();
    } catch (err) {
      console.error("Unexpected error responding to friend request:", err);
      setMessage("Failed to respond to friend request");
    }
  }

  async function deleteFriend(friendEmail: string) {
    if (!userEmail) return;

    if (!confirm(`Are you sure you want to remove ${friendEmail} from your friends?`)) {
      return;
    }

    setMessage(null);
    setLoading(true);
    console.log("🗑️ Deleting friend:", friendEmail);
    
    try {
      // Get current user's auth ID
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        throw new Error("User not authenticated");
      }
      
      // Get friend's auth ID using RPC function (since we can't directly query auth.users)
      const { data: friendData, error: friendError } = await supabase.rpc('get_user_id_by_email', {
        user_email: friendEmail
      });
      
      let deleteError = null;
      
      if (friendError || !friendData) {
        // Fallback: try to get friend ID from friend_edges table
        const { data: existingFriendship } = await supabase
          .from('friend_edges')
          .select('friend_id')
          .eq('user_id', user.id)
          .limit(1);
        
        if (!existingFriendship || existingFriendship.length === 0) {
          throw new Error("Friend not found");
        }
        
        // Delete friendship using direct SQL (both directions)
        const { error } = await supabase
          .from('friend_edges')
          .delete()
          .or(`and(user_id.eq.${user.id},friend_id.eq.${existingFriendship[0].friend_id}),and(user_id.eq.${existingFriendship[0].friend_id},friend_id.eq.${user.id})`);
          
        deleteError = error;
      } else {
        // Delete friendship using direct SQL (both directions)
        const { error } = await supabase
          .from('friend_edges')
          .delete()
          .or(`and(user_id.eq.${user.id},friend_id.eq.${friendData}),and(user_id.eq.${friendData},friend_id.eq.${user.id})`);
          
        deleteError = error;
      }
      
      if (deleteError) {
        console.error("Error deleting friend:", deleteError);
        setMessage(`Failed to delete friend: ${deleteError.message}`);
      } else {
        console.log("✅ Friend deleted successfully");
        setMessage("Friend removed successfully");
        load(); // Reload the lists
      }
    } catch (err) {
      console.error("Unexpected error deleting friend:", err);
      setMessage("Failed to delete friend");
    }
  }

  return (
    <div className="space-y-3">
      {/* Add Friend Section */}
      <div className="px-2">
        <div className="flex items-center gap-2 mb-2">
          <input
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            placeholder="Add friend by email"
            className="flex-1 px-2 py-1 text-xs rounded bg-gray-700 text-white placeholder-gray-400 focus:outline-none focus:ring-1 focus:ring-purple-500"
          />
          <button
            onClick={sendRequest}
            disabled={loading || !email.trim()}
            className="px-2 py-1 text-xs bg-purple-600 hover:bg-purple-700 text-white rounded disabled:opacity-50 transition-colors"
          >
            {loading ? "..." : "Add"}
          </button>
        </div>
      </div>

      {/* Friends List */}
      <div className="space-y-1">
        {friends.length === 0 ? (
          <div className="text-sm text-gray-400 px-2">No friends yet.</div>
        ) : (
          friends.map((f) => (
            <div key={f.friend_email} className="flex items-center justify-between px-2 py-1.5 rounded hover:bg-gray-700 transition-colors">
              <div className="flex items-center space-x-3 flex-1 cursor-pointer" onClick={() => onStartDirectMessage?.(f.friend_email, f.friend_email)}>
                <div className="w-6 h-6 rounded-full flex items-center justify-center overflow-hidden">
                  {getProfilePicture(f.friend_email) ? (
                    <img
                      src={getProfilePicture(f.friend_email) || undefined}
                      alt="Profile"
                      className="w-6 h-6 rounded-full object-cover"
                    />
                  ) : (
                    <div className="w-6 h-6 bg-purple-500 rounded-full flex items-center justify-center text-white text-xs font-medium">
                      {f.friend_email.split('@')[0].charAt(0).toUpperCase()}
                    </div>
                  )}
                </div>
                <span className="text-sm text-gray-300">{f.friend_email}</span>
              </div>
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  deleteFriend(f.friend_email);
                }}
                className="w-6 h-6 rounded-full bg-red-600 hover:bg-red-700 flex items-center justify-center transition-colors"
                title="Remove friend"
              >
                <svg className="w-3 h-3 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
          ))
        )}
      </div>
      
      {/* Incoming Requests */}
      {incoming.length > 0 && (
        <div className="space-y-2">
          <div className="text-xs text-gray-400 px-2 font-medium">Incoming Requests</div>
          {incoming.map((r) => (
            <div key={r.request_id} className="flex items-center justify-between px-2 py-1.5 rounded bg-gray-700">
              <div className="flex items-center space-x-2">
                <div className="w-6 h-6 rounded-full flex items-center justify-center overflow-hidden">
                  {getProfilePicture(r.from_email) ? (
                    <img
                      src={getProfilePicture(r.from_email) || undefined}
                      alt="Profile"
                      className="w-6 h-6 rounded-full object-cover"
                    />
                  ) : (
                    <div className="w-6 h-6 bg-blue-500 rounded-full flex items-center justify-center text-white text-xs font-medium">
                      {r.from_email.split('@')[0].charAt(0).toUpperCase()}
                    </div>
                  )}
                </div>
                <span className="text-sm text-gray-300">{r.from_email}</span>
              </div>
              <div className="flex gap-1">
                <button onClick={() => respond(r.request_id, true)} className="px-2 py-1 rounded bg-green-600 hover:bg-green-700 text-white text-xs transition-colors">
                  ✓
                </button>
                <button onClick={() => respond(r.request_id, false)} className="px-2 py-1 rounded bg-gray-600 hover:bg-gray-500 text-white text-xs transition-colors">
                  ✗
                </button>
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Outgoing Requests */}
      {outgoing.length > 0 && (
        <div className="space-y-2">
          <div className="text-xs text-gray-400 px-2 font-medium">Sent Requests</div>
          {outgoing.map((r) => (
            <div key={r.request_id} className="flex items-center space-x-2 px-2 py-1.5 rounded bg-gray-700">
              <div className="w-6 h-6 rounded-full flex items-center justify-center overflow-hidden">
                {getProfilePicture(r.to_email) ? (
                  <img
                    src={getProfilePicture(r.to_email) || undefined}
                    alt="Profile"
                    className="w-6 h-6 rounded-full object-cover"
                  />
                ) : (
                  <div className="w-6 h-6 bg-yellow-500 rounded-full flex items-center justify-center text-white text-xs font-medium">
                    {r.to_email.split('@')[0].charAt(0).toUpperCase()}
                  </div>
                )}
              </div>
              <span className="text-sm text-gray-300">{r.to_email}</span>
              <span className="text-xs text-gray-500 ml-auto">Pending</span>
            </div>
          ))}
        </div>
      )}
      
      {/* Toast Message */}
      {message && (
        <div className="fixed top-4 right-4 z-50 bg-gray-800 border border-gray-600 rounded-lg px-4 py-2 text-sm text-green-400 shadow-lg">
          {message}
        </div>
      )}
    </div>
  );
}


