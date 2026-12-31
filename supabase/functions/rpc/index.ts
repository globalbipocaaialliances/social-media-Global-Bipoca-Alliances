import { createClient } from "npm:@supabase/supabase-js@2";
import { executeMessagingRpc } from "./_shared/messaging.ts";
import { executeCommunityRpc } from "./_shared/community.ts";
import { executeEventsRpc } from "./_shared/events.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: cors });
const fail = (message: string, status = 400, code = "RPC_ERROR") => json({ error: message, code }, status);
const str = (v: unknown, max = 5000) => typeof v === "string" ? v.trim().slice(0, max) : "";
const emailValid = (v: string) => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v);
const sha256Hex = async (value: string) => Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value)))).map(x=>x.toString(16).padStart(2,"0")).join("");
const newInviteToken = () => Array.from(crypto.getRandomValues(new Uint8Array(32)),x=>x.toString(16).padStart(2,"0")).join("");
const client = (token?: string) => createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
  global: token ? { headers: { Authorization: "Bearer " + token } } : undefined,
});

async function run(name: string, a: unknown[], s: ReturnType<typeof client>, uid: string | null) {
  const needUser = () => { if (!uid) throw new Error("Authentification requise."); return uid; };
  const profile = async () => {
    const id = needUser();
    const { data, error } = await s.from("core_profiles").select("*").eq("id", id).single();
    if (error || !data || data.account_status !== "ACTIVE") throw new Error("Profil actif introuvable.");
    return data;
  };
  if (["getDirectory","getConversations","startConversation","getDirectMessages","sendDirectMessage","sendAdminMessage","getMyAdminMessages","replyAdminMessage","getNotifications","markNotificationsRead","unreadCount","createMeeting","getMeetings","endMeeting","startCall","respondCall","pollNews"].includes(name)) {
    return executeMessagingRpc(s, needUser(), name, a);
  }
  if (["createPoll","getPolls","votePoll","closePoll","createOpportunity","getOpportunities","closeOpportunity","reviewOpportunity"].includes(name)) {
    return executeCommunityRpc(s, needUser(), name, a);
  }
  if (["createEvent","getEvents","rsvpEvent","cancelEvent","getEventAttendees"].includes(name)) {
    return executeEventsRpc(s, needUser(), name, a);
  }
  switch (name) {
    case "getAppState": {
      if (!uid) return { accountState: "VERIFY_EMAIL", groups: [] };
      const { data: p } = await s.from("core_profiles").select("id,email,display_name,first_name,last_name,account_status,platform_role").eq("id", uid).maybeSingle();
      if (!p) return { accountState: "REGISTER", groups: [] };
      if (p.account_status !== "ACTIVE") return { accountState: p.account_status === "PENDING" ? "PENDING" : "BLOCKED", email: p.email, groups: [] };
      if (!p.first_name?.trim() || !p.last_name?.trim()) return { accountState: "REGISTER", email: p.email };
      if (p.platform_role === "ADMIN") {
        const { data: allGroups, error: allError } = await s.from("core_groups").select("id,name,description").order("name");
        if (allError) throw allError;
        return { accountState:"ACTIVE",userId:uid,email:p.email,displayName:p.display_name||p.email,isAdmin:true,groups:(allGroups||[]).map(g=>({...g,role:"ADMIN"})) };
      }
      const { data: members, error } = await s.from("core_memberships").select("group_id,role").eq("user_id", uid).eq("status", "ACTIVE");
      if (error) throw error;
      const ids = (members || []).map(x => x.group_id);
      const { data: groups, error: ge } = ids.length ? await s.from("core_groups").select("id,name,description").in("id", ids) : { data: [], error: null };
      if (ge) throw ge;
      return { accountState: "ACTIVE", userId: uid, email: p.email, displayName: p.display_name || p.email, isAdmin:false, groups: (groups || []).map(g => ({ ...g, role: members?.find(m => m.group_id === g.id)?.role || "MEMBER" })) };
    }
    case "getAdminData": {
      const admin=await profile();
      if(admin.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const [usersRes,groupsRes,postsRes,postCountRes,oppsRes,messagesRes,legacyRes,hoursRes,blockedRes]=await Promise.all([
        s.from("core_profiles").select("id,email,display_name,account_status,platform_role,plan,whatsapp_phone,avatar_storage_path,legacy_avatar_file_id,created_at").order("created_at",{ascending:false}),
        s.from("core_groups").select("id,name,description,parent_id,status").order("name"),
        s.from("core_posts").select("id,group_id,author_id,body,status,created_at").eq("status","PENDING_REVIEW").order("created_at",{ascending:false}).limit(100),
        s.from("core_posts").select("id",{count:"exact",head:true}),
        s.from("core_opportunities").select("id,title,body,category,created_by,status,created_at").eq("status","PENDING").order("created_at",{ascending:false}).limit(100),
        s.from("core_admin_messages").select("id,user_id,subject,body,status,reply,created_at").order("created_at",{ascending:false}).limit(100),
        s.rpc("core_admin_get_legacy_admin_data"),
        s.rpc("core_admin_list_volunteer_hours"),
        s.rpc("core_admin_list_blocked_contacts")
      ]);
      const err=usersRes.error||groupsRes.error||postsRes.error||postCountRes.error||oppsRes.error||messagesRes.error||legacyRes.error||hoursRes.error||blockedRes.error;
      if(err) throw err;
      const users=(usersRes.data||[]).map(u=>({
        id:u.id,name:u.display_name||u.email,email:u.email,status:u.account_status,plan:u.plan||"FREE",
        phone:u.whatsapp_phone||"",hasAvatar:!!(u.avatar_storage_path||u.legacy_avatar_file_id),
        isAdmin:u.platform_role==="ADMIN",
        owner:["tristanlutombo38@gmail.com","globalbipocaaialliances@gmail.com"].includes(String(u.email||"").toLowerCase())
      }));
      const userById=new Map(users.map(u=>[u.id,u]));
      const groups=groupsRes.data||[];
      const groupById=new Map(groups.map(g=>[g.id,g]));
      const pendingPosts=(postsRes.data||[]).map(post=>({
        id:post.id,authorName:userById.get(post.author_id)?.name||"Membre",
        groupName:groupById.get(post.group_id)?.name||"Groupe",body:post.body,attachments:[]
      }));
      const pendingOpps=(oppsRes.data||[]).map(o=>({
        id:o.id,title:o.title,body:o.body,category:o.category,
        by:userById.get(o.created_by)?.name||"Membre"
      }));
      const coreAdminMessages=(messagesRes.data||[]).map(m=>({
        id:m.id,from:userById.get(m.user_id)?.name||"Membre",subject:m.subject,body:m.body,
        status:m.status,reply:m.reply,at:m.created_at
      }));
      const legacyAdmin=legacyRes.data||{};
      const adminMessages=[...coreAdminMessages,...(legacyAdmin.adminMessages||[])];
      return {
        users,pendingPosts,adminMessages,reports:legacyAdmin.reports||[],groups:groups.map(g=>({id:g.id,name:g.name,description:g.description||"",parentId:g.parent_id||""})),
        pendingHours:hoursRes.data||[],pendingOpps,blockedContacts:blockedRes.data||[],
        stats:{members:users.length,pending:users.filter(u=>u.status==="PENDING").length,groups:groups.length,posts:postCountRes.count||0,reports:(legacyAdmin.reports||[]).length}
      };
    }
    case "getAuditLog": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {data,error}=await s.rpc("core_admin_get_legacy_admin_data");
      if(error) throw error;
      return data?.auditLog||[];
    }
    case "getAnnouncements": {
      const {data,error}=await s.rpc("core_list_public_announcements");
      if(error) throw error;
      return data||[];
    }
    case "replyAdminMessage": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80), reply=str(a[1],4000);
      const {error}=await s.rpc("core_admin_reply_legacy_message",{p_message:id,p_reply:reply});
      if(error) throw error;
      return {ok:true};
    }
    case "reviewReport": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80), hidden=!!a[1];
      const {error}=await s.rpc("core_admin_review_legacy_report",{p_report:id,p_hidden:hidden});
      if(error) throw error;
      return {ok:true};
    }
    case "createAnnouncement": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const title=str(a[0],120), body=str(a[1],2000), isPublic=!!a[2];
      const {data,error}=await s.rpc("core_admin_create_announcement",{p_title:title,p_body:body,p_public:isPublic});
      if(error) throw error;
      return {ok:true,id:data};
    }
    case "deleteAnnouncement": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80);
      const {error}=await s.rpc("core_admin_delete_announcement",{p_announcement:id});
      if(error) throw error;
      return {ok:true};
    }
    case "reviewOpportunity": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80), status=!!a[1]?"ACTIVE":"REJECTED";
      const {data,error}=await s.from("core_opportunities").update({status}).eq("id",id).eq("status","PENDING").select("id").maybeSingle();
      if(error) throw error;
      if(!data) throw new Error("Opportunité introuvable ou déjà traitée.");
      return {ok:true,status};
    }
    case "reviewGroupMediaPost": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80), approve=!!a[1];
      const {data,error}=await s.from("core_posts").update({status:approve?"ACTIVE":"REMOVED"}).eq("id",id).eq("status","PENDING_REVIEW").select("id").maybeSingle();
      if(error) throw error;
      if(!data) throw new Error("Publication introuvable ou déjà traitée.");
      return {ok:true};
    }
    case "oppOk":
    case "oppNo": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80), status=name==="oppOk"?"ACTIVE":"REJECTED";
      const {data,error}=await s.from("core_opportunities").update({status}).eq("id",id).eq("status","PENDING").select("id").maybeSingle();
      if(error) throw error;
      if(!data) throw new Error("Opportunité introuvable ou déjà traitée.");
      return {ok:true,status};
    }
    case "getSiteSettings": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {data,error}=await s.rpc("core_admin_get_settings");
      if(error) throw error;
      return data||{unavailable:false,mission:"",contact:"",impact:"",blockedWords:""};
    }
    case "saveSiteSettings": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const v=(a[0]||{}) as Record<string,unknown>;
      const {error}=await s.rpc("core_admin_save_settings",{
        p_mission:str(v.mission,1000),p_contact:str(v.contact,200),
        p_impact:str(v.impact,2000),p_blocked_words:str(v.blockedWords,1000)
      });
      if(error) throw error;
      return {ok:true};
    }
    case "warnUser": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {data,error}=await s.rpc("core_admin_warn_user",{p_user:str(a[0],80),p_reason:str(a[1],1000)});
      if(error) throw error;
      return data;
    }
    case "addBlockedContact": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {data,error}=await s.rpc("core_admin_block_contact",{p_phone:str(a[0],24),p_reason:str(a[1],500)});
      if(error) throw error;
      return {ok:true,id:data};
    }
    case "removeBlockedContact": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {error}=await s.rpc("core_admin_unblock_contact",{p_contact:str(a[0],80)});
      if(error) throw error;
      return {ok:true};
    }
    case "reviewHours": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {error}=await s.rpc("core_admin_review_hours",{p_hours:str(a[0],80),p_approve:!!a[1]});
      if(error) throw error;
      return {ok:true};
    }
    case "adminLogHours": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {data,error}=await s.rpc("core_admin_log_hours",{
        p_user:str(a[0],80),p_date:str(a[1],20),p_hours:Number(a[2]),p_activity:str(a[3],500)
      });
      if(error) throw error;
      return {ok:true,id:data};
    }
    case "adminRemoveAvatar": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {error}=await s.rpc("core_admin_remove_avatar",{p_user:str(a[0],80)});
      if(error) throw error;
      return {ok:true};
    }
    case "getBackups": {
      const p=await profile(); if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      return [];
    }
    case "setUserStatus": {
      const p = await profile();
      if (p.platform_role !== "ADMIN") throw new Error("Action réservée à un administrateur.");
      const targetId = str(a[0],80), status = str(a[1],20).toUpperCase();
      if (!targetId || !["ACTIVE","PENDING","SUSPENDED","BLOCKED"].includes(status)) throw new Error("Utilisateur ou statut invalide.");
      const { error } = await s.rpc("core_admin_set_account_status",{p_user:targetId,p_status:status});
      if (error) throw error;
      return {ok:true,status};
    }
    case "setAdmin": {
      const targetId = str(a[0],80), makeAdmin = a[1] === true;
      if (!targetId) throw new Error("Utilisateur cible manquant.");
      const { error } = await s.rpc("core_set_platform_admin",{p_user:targetId,p_make_admin:makeAdmin});
      if (error) throw error;
      return {ok:true,isAdmin:makeAdmin};
    }
    case "createAccessInvite": {
      const p=await profile();
      if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const email=str(a[0],254).toLowerCase(), phone=str(a[1],24);
      if(!emailValid(email)) throw new Error("Adresse e-mail invalide.");
      if(!/^\+[1-9][0-9]{7,14}$/.test(phone)) throw new Error("Saisissez le téléphone au format international, par exemple +243XXXXXXXXX.");
      const token=newInviteToken(), hash=await sha256Hex(token);
      const {data,error}=await s.rpc("core_create_access_invitation",{p_email:email,p_phone_e164:phone,p_token_hash:hash});
      if(error) throw error;
      return {...data,token};
    }
    case "getAccessInvitations": {
      const p=await profile();
      if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const {data,error}=await s.rpc("core_list_access_invitations");
      if(error) throw error;
      return data||[];
    }
    case "revokeAccessInvite": {
      const p=await profile();
      if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const id=str(a[0],80);
      if(!id) throw new Error("Invitation manquante.");
      const {error}=await s.rpc("core_revoke_access_invitation",{p_invitation:id});
      if(error) throw error;
      return {ok:true};
    }
    case "getMyProfile": {
      const p = await profile();
      return { id:p.id, firstName:p.first_name, lastName:p.last_name, name:p.display_name, email:p.email, birthDate:p.birth_date || "", gender:p.gender, country:p.country, region:p.region, city:p.city, bio:p.bio, discoverable:p.discoverable, phone:p.whatsapp_phone, optIn:!!p.whatsapp_opt_in_at, plan:p.plan, hasPassword:true, skills:"", interests:"", mentoring:"" };
    }
    case "updateProfile": {
      const id = needUser(), f = (a[0] || {}) as Record<string, unknown>;
      const first = str(f.firstName,40), last = str(f.lastName,40), phone = str(f.whatsappPhone,24);
      if (first.length < 2 || last.length < 2) throw new Error("Saisissez votre prénom et votre nom (2 caractères minimum chacun).");
      if (phone && !/^\+?[0-9 ()-]{7,24}$/.test(phone)) throw new Error("Le numéro WhatsApp n’a pas un format valide.");
      if (phone && f.whatsappOptIn !== true) throw new Error("Cochez le consentement WhatsApp ou retirez le numéro.");
      const { error } = await s.from("core_profiles").update({ display_name:(first+" "+last).slice(0,80), first_name:first, last_name:last, birth_date:str(f.birthDate,10)||null, gender:str(f.gender,30), country:str(f.country,100), region:str(f.region,100), city:str(f.city,100), bio:str(f.bio,200), discoverable:f.discoverable===true, whatsapp_phone:phone, whatsapp_opt_in_at:phone?new Date().toISOString():null, updated_at:new Date().toISOString() }).eq("id",id);
      if (error) throw error;
      return { ok:true, displayName:first+" "+last };
    }
    case "getPublicGroups": {
      const id = needUser();
      const { data:p, error:pe } = await s.from("core_profiles").select("platform_role").eq("id",id).single();
      if (pe) throw pe;
      let query = s.from("core_groups").select("id,name,description,parent_id,status").order("name");
      if (p?.platform_role !== "ADMIN") query = query.eq("status","ACTIVE");
      const [{ data, error }, { data:m, error:me }, { data:r, error:re }] = await Promise.all([
        query,
        s.from("core_memberships").select("group_id,role").eq("user_id",id).eq("status","ACTIVE"),
        s.from("core_group_access_requests").select("group_id").eq("user_id",id).eq("status","PENDING")
      ]);
      if (error || me || re) throw error || me || re;
      const isAdmin=p?.platform_role==="ADMIN";
      const members = new Set((m||[]).map(x=>x.group_id)), managers = new Set((m||[]).filter(x=>x.role==="ADMIN").map(x=>x.group_id)), pending = new Set((r||[]).map(x=>x.group_id));
      return (data||[]).map(g=>({id:g.id,name:g.name,description:g.description||"",parentId:g.parent_id||"",member:isAdmin||members.has(g.id),pending:pending.has(g.id),canReview:isAdmin||managers.has(g.id),status:g.status}));
    }
    case "requestGroupAccess":
    case "joinGroup": {
      const id = needUser(), groupId = str(a[0],100), message = name === "requestGroupAccess" ? str(a[1],500) : "";
      const { data:g, error:ge } = await s.from("core_groups").select("id").eq("id",groupId).eq("status","ACTIVE").maybeSingle();
      if (ge || !g) throw new Error("Groupe introuvable.");
      const { data:m, error:me } = await s.from("core_memberships").select("id").eq("group_id",groupId).eq("user_id",id).eq("status","ACTIVE").maybeSingle();
      if (me) throw me; if (m) return { ok:true, member:true };
      const { data:existing, error:ee } = await s.from("core_group_access_requests").select("id").eq("group_id",groupId).eq("user_id",id).eq("status","PENDING").maybeSingle();
      if (ee) throw ee; if (existing) return { ok:true, pending:true };
      const { error } = await s.from("core_group_access_requests").insert({group_id:groupId,user_id:id,message,status:"PENDING"});
      if (error) throw error;
      return { ok:true, pending:true };
    }
    case "leaveGroup": {
      const id = needUser(), p = await profile();
      if (p.platform_role === "ADMIN") throw new Error("L’administrateur ne peut pas quitter un groupe.");
      const { error } = await s.from("core_memberships").update({status:"LEFT"}).eq("group_id",str(a[0],100)).eq("user_id",id).eq("status","ACTIVE");
      if (error) throw error; return {ok:true};
    }
    case "getGroupFeed": {
      const id = needUser(), groupId = str(a[0],100);
      const [{data:m,error:me},{data:profileData,error:pe}] = await Promise.all([
        s.from("core_memberships").select("id").eq("group_id",groupId).eq("user_id",id).eq("status","ACTIVE").maybeSingle(),
        s.from("core_profiles").select("platform_role").eq("id",id).single()
      ]);
      if (me || pe) throw me || pe;
      if (!m && profileData?.platform_role !== "ADMIN") throw new Error("Vous devez rejoindre ce sous-groupe pour consulter ses échanges.");
      const {data,error} = await s.from("core_posts").select("id,group_id,author_id,body,status,parent_id,pinned,created_at,edited_at").eq("group_id",groupId).in("status",["ACTIVE","PENDING_REVIEW"]).order("created_at",{ascending:false}).limit(100);
      if (error) throw error;
      const posts = (data||[]).slice().reverse(), ids = [...new Set(posts.map(p=>p.author_id))];
      const [{data:authors,error:ae},{data:reactions,error:re}] = await Promise.all([
        ids.length ? s.from("core_public_profiles").select("id,display_name").in("id",ids) : Promise.resolve({data:[],error:null}),
        posts.length ? s.from("core_reactions").select("post_id,user_id,emoji").in("post_id",posts.map(p=>p.id)) : Promise.resolve({data:[],error:null})
      ]);
      if (ae || re) throw ae || re;
      return posts.filter(p=>p.status==="ACTIVE"||p.author_id===id||profileData?.platform_role==="ADMIN").map(p=>{
        const rs=(reactions||[]).filter(r=>r.post_id===p.id), counts:Record<string,number>={};
        rs.forEach(r=>counts[r.emoji]=(counts[r.emoji]||0)+1);
        return {id:p.id,groupId:p.group_id,conversationId:"",parentId:p.parent_id||"",body:p.body,deleted:false,pinned:p.pinned,status:p.status,createdAt:p.created_at,editedAt:p.edited_at||"",authorId:p.author_id,authorName:authors?.find(x=>x.id===p.author_id)?.display_name||"Membre",mine:p.author_id===id,attachments:[],reactions:counts,myReactions:rs.filter(r=>r.user_id===id).map(r=>r.emoji)};
      });
    }
    case "createGroupPost": {
      const id=needUser(), groupId=str(a[0],100), body=str(a[1],5000);
      if (!body) throw new Error("La publication est vide.");
      const [{data:m,error:me},{data:profileData,error:profileError}] = await Promise.all([
        s.from("core_memberships").select("role").eq("group_id",groupId).eq("user_id",id).eq("status","ACTIVE").maybeSingle(),
        s.from("core_profiles").select("platform_role").eq("id",id).single()
      ]);
      if(me||profileError) throw me||profileError;
      const isAdmin=profileData?.platform_role==="ADMIN";
      if(!m&&!isAdmin) throw new Error("Vous devez être membre du groupe pour publier.");
      const {data:g,error:ge}=await s.from("core_groups").select("post_mode,slow_mode,status").eq("id",groupId).maybeSingle();
      if(ge||!g||g.status!=="ACTIVE") throw new Error("Groupe introuvable ou archivé.");
      const {data:p,error:pe}=await s.from("core_posts").insert({group_id:groupId,author_id:id,body,status:g.post_mode==="MODERATED"&&!isAdmin&&m?.role!=="ADMIN"?"PENDING_REVIEW":"ACTIVE"}).select("id,status").single();
      if(pe) throw pe;
      return {ok:true,id:p.id,status:p.status};
    }
    case "toggleReaction": {
      const id=needUser(), postId=str(a[0],100), emoji=str(a[1],16);
      if(!postId||!emoji) throw new Error("Réaction invalide.");
      const {data:existing,error:ee}=await s.from("core_reactions").select("id").eq("post_id",postId).eq("user_id",id).eq("emoji",emoji).maybeSingle();
      if(ee) throw ee;
      if(existing){const {error}=await s.from("core_reactions").delete().eq("id",existing.id);if(error)throw error;return {ok:true,active:false};}
      const {error}=await s.from("core_reactions").insert({post_id:postId,user_id:id,emoji});if(error)throw error;return {ok:true,active:true};
    }
    case "createGroup": {
      const id=needUser(), d=(a[0]||{}) as Record<string,unknown>, name=str(d.name,80), description=str(d.description,1000);
      if(name.length<2) throw new Error("Le nom doit faire au moins 2 caractères.");
      const {data:g,error}=await s.from("core_groups").insert({name,description,parent_id:str(d.parentId,100)||null,created_by:id}).select("id").single();
      if(error)throw error;
      const {error:me}=await s.from("core_memberships").insert({user_id:id,group_id:g.id,role:"ADMIN",status:"ACTIVE"});
      if(me)throw me; return {ok:true,id:g.id};
    }
    case "reviewGroupAccessRequest": {
      const id=needUser(), requestId=str(a[0],100), approve=a[1]===true, note=str(a[2],500);
      const {data:r,error:re}=await s.from("core_group_access_requests").select("id,group_id,user_id").eq("id",requestId).eq("status","PENDING").maybeSingle();
      if(re||!r) throw new Error("Cette demande n’est plus en attente.");
      const p=await profile();
      if(p.platform_role!=="ADMIN"){
        const {data:m,error}=await s.from("core_memberships").select("id").eq("group_id",r.group_id).eq("user_id",id).eq("role","ADMIN").eq("status","ACTIVE").maybeSingle();
        if(error||!m) throw new Error("Vous n’êtes pas autorisé à examiner cette demande.");
      }
      if(approve){const {error}=await s.from("core_memberships").upsert({user_id:r.user_id,group_id:r.group_id,role:"MEMBER",status:"ACTIVE"},{onConflict:"user_id,group_id"});if(error)throw error;}
      const {error}=await s.from("core_group_access_requests").update({status:approve?"APPROVED":"REJECTED",reviewed_by:id,reviewed_at:new Date().toISOString(),review_note:note}).eq("id",requestId).eq("status","PENDING");
      if(error)throw error; return {ok:true,approved:approve};
    }
    default: throw new Error("Action RPC non migrée vers le backend Supabase Edge Functions.");
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", {headers:cors});
  if (req.method === "GET") return json({ok:true,service:"global-bipoca-alliances-rpc",platform:"supabase-edge-functions",version:4,auth:"supabase-auth",capabilities:["auth","profiles","groups","group-feed","reactions"]});
  if (req.method !== "POST") return fail("Method not allowed",405,"METHOD_NOT_ALLOWED");
  let body: {name?:unknown;args?:unknown};
  try { body=await req.json(); } catch { return fail("Corps JSON invalide.",400,"INVALID_JSON"); }
  if (typeof body.name !== "string" || !Array.isArray(body.args)) return fail("Format RPC invalide.",400,"INVALID_RPC");
  const name=body.name, args=body.args as unknown[];
  const authHeader=req.headers.get("Authorization") || "";
  const token=authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
  const s=client(token || undefined);
  try {
    if(name==="startEmailVerification"){
      const email=str(args[0],254).toLowerCase(), invite=str(args[1],256), phone=str(args[2],24);
      if(!emailValid(email)) return fail("Adresse e-mail invalide.",400,"INVALID_EMAIL");
      if(invite && (!/^[0-9a-f]{64}$/.test(invite) || !/^\+[1-9][0-9]{7,14}$/.test(phone))) {
        return fail("Le lien d’invitation ou le téléphone international est invalide.",400,"INVALID_INVITATION");
      }
      // OTP delivery alone never grants access. Registration is authorized atomically by
      // core_complete_registration, which binds the invite to the verified email and phone.
      const {error}=await s.auth.signInWithOtp({email,options:{shouldCreateUser:true}});
      if(error)return fail(error.message,400,"EMAIL_OTP_ERROR");
      return json({result:{ok:true}});
    }
    if(name==="verifyEmailCode"){
      const email=str(args[0],254).toLowerCase(), otp=str(args[1],12);
      if(!emailValid(email)||!otp)return fail("Adresse e-mail ou code invalide.",400,"INVALID_EMAIL_CODE");
      const {data,error}=await s.auth.verifyOtp({email,token:otp,type:"email"});
      if(error||!data.session)return fail("Code invalide ou expiré.",400,"INVALID_EMAIL_CODE");
      return json({result:{ok:true,access_token:data.session.access_token,refresh_token:data.session.refresh_token}});
    }
    if(name==="loginWithPassword"){
      const email=str(args[0],254).toLowerCase(), password=typeof args[1]==="string"?args[1]:"";
      const {data,error}=await s.auth.signInWithPassword({email,password});
      if(error||!data.session)return fail("Identifiants invalides.",401,"LOGIN_FAILED");
      return json({result:{ok:true,access_token:data.session.access_token,refresh_token:data.session.refresh_token}});
    }
    if(name==="logout"){
      // Stateless Edge Function: the browser clears its own bearer and refresh tokens.
      return json({result:{ok:true}});
    }
    const {data:auth,error:authError}=token ? await s.auth.getUser(token) : {data:{user:null},error:null};
    const uid=auth?.user?.id || null;
    if(name==="getAppState") return json({result:await run(name,args,s,uid)});
    if(!uid||authError)return fail("Authentification requise.",401,"UNAUTHENTICATED");
    if(name==="registerAccount"){
      const f=(args[0]||{}) as Record<string,unknown>, first=str(f.firstName,40), last=str(f.lastName,40), password=typeof f.password==="string"?f.password:"", confirmation=typeof f.passwordConfirm==="string"?f.passwordConfirm:"", phone=str(f.whatsappPhone,24), birth=str(f.birthDate,10), invite=str(f.inviteToken,256);
      if(first.length<2||last.length<2)return fail("Saisissez votre prénom et votre nom (2 caractères minimum).",400,"INVALID_NAME");
      if(password.length<10||!/[A-Za-z]/.test(password)||!/[0-9]/.test(password))return fail("Le mot de passe doit contenir au moins 10 caractères, une lettre et un chiffre.",400,"WEAK_PASSWORD");
      if(password!==confirmation)return fail("Les deux mots de passe ne correspondent pas.",400,"PASSWORD_MISMATCH");
      if(f.consent!==true)return fail("Vous devez accepter l’avis de confidentialité et les règles de la communauté.",400,"CONSENT_REQUIRED");
      if(invite && !/^\+[1-9][0-9]{7,14}$/.test(phone))return fail("Le téléphone doit être au format international et correspondre à l’invitation.",400,"INVALID_PHONE");
      if(!invite && phone&&!/^\+?[0-9 ()-]{7,24}$/.test(phone))return fail("Le numéro WhatsApp n’a pas un format valide.",400,"INVALID_PHONE");
      if(phone&&f.whatsappOptIn!==true)return fail("Cochez le consentement WhatsApp ou retirez le numéro.",400,"WHATSAPP_CONSENT_REQUIRED");
      if(birth&&!/^\d{4}-\d{2}-\d{2}$/.test(birth))return fail("Date de naissance invalide.",400,"INVALID_BIRTH_DATE");
      const {error:pe}=await s.auth.updateUser({password});if(pe)return fail(pe.message,400,"PASSWORD_UPDATE_FAILED");
      const hash=invite?Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(invite)))).map(x=>x.toString(16).padStart(2,"0")).join(""):null;
      const {data,error}=await s.rpc("core_complete_registration",{p_first_name:first,p_last_name:last,p_birth_date:birth||null,p_gender:str(f.gender,30)||null,p_country:str(f.country,100)||null,p_region:str(f.region,100)||null,p_city:str(f.city,100)||null,p_whatsapp_phone:phone||null,p_whatsapp_opt_in:f.whatsappOptIn===true,p_invite_token_hash:hash});
      if(error)return fail(error.message,400,"REGISTRATION_FAILED");
      return json({result:data});
    }
    if(name==="changePassword"||name==="setNewPassword"){
      const password=typeof args[name==="changePassword"?1:0]==="string"?String(args[name==="changePassword"?1:0]):"";
      if(password.length<10)return fail("Le mot de passe doit contenir au moins 10 caractères.",400,"WEAK_PASSWORD");
      const {error}=await s.auth.updateUser({password});if(error)return fail(error.message,400,"PASSWORD_UPDATE_FAILED");
      return json({result:{ok:true}});
    }
    return json({result:await run(name,args,s,uid)});
  } catch(e) {
    return fail(e instanceof Error ? e.message : "Erreur serveur.",400,"RPC_ERROR");
  }
});
