// push.ts — FCM push notification helper for Supabase Edge Functions
//
// Sends a push notification to all active FCM tokens for a player.
// Requires env var: FCM_SERVER_KEY (set in Supabase Vault, not committed).

export async function sendTurnNotification(
  service: any,
  playerId: string,
  matchId: string
): Promise<void> {
  const fcmKey = Deno.env.get("FCM_SERVER_KEY");
  if (!fcmKey) {
    console.warn("FCM_SERVER_KEY not set — skipping push notification");
    return;
  }
  const { data: tokens } = await service
    .from("push_tokens")
    .select("token, platform")
    .eq("player_id", playerId);

  if (!tokens || tokens.length === 0) return;

  const sendPromises = tokens.map(({ token }: { token: string }) =>
    _sendFcm(fcmKey, token, {
      title: "Your turn!",
      body: "Your opponent has moved. Come back and play.",
      data: { match_id: matchId, type: "your_turn" },
    })
  );
  await Promise.allSettled(sendPromises);
}

export async function sendGameOverNotification(
  service: any,
  playerId: string,
  matchId: string,
  won: boolean
): Promise<void> {
  const fcmKey = Deno.env.get("FCM_SERVER_KEY");
  if (!fcmKey) return;
  const { data: tokens } = await service.from("push_tokens").select("token").eq("player_id", playerId);
  if (!tokens || tokens.length === 0) return;
  const title = won ? "You won! 🎉" : "Game over";
  const body = won ? "Congratulations on your victory!" : "Better luck next time.";
  await Promise.allSettled(tokens.map(({ token }: { token: string }) =>
    _sendFcm(fcmKey, token, { title, body, data: { match_id: matchId, type: "game_over" } })
  ));
}

async function _sendFcm(serverKey: string, token: string, notification: any): Promise<void> {
  const payload = {
    to: token,
    notification: { title: notification.title, body: notification.body, sound: "default" },
    data: notification.data,
    priority: "high",
  };
  const resp = await fetch("https://fcm.googleapis.com/fcm/send", {
    method: "POST",
    headers: {
      "Authorization": "key=" + serverKey,
      "Content-Type": "application/json",
    },
    body: JSON.stringify(payload),
  });
  if (!resp.ok) {
    console.error("FCM send failed:", resp.status, await resp.text());
  }
}
