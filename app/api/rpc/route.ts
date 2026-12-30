import { NextResponse } from "next/server";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export const dynamic = "force-dynamic";

const PUBLIC_ACTIONS = new Set([
  "getPublicInfo",
  "getPublicGroups",
  "getImpact",
  "verifyCertificate",
]);

const ACTIONS_NOT_YET_MIGRATED = new Set([
  "getAppState", "logout", "startEmailVerification", "verifyEmailCode",
  "registerAccount", "acceptInvite", "getPublicGroups", "joinGroup",
  "requestGroupAccess", "getGroupAccessRequests", "reviewGroupAccessRequest",
  "leaveGroup", "getGroupFeed", "createGroupPost", "editPost",
  "getAttachmentData", "toggleReaction", "reportPost", "getDirectory",
  "getConversations", "startConversation", "getDirectMessages",
  "sendDirectMessage", "sendAdminMessage", "getMyAdminMessages",
  "createGroup", "createInvite", "getAdminData", "adminRemovePost",
  "reviewGroupMediaPost", "setUserStatus", "addBlockedContact",
  "removeBlockedContact", "reviewReport", "replyAdminMessage",
  "getMyProfile", "updateProfile", "updateGroup", "archiveGroup",
  "getGroupMembers", "removeMember", "setAdmin", "setAvatar",
  "removeAvatar", "adminRemoveAvatar", "getAvatars", "askAssistant",
  "createMeeting", "getMeetings", "endMeeting", "createAnnouncement",
  "getAnnouncements", "deleteAnnouncement", "getSupportInfo", "startCall",
  "respondCall", "pollNews", "getNotifications", "markNotificationsRead",
  "unreadCount", "loginWithPassword", "changePassword", "setNewPassword",
  "searchMembers", "blockMember", "unblockMember", "getBlocked",
  "deleteOwnPost", "getGroupInfo", "setGroupMute", "createPoll", "getPolls",
  "votePoll", "closePoll", "createOpportunity", "getOpportunities",
  "closeOpportunity", "reviewOpportunity", "getMySessions", "revokeSession",
  "labelSession", "exportMyData", "deleteMyAccount", "getAuditLog",
  "createEvent", "getEvents", "rsvpEvent", "cancelEvent",
  "getEventAttendees", "getBadges", "getLeaderboard", "pinPost",
  "toggleFavorite", "getFavorites", "searchAll", "translateText",
  "getPublicInfo", "getImpact", "getSiteSettings", "saveSiteSettings",
  "logHours", "adminLogHours", "getMyHours", "reviewHours",
  "generateCertificate", "verifyCertificate", "addResource", "getResources",
  "getResourceFile", "deleteResource", "backupNow", "getBackups",
  "getMatches", "createSurvey", "getSurveys", "submitSurvey",
  "getSurveyResults", "closeSurvey", "warnUser", "getWarnings",
  "getMemberCard", "ackCommunityAnnouncement", "cancelCommunityPost",
  "communityAI", "communityDocuments", "communityHome",
  "communityMediaSearch", "communityReaders", "communityScheduled",
  "communityStatusFile", "communityStatuses", "communitySummary",
  "communityTasks", "communityTyping", "editCommunityTask",
  "getBannerTranslations", "removeCommunityStatus", "saveCommunityStatus",
  "saveCommunityTask", "scheduleCommunityPost", "updateCommunityTask",
]);

export async function POST(request: Request) {
  let body: unknown;

  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ error: "Corps JSON invalide." }, { status: 400 });
  }

  if (
    !body ||
    typeof body !== "object" ||
    !("name" in body) ||
    typeof body.name !== "string" ||
    !body.name.trim() ||
    !("args" in body) ||
    !Array.isArray(body.args)
  ) {
    return NextResponse.json(
      { error: "Format RPC invalide : name et args sont obligatoires." },
      { status: 400 }
    );
  }

  const { name, args } = body as { name: string; args: unknown[] };

  if (!ACTIONS_NOT_YET_MIGRATED.has(name)) {
    return NextResponse.json(
      { error: "Action RPC inconnue.", code: "UNKNOWN_RPC_ACTION" },
      { status: 404 }
    );
  }

  // TOKEN from the former Apps Script app is deliberately not trusted.
  if (!PUBLIC_ACTIONS.has(name)) {
    try {
      const supabase = await createSupabaseServerClient();
      const { data, error } = await supabase.auth.getUser();

      if (error || !data.user) {
        return NextResponse.json(
          { error: "Authentification requise.", code: "UNAUTHENTICATED" },
          { status: 401 }
        );
      }
    } catch {
      return NextResponse.json(
        { error: "Configuration Supabase manquante côté serveur." },
        { status: 503 }
      );
    }
  }

  // Fail closed: no legacy action is reported as migrated until its
  // Supabase implementation, authorization rules and response parity tests exist.
  return NextResponse.json(
    {
      error: `L'action "${name}" est reconnue mais pas encore migrée vers Supabase.`,
      code: "RPC_NOT_MIGRATED",
      action: name,
    },
    { status: 501, headers: { "Cache-Control": "no-store" } }
  );
}
