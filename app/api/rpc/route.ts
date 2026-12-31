import { NextResponse } from "next/server";
import { createHash } from "node:crypto";
import { createSupabaseServerClient } from "@/lib/supabase/server";
import { executeMessagingRpc } from "@/lib/rpc/messaging";
import { executeCommunityRpc } from "@/lib/rpc/community";
import { executeEventsRpc } from "@/lib/rpc/events";

export const dynamic = "force-dynamic";
type RpcBody = { name: string; args: unknown[] };
const MIGRATED = new Set([
  "getAppState", "getAdminData", "setAdmin", "setUserStatus", "registerAccount", "startEmailVerification", "verifyEmailCode", "loginWithPassword", "logout", "changePassword", "setNewPassword", "getMyProfile", "updateProfile", "getPublicGroups", "requestGroupAccess",
  "joinGroup", "leaveGroup", "getGroupFeed", "createGroupPost",
  "toggleReaction", "createGroup", "reviewGroupAccessRequest", "getDirectory", "getConversations", "startConversation",
  "getDirectMessages", "sendDirectMessage", "sendAdminMessage", "getMyAdminMessages",
  "replyAdminMessage", "getNotifications", "markNotificationsRead", "unreadCount",
  "createMeeting", "getMeetings", "endMeeting", "startCall", "respondCall", "pollNews",
  "createPoll", "getPolls", "votePoll", "closePoll", "createOpportunity",
  "getOpportunities", "closeOpportunity", "reviewOpportunity",
  "createEvent", "getEvents", "rsvpEvent", "cancelEvent", "getEventAttendees",
]);
const textArg = (v: unknown, n = 5000) => typeof v === "string" ? v.trim().slice(0, n) : "";
const fail = (error: string, status: number, code: string) =>
  NextResponse.json({ error, code }, { status, headers: { "Cache-Control": "no-store" } });

async function execute(s: Awaited<ReturnType<typeof createSupabaseServerClient>>, uid: string, name: string, a: unknown[]) {
  const profile = async () => {
    const { data, error } = await s.from("core_profiles").select("*").eq("id", uid).single();
    if (error || !data || data.account_status !== "ACTIVE") throw new Error("Profil actif introuvable.");
    return data;
  };
  if (["getDirectory","getConversations","startConversation","getDirectMessages","sendDirectMessage","sendAdminMessage","getMyAdminMessages","replyAdminMessage","getNotifications","markNotificationsRead","unreadCount","createMeeting","getMeetings","endMeeting","startCall","respondCall","pollNews"].includes(name)) {
    return executeMessagingRpc(s, uid, name, a);
  }
  if (["createPoll","getPolls","votePoll","closePoll","createOpportunity","getOpportunities","closeOpportunity","reviewOpportunity"].includes(name)) {
    return executeCommunityRpc(s, uid, name, a);
  }
  if (["createEvent","getEvents","rsvpEvent","cancelEvent","getEventAttendees"].includes(name)) {
    return executeEventsRpc(s, uid, name, a);
  }
  switch (name) {
    case "getAdminData": {
      const p=await profile();
      if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const [{data:users,error:ue},{data:groups,error:ge},{data:posts,error:pe},{data:messages,error:me},{count:postCount,error:pcError}]=await Promise.all([
        s.from("core_profiles").select("id,email,display_name,first_name,last_name,account_status,platform_role,plan,whatsapp_phone").order("created_at",{ascending:false}).limit(1000),
        s.from("core_groups").select("id,name,description,status").eq("status","ACTIVE").order("name"),
        s.from("core_posts").select("id,group_id,author_id,body,status,created_at").eq("status","PENDING_REVIEW").order("created_at",{ascending:false}).limit(200),
        s.from("core_admin_messages").select("id,user_id,subject,body,status,reply,created_at,replied_at").order("created_at",{ascending:false}).limit(200),
        s.from("core_posts").select("id",{count:"exact",head:true}).eq("status","ACTIVE")
      ]);
      if(ue) throw new Error(ue.message); if(ge) throw new Error(ge.message); if(pe) throw new Error(pe.message); if(me) throw new Error(me.message); if(pcError) throw new Error(pcError.message);
      const groupIds=[...new Set((posts||[]).map(x=>x.group_id))], authorIds=[...new Set([...(posts||[]).map(x=>x.author_id),...(messages||[]).map(x=>x.user_id)])];
      const [{data:postGroups},{data:authors}]=await Promise.all([
        groupIds.length?s.from("core_groups").select("id,name").in("id",groupIds):Promise.resolve({data:[]}),
        authorIds.length?s.from("core_public_profiles").select("id,display_name").in("id",authorIds):Promise.resolve({data:[]})
      ]);
      const active=(users||[]).filter(x=>x.account_status==="ACTIVE").length;
      return {
        users:(users||[]).map(x=>({id:x.id,name:x.display_name||[x.first_name,x.last_name].filter(Boolean).join(" ")||x.email,email:x.email,status:x.account_status,isAdmin:x.platform_role==="ADMIN",owner:false,hasAvatar:false,plan:x.plan,phone:x.whatsapp_phone})),
        groups:groups||[],
        pendingPosts:(posts||[]).map(x=>({id:x.id,body:x.body,authorName:authors?.find(a=>a.id===x.author_id)?.display_name||"Membre",groupName:postGroups?.find(g=>g.id===x.group_id)?.name||"Groupe",attachments:[]})),
        adminMessages:(messages||[]).map(x=>({id:x.id,userId:x.user_id,userName:authors?.find(a=>a.id===x.user_id)?.display_name||"Membre",subject:x.subject,body:x.body,status:x.status,reply:x.reply||"",createdAt:x.created_at,repliedAt:x.replied_at||""})),
        reports:[],pendingHours:[],
        stats:{members:active,pending:(users||[]).filter(x=>x.account_status==="PENDING").length,groups:(groups||[]).length,posts:postCount||0,reports:0}
      };
    }
    case "setUserStatus": {
      const p=await profile();
      if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const targetId=textArg(a[0],80), status=textArg(a[1],20).toUpperCase();
      if(!targetId||!["ACTIVE","PENDING","SUSPENDED","BLOCKED"].includes(status)) throw new Error("Utilisateur ou statut invalide.");
      const {error}=await s.rpc("core_admin_set_account_status",{p_user:targetId,p_status:status});
      if(error) throw new Error(error.message);
      return {ok:true,status};
    }
    case "setAdmin": {
      const targetId=textArg(a[0],80), makeAdmin=a[1]===true;
      if(!targetId) throw new Error("Utilisateur cible manquant.");
      const {error}=await s.rpc("core_set_platform_admin",{p_user:targetId,p_make_admin:makeAdmin});
      if(error) throw new Error(error.message);
      return {ok:true,isAdmin:makeAdmin};
    }
    case "getMyProfile": {
      const p = await profile();
      return { id:p.id, firstName:p.first_name, lastName:p.last_name, name:p.display_name,
        email:p.email, birthDate:p.birth_date||"", gender:p.gender, country:p.country,
        region:p.region, city:p.city, bio:p.bio, discoverable:p.discoverable,
        phone:p.whatsapp_phone, optIn:!!p.whatsapp_opt_in_at, plan:p.plan,
        hasPassword:true, skills:"", interests:"", mentoring:"" };
    }
    case "updateProfile": {
      const f = (a[0] || {}) as Record<string, unknown>;
      const first=textArg(f.firstName,40), last=textArg(f.lastName,40), phone=textArg(f.whatsappPhone,24);
      if(first.length<2||last.length<2) throw new Error("Saisissez votre prénom et votre nom (2 caractères minimum chacun).");
      if(phone&&!/^\+?[0-9 ()-]{7,24}$/.test(phone)) throw new Error("Le numéro WhatsApp n’a pas un format valide.");
      if(phone&&f.whatsappOptIn!==true) throw new Error("Cochez le consentement WhatsApp ou retirez le numéro.");
      const displayName=(first+" "+last).slice(0,80);
      const {error}=await s.from("core_profiles").update({
        display_name:displayName,first_name:first,last_name:last,birth_date:textArg(f.birthDate,10)||null,
        gender:textArg(f.gender,30),country:textArg(f.country,100),region:textArg(f.region,100),
        city:textArg(f.city,100),bio:textArg(f.bio,200),discoverable:f.discoverable===true,
        whatsapp_phone:phone,whatsapp_opt_in_at:phone?new Date().toISOString():null,updated_at:new Date().toISOString()
      }).eq("id",uid);
      if(error) throw new Error(error.message);
      return {ok:true,displayName};
    }
    case "getPublicGroups": {
      const {data,error}=await s.from("core_groups").select("id,name,description,parent_id").eq("status","ACTIVE").order("name");
      if(error) throw new Error(error.message);
      const {data:m}=await s.from("core_memberships").select("group_id,role").eq("user_id",uid).eq("status","ACTIVE");
      const {data:r}=await s.from("core_group_access_requests").select("group_id").eq("user_id",uid).eq("status","PENDING");
      const {data:p}=await s.from("core_profiles").select("platform_role").eq("id",uid).single();
      const members=new Set((m||[]).map(x=>x.group_id)), managers=new Set((m||[]).filter(x=>x.role==="ADMIN").map(x=>x.group_id)), pending=new Set((r||[]).map(x=>x.group_id));
      return (data||[]).map(g=>({id:g.id,name:g.name,description:g.description||"",parentId:g.parent_id||"",member:members.has(g.id),pending:pending.has(g.id),canReview:p?.platform_role==="ADMIN"||managers.has(g.id)}));
    }
    case "requestGroupAccess":
    case "joinGroup": {
      const groupId=textArg(a[0],100), message=name==="requestGroupAccess"?textArg(a[1],500):"";
      const {data:g}=await s.from("core_groups").select("id").eq("id",groupId).eq("status","ACTIVE").maybeSingle();
      if(!g) throw new Error("Groupe introuvable.");
      const {data:m}=await s.from("core_memberships").select("id").eq("group_id",groupId).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();
      if(m) return {ok:true,member:true};
      const {data:existing}=await s.from("core_group_access_requests").select("id").eq("group_id",groupId).eq("user_id",uid).eq("status","PENDING").maybeSingle();
      if(existing) return {ok:true,pending:true};
      const {error}=await s.from("core_group_access_requests").insert({group_id:groupId,user_id:uid,message,status:"PENDING"});
      if(error) throw new Error(error.message);
      return {ok:true,pending:true};
    }
    case "leaveGroup": {
      const p=await profile(); if(p.platform_role==="ADMIN") throw new Error("L’administrateur ne peut pas quitter un groupe.");
      const {error}=await s.from("core_memberships").update({status:"LEFT"}).eq("group_id",textArg(a[0],100)).eq("user_id",uid).eq("status","ACTIVE");
      if(error) throw new Error(error.message); return {ok:true};
    }
    case "getGroupFeed": {
      const groupId=textArg(a[0],100);
      const {data:m}=await s.from("core_memberships").select("id").eq("group_id",groupId).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();
      if(!m) throw new Error("Vous devez rejoindre ce sous-groupe pour consulter ses échanges.");
      const {data,error}=await s.from("core_posts").select("id,group_id,author_id,body,status,parent_id,pinned,created_at,edited_at").eq("group_id",groupId).in("status",["ACTIVE","PENDING_REVIEW"]).order("created_at",{ascending:false}).limit(100);
      if(error) throw new Error(error.message);
      const posts=(data||[]).slice().reverse(), ids=posts.map(p=>p.author_id);
      const {data:authors}=ids.length?await s.from("core_public_profiles").select("id,display_name").in("id",ids):{data:[]};
      const {data:reactions}=posts.length?await s.from("core_reactions").select("post_id,user_id,emoji").in("post_id",posts.map(p=>p.id)):{data:[]};
      return posts.filter(p=>p.status==="ACTIVE"||p.author_id===uid).map(p=>{
        const rs=(reactions||[]).filter(r=>r.post_id===p.id), counts:Record<string,number>={};
        rs.forEach(r=>counts[r.emoji]=(counts[r.emoji]||0)+1);
        return {id:p.id,groupId:p.group_id,conversationId:"",parentId:p.parent_id||"",body:p.body,deleted:false,pinned:p.pinned,status:p.status,createdAt:p.created_at,editedAt:p.edited_at||"",authorId:p.author_id,authorName:authors?.find(x=>x.id===p.author_id)?.display_name||"Membre",mine:p.author_id===uid,attachments:[],reactions:counts,myReactions:rs.filter(r=>r.user_id===uid).map(r=>r.emoji)};
      });
    }
    case "createGroupPost": {
      const groupId=textArg(a[0],100), body=textArg(a[1],5000), parentId=textArg(a[3],100);
      if(!body) throw new Error("Écrivez un message.");
      if(Array.isArray(a[2])&&a[2].length) throw new Error("Les pièces jointes ne sont pas encore activées dans la nouvelle API.");
      const {data:m}=await s.from("core_memberships").select("id").eq("group_id",groupId).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();
      if(!m) throw new Error("Vous devez être membre du sous-groupe.");
      const {data,error}=await s.from("core_posts").insert({group_id:groupId,author_id:uid,body,parent_id:parentId||null,status:"ACTIVE"}).select("id").single();
      if(error) throw new Error(error.message); return {ok:true,id:data.id};
    }
    case "toggleReaction": {
      const postId=textArg(a[0],100), emoji=textArg(a[1],16);
      if(!["👍","❤️","😂","👏","🙏"].includes(emoji)) throw new Error("Réaction non prise en charge.");
      const {data:old}=await s.from("core_reactions").select("id").eq("post_id",postId).eq("user_id",uid).eq("emoji",emoji).maybeSingle();
      if(old){const {error}=await s.from("core_reactions").delete().eq("id",old.id);if(error)throw new Error(error.message);return {active:false};}
      const {error}=await s.from("core_reactions").insert({post_id:postId,user_id:uid,emoji});
      if(error)throw new Error(error.message);return {active:true};
    }
    case "createGroup": {
      const d=(a[0]||{}) as Record<string,unknown>, p=await profile();
      if(p.platform_role!=="ADMIN") throw new Error("Action réservée à un administrateur.");
      const name=textArg(d.name,80), description=textArg(d.description,500);
      if(name.length<2) throw new Error("Le nom doit faire au moins 2 caractères.");
      const {data:g,error}=await s.from("core_groups").insert({name,description,parent_id:textArg(d.parentId,100)||null,created_by:uid}).select("id").single();
      if(error)throw new Error(error.message);
      const {error:me}=await s.from("core_memberships").insert({user_id:uid,group_id:g.id,role:"ADMIN",status:"ACTIVE"});
      if(me)throw new Error(me.message);return {ok:true,id:g.id};
    }
    case "reviewGroupAccessRequest": {
      const id=textArg(a[0],100), approve=a[1]===true, note=textArg(a[2],500);
      const {data:r}=await s.from("core_group_access_requests").select("id,group_id,user_id").eq("id",id).eq("status","PENDING").maybeSingle();
      if(!r)throw new Error("Cette demande n’est plus en attente.");
      const p=await profile();
      if(p.platform_role!=="ADMIN"){
        const {data:manager}=await s.from("core_memberships").select("id").eq("group_id",r.group_id).eq("user_id",uid).eq("role","ADMIN").eq("status","ACTIVE").maybeSingle();
        if(!manager)throw new Error("Vous n’êtes pas autorisé à examiner cette demande.");
      }
      if(approve){const {error}=await s.from("core_memberships").upsert({user_id:r.user_id,group_id:r.group_id,role:"MEMBER",status:"ACTIVE"},{onConflict:"user_id,group_id"});if(error)throw new Error(error.message);}
      const {error}=await s.from("core_group_access_requests").update({status:approve?"APPROVED":"REJECTED",reviewed_by:uid,reviewed_at:new Date().toISOString(),review_note:note}).eq("id",id).eq("status","PENDING");
      if(error)throw new Error(error.message);return {ok:true,approved:approve};
    }
    default: throw new Error("Action RPC non migrée.");
  }
}

export async function POST(request: Request) {
  let body: unknown;
  try { body=await request.json(); } catch { return fail("Corps JSON invalide.",400,"INVALID_JSON"); }
  if(!body||typeof body!=="object"||!("name" in body)||typeof body.name!=="string"||!("args" in body)||!Array.isArray(body.args)) return fail("Format RPC invalide.",400,"INVALID_RPC");
  const {name,args}=body as RpcBody;
  if(!MIGRATED.has(name)) return fail(`L'action "${name}" n’est pas encore migrée vers Supabase.`,501,"RPC_NOT_MIGRATED");
  try {
    const s=await createSupabaseServerClient();
    if(name==="startEmailVerification") {
      const email=textArg(args[0],254).toLowerCase();
      if(!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return fail("Adresse e-mail invalide.",400,"INVALID_EMAIL");
      const {error}=await s.auth.signInWithOtp({email,options:{shouldCreateUser:true}});
      if(error) return fail(error.message,400,"EMAIL_OTP_ERROR");
      return NextResponse.json({result:{ok:true}},{headers:{"Cache-Control":"no-store"}});
    }
    if(name==="verifyEmailCode") {
      const email=textArg(args[0],254).toLowerCase(), token=textArg(args[1],12);
      const {error}=await s.auth.verifyOtp({email,token,type:"email"});
      if(error) return fail(error.message,400,"INVALID_EMAIL_CODE");
      return NextResponse.json({result:{ok:true}},{headers:{"Cache-Control":"no-store"}});
    }
    if(name==="loginWithPassword") {
      const email=textArg(args[0],254).toLowerCase(), password=typeof args[1]==="string"?args[1]:"";
      const {error}=await s.auth.signInWithPassword({email,password});
      if(error) return fail("Identifiants invalides.",401,"LOGIN_FAILED");
      return NextResponse.json({result:{ok:true}},{headers:{"Cache-Control":"no-store"}});
    }
    if(name==="logout") {
      const {error}=await s.auth.signOut();
      if(error) return fail(error.message,400,"LOGOUT_FAILED");
      return NextResponse.json({result:{ok:true}},{headers:{"Cache-Control":"no-store"}});
    }
    const {data,error}=await s.auth.getUser();
    if(name==="registerAccount") {
      if(error||!data.user) return fail("Authentification requise. Vérifiez d’abord votre adresse e-mail.",401,"UNAUTHENTICATED");
      if(!data.user.email_confirmed_at) return fail("Adresse e-mail non vérifiée.",403,"EMAIL_NOT_VERIFIED");
      const f=(args[0]||{}) as Record<string,unknown>;
      const first=textArg(f.firstName,40), last=textArg(f.lastName,40);
      const password=typeof f.password==="string"?f.password:"";
      const confirmation=typeof f.passwordConfirm==="string"?f.passwordConfirm:"";
      const phone=textArg(f.whatsappPhone,24);
      const birthDate=textArg(f.birthDate,10);
      if(first.length<2||last.length<2) return fail("Saisissez votre prénom et votre nom (2 caractères minimum).",400,"INVALID_NAME");
      if(password.length<10||!/[A-Za-z]/.test(password)||!/[0-9]/.test(password)) return fail("Le mot de passe doit contenir au moins 10 caractères, une lettre et un chiffre.",400,"WEAK_PASSWORD");
      if(password!==confirmation) return fail("Les deux mots de passe ne correspondent pas.",400,"PASSWORD_MISMATCH");
      if(f.consent!==true) return fail("Vous devez accepter l’avis de confidentialité et les règles de la communauté.",400,"CONSENT_REQUIRED");
      if(phone&&!/^\+?[0-9 ()-]{7,24}$/.test(phone)) return fail("Le numéro WhatsApp n’a pas un format valide.",400,"INVALID_PHONE");
      if(phone&&f.whatsappOptIn!==true) return fail("Cochez le consentement WhatsApp ou retirez le numéro.",400,"WHATSAPP_CONSENT_REQUIRED");
      if(birthDate&&!/^\d{4}-\d{2}-\d{2}$/.test(birthDate)) return fail("Date de naissance invalide.",400,"INVALID_BIRTH_DATE");
      const invite=textArg(f.inviteToken,256);
      const inviteHash=invite?createHash("sha256").update(invite,"utf8").digest("hex"):null;
      const {error:passwordError}=await s.auth.updateUser({password});
      if(passwordError) return fail(passwordError.message,400,"PASSWORD_UPDATE_FAILED");
      const {data:registration,error:registrationError}=await s.rpc("core_complete_registration",{
        p_first_name:first,p_last_name:last,p_birth_date:birthDate||null,
        p_gender:textArg(f.gender,30)||null,p_country:textArg(f.country,100)||null,
        p_region:textArg(f.region,100)||null,p_city:textArg(f.city,100)||null,
        p_whatsapp_phone:phone||null,p_whatsapp_opt_in:f.whatsappOptIn===true,
        p_invite_token_hash:inviteHash
      });
      if(registrationError) return fail(registrationError.message,400,"REGISTRATION_FAILED");
      return NextResponse.json({result:registration},{headers:{"Cache-Control":"no-store"}});
    }
    if(name==="changePassword"||name==="setNewPassword") {
      if(error||!data.user) return fail("Authentification requise.",401,"UNAUTHENTICATED");
      const password=typeof args[name==="changePassword"?1:0]==="string"?String(args[name==="changePassword"?1:0]):"";
      if(password.length<10) return fail("Le mot de passe doit contenir au moins 10 caractères.",400,"WEAK_PASSWORD");
      const {error:pe}=await s.auth.updateUser({password});
      if(pe) return fail(pe.message,400,"PASSWORD_UPDATE_FAILED");
      return NextResponse.json({result:{ok:true}},{headers:{"Cache-Control":"no-store"}});
    }
    if(name==="getAppState") {
      if(error||!data.user) return NextResponse.json({result:{accountState:"VERIFY_EMAIL",groups:[]}},{headers:{"Cache-Control":"no-store"}});
      const {data:p}=await s.from("core_profiles").select("id,email,display_name,first_name,last_name,account_status,platform_role").eq("id",data.user.id).maybeSingle();
      if(!p) return NextResponse.json({result:{accountState:"REGISTER",email:data.user.email||"",groups:[]}},{headers:{"Cache-Control":"no-store"}});
      if(p.account_status!=="ACTIVE") return NextResponse.json({result:{accountState:p.account_status==="PENDING"?"PENDING":"BLOCKED",email:p.email||data.user.email||"",groups:[]}},{headers:{"Cache-Control":"no-store"}});
      // The auth trigger creates a minimal profile immediately after OTP verification.
      // Do not treat that placeholder as a completed account.
      if(!p.first_name?.trim()||!p.last_name?.trim()) return NextResponse.json({result:{accountState:"REGISTER",email:p.email||data.user.email||"",groups:[]}},{headers:{"Cache-Control":"no-store"}});
      const {data:members}=await s.from("core_memberships").select("group_id,role,status").eq("user_id",data.user.id).eq("status","ACTIVE");
      const ids=(members||[]).map(m=>m.group_id);
      const {data:groups}=ids.length?await s.from("core_groups").select("id,name,description").in("id",ids):{data:[]};
      return NextResponse.json({result:{accountState:"ACTIVE",userId:data.user.id,email:p.email||data.user.email||"",displayName:p.display_name||p.email||"Membre",isAdmin:p.platform_role==="ADMIN",groups:(groups||[]).map(g=>({...g,role:members?.find(m=>m.group_id===g.id)?.role||"MEMBER"}))}},{headers:{"Cache-Control":"no-store"}});
    }
    if(error||!data.user)return fail("Authentification requise.",401,"UNAUTHENTICATED");
    const result=await execute(s,data.user.id,name,args);
    return NextResponse.json({result},{headers:{"Cache-Control":"no-store"}});
  } catch(e) { return fail(e instanceof Error?e.message:"Erreur serveur.",400,"RPC_ERROR"); }
}
