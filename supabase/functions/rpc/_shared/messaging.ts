import type { SupabaseClient } from "@supabase/supabase-js";

const txt=(v:unknown,n=5000)=>typeof v==="string"?v.trim().slice(0,n):"";
function fail(m:string): never { throw new Error(m); }

export async function executeMessagingRpc(s:SupabaseClient,uid:string,name:string,a:unknown[]):Promise<unknown>{
  const profile=async()=>{const {data,error}=await s.from("core_profiles").select("*").eq("id",uid).single();if(error||!data||data.account_status!=="ACTIVE")fail("Profil actif introuvable.");return data;};
  switch(name){
    case "getDirectory":{
      const p=await profile();
      if(p.platform_role==="ADMIN"){
        const {data:users,error}=await s.from("core_profiles").select("id,display_name").eq("account_status","ACTIVE").neq("id",uid).order("display_name").limit(1000);
        if(error)fail(error.message);
        return (users||[]).map(x=>({id:x.id,name:x.display_name}));
      }
      const {data:m,error}=await s.from("core_memberships").select("group_id").eq("user_id",uid).eq("status","ACTIVE");if(error)fail(error.message);
      const gids=(m||[]).map(x=>x.group_id);if(!gids.length)return [];
      const {data:peers,error:e}=await s.from("core_memberships").select("user_id").in("group_id",gids).eq("status","ACTIVE");if(e)fail(e.message);
      const ids=[...new Set((peers||[]).map(x=>x.user_id).filter(x=>x!==uid))];if(!ids.length)return [];
      const {data:users,error:ue}=await s.from("core_public_profiles").select("id,display_name").in("id",ids);if(ue)fail(ue.message);
      return (users||[]).map(x=>({id:x.id,name:x.display_name}));
    }
    case "startConversation":{
      const other=txt(a[0],100);if(!other)fail("Membre introuvable.");
      if(other!==uid){const {data, error}=await s.rpc("core_can_message",{p_other:other});if(error||data!==true)fail("Vous ne pouvez pas écrire à ce membre : il est bloqué ou ne partage aucun groupe avec vous.");}
      const {data:mine,error}=await s.from("core_conversation_participants").select("conversation_id").eq("user_id",uid);if(error)fail(error.message);
      const cids=(mine||[]).map(x=>x.conversation_id);let cid:string|undefined;
      if(cids.length){const {data:ps,error:pe}=await s.from("core_conversation_participants").select("conversation_id,user_id").in("conversation_id",cids);if(pe)fail(pe.message);
        const wanted=(other===uid?[uid]:[uid,other]).sort(), grouped=new Map<string,string[]>();
        (ps||[]).forEach(x=>grouped.set(x.conversation_id,[...(grouped.get(x.conversation_id)||[]),x.user_id]));
        cid=[...grouped.entries()].find(([,ids])=>ids.length===wanted.length&&ids.slice().sort().every((v,i)=>v===wanted[i]))?.[0];
      }
      if(!cid){const {data:c,error:ce}=await s.from("core_conversations").insert({created_by:uid,is_self_note:other===uid}).select("id").single();if(ce)fail(ce.message);cid=c.id;
        const {error:me}=await s.from("core_conversation_participants").insert({conversation_id:cid,user_id:uid});if(me)fail(me.message);
        if(other!==uid){const {error:oe}=await s.from("core_conversation_participants").insert({conversation_id:cid,user_id:other});if(oe)fail(oe.message);}
      }
      const {data:p}=await s.from("core_profiles").select("display_name").eq("id",other).maybeSingle();
      return {id:cid,name:other===uid?"Mes notes":p?.display_name||"Membre",otherId:other};
    }
    case "getConversations":{
      const {data:mine,error}=await s.from("core_conversation_participants").select("conversation_id,last_read_at").eq("user_id",uid);if(error)fail(error.message);
      const ids=(mine||[]).map(x=>x.conversation_id);if(!ids.length)return [];
      const [{data:parts,error:pe},{data:convs,error:ce},{data:msgs,error:me}]=await Promise.all([
        s.from("core_conversation_participants").select("conversation_id,user_id").in("conversation_id",ids),
        s.from("core_conversations").select("id,created_at,updated_at,last_message_at,is_self_note").in("id",ids).eq("status","ACTIVE"),
        s.from("core_direct_messages").select("id,conversation_id,sender_id,body,status,created_at").in("conversation_id",ids).in("status",["ACTIVE","DELETED"]).order("created_at",{ascending:false})
      ]);if(pe||ce||me)fail(pe?.message||ce?.message||me?.message||"Erreur de lecture.");
      const otherIds=[...new Set((parts||[]).map(x=>x.user_id).filter(x=>x!==uid))];
      const {data:users}=otherIds.length?await s.from("core_public_profiles").select("id,display_name").in("id",otherIds):{data:[]};
      return (convs||[]).map(c=>{const ps=(parts||[]).filter(x=>x.conversation_id===c.id),self=c.is_self_note||ps.length===1,other=ps.find(x=>x.user_id!==uid)?.user_id,read=(mine||[]).find(x=>x.conversation_id===c.id)?.last_read_at||"",mm=(msgs||[]).filter(x=>x.conversation_id===c.id),last=mm[0];
        return {id:c.id,otherId:self?uid:other,self,unread:mm.filter(x=>x.status==="ACTIVE"&&x.sender_id!==uid&&(!read||x.created_at>read)).length,name:self?"Mes notes":users?.find(x=>x.id===other)?.display_name||"Membre",lastMessage:last?(last.status==="DELETED"?"🚫 Message supprimé":last.body||"📎"):"",lastAt:last?.created_at||c.created_at,updatedAt:c.last_message_at||c.updated_at};
      }).sort((x,y)=>String(y.updatedAt).localeCompare(String(x.updatedAt)));
    }
    case "getDirectMessages":{
      const cid=txt(a[0],100),before=txt(a[1],100);
      const {data:p,error}=await s.from("core_conversation_participants").select("user_id").eq("conversation_id",cid).eq("user_id",uid).maybeSingle();if(error||!p)fail("Conversation inaccessible.");
      let q=s.from("core_direct_messages").select("id,conversation_id,sender_id,body,status,parent_id,created_at,edited_at").eq("conversation_id",cid).in("status",["ACTIVE","DELETED","PENDING_REVIEW"]).order("created_at",{ascending:false}).limit(150);
      if(before){const {data:b}=await s.from("core_direct_messages").select("created_at").eq("id",before).maybeSingle();if(b?.created_at)q=q.lt("created_at",b.created_at);}
      const {data:msgs,error:me}=await q;if(me)fail(me.message);
      const list=(msgs||[]).slice().reverse(),ids=[...new Set(list.map(x=>x.sender_id))],{data:users}=ids.length?await s.from("core_public_profiles").select("id,display_name").in("id",ids):{data:[]};
      const out=list.filter(x=>x.status!=="PENDING_REVIEW"||x.sender_id===uid).map(x=>({id:x.id,groupId:"",conversationId:cid,parentId:x.parent_id||"",body:x.status==="DELETED"?"":x.body,deleted:x.status==="DELETED",pinned:false,status:x.status,createdAt:x.created_at,editedAt:x.edited_at||"",authorId:x.sender_id,authorName:users?.find(u=>u.id===x.sender_id)?.display_name||"Membre",mine:x.sender_id===uid,attachments:[],reactions:{},myReactions:[],readByPeer:false}));
      if(!before){const {error:e}=await s.from("core_conversation_participants").update({last_read_at:new Date().toISOString()}).eq("conversation_id",cid).eq("user_id",uid);if(e)fail(e.message);}
      return out;
    }
    case "sendDirectMessage":{
      const cid=txt(a[0],100),body=txt(a[1],5000),parent=txt(a[3],100);if(!body)fail("Écrivez un message.");
      if(Array.isArray(a[2])&&a[2].length)fail("Les pièces jointes ne sont pas encore activées dans la nouvelle API.");
      const {data:p,error:pe}=await s.from("core_conversation_participants").select("user_id").eq("conversation_id",cid).eq("user_id",uid).maybeSingle();if(pe||!p)fail("Conversation inaccessible.");
      const {data:m,error}=await s.from("core_direct_messages").insert({conversation_id:cid,sender_id:uid,body,parent_id:parent||null}).select("id,created_at").single();if(error)fail(error.message);
      await s.from("core_conversations").update({updated_at:m.created_at,last_message_at:m.created_at}).eq("id",cid);
      const {data:peers}=await s.from("core_conversation_participants").select("user_id").eq("conversation_id",cid).neq("user_id",uid);
      const {data:sender}=await s.from("core_profiles").select("display_name").eq("id",uid).single();
      for(const x of peers||[]){const {error:ne}=await s.rpc("core_emit_notification",{p_user:x.user_id,p_type:"MESSAGE",p_title:"💬 "+(sender?.display_name||"Nouveau message"),p_body:body.slice(0,200),p_context:"conversation",p_context_id:cid});if(ne)fail(ne.message);}
      return {ok:true,id:m.id};
    }
    case "sendAdminMessage":{
      const subject=txt(a[0],120),body=txt(a[1],2000);if(!subject||!body)fail("Indiquez un objet et un message.");
      const {count,error:ce}=await s.from("core_admin_messages").select("id",{count:"exact",head:true}).eq("user_id",uid).gte("created_at",new Date(Date.now()-86400000).toISOString());
      if(ce)fail(ce.message);if((count||0)>=5)fail("Limite atteinte : 5 messages par jour à l’administration.");
      const {error}=await s.from("core_admin_messages").insert({user_id:uid,subject,body});if(error)fail(error.message);return {ok:true};
    }
    case "getMyAdminMessages":{
      const {data,error}=await s.from("core_admin_messages").select("id,subject,body,created_at,status,reply").eq("user_id",uid).order("created_at",{ascending:false});if(error)fail(error.message);
      return (data||[]).map(x=>({id:x.id,subject:x.subject,body:x.body,createdAt:x.created_at,status:x.status,reply:x.reply||""}));
    }
    case "replyAdminMessage":{
      const id=txt(a[0],100),reply=txt(a[1],2000),p=await profile();if(p.platform_role!=="ADMIN")fail("Action réservée à un administrateur.");if(!reply)fail("Écrivez une réponse.");
      const {data:m,error:me}=await s.from("core_admin_messages").select("id,user_id").eq("id",id).maybeSingle();if(me||!m)fail("Message introuvable.");
      const {error}=await s.from("core_admin_messages").update({status:"ANSWERED",reply,replied_at:new Date().toISOString()}).eq("id",id);if(error)fail(error.message);
      const {error:ne}=await s.rpc("core_emit_notification",{p_user:m.user_id,p_type:"ADMIN",p_title:"📩 Réponse de l’administration",p_body:reply.slice(0,200),p_context:"admin_message",p_context_id:id});if(ne)fail(ne.message);return {ok:true};
    }
    case "getNotifications":{
      const {data,error}=await s.from("core_notifications").select("id,type,title,body,created_at,read_at").eq("user_id",uid).order("created_at",{ascending:false}).limit(30);if(error)fail(error.message);
      const rows=data||[];return {unread:rows.filter(x=>!x.read_at).length,items:rows.map(x=>({id:x.id,type:x.type,title:x.title,body:x.body,createdAt:x.created_at,read:!!x.read_at}))};
    }
    case "unreadCount":{
      const {count,error}=await s.from("core_notifications").select("id",{count:"exact",head:true}).eq("user_id",uid).is("read_at",null);if(error)fail(error.message);return count||0;
    }
    case "markNotificationsRead":{
      const {error}=await s.from("core_notifications").update({read_at:new Date().toISOString()}).eq("user_id",uid).is("read_at",null);if(error)fail(error.message);return {ok:true};
    }
    case "createMeeting":{
      const gid=txt(a[0],100),title=txt(a[1],120),raw=txt(a[2],40);if(title.length<3)fail("Donnez un titre d’au moins 3 caractères.");
      const {data:m}=await s.from("core_memberships").select("id").eq("group_id",gid).eq("user_id",uid).eq("status","ACTIVE").maybeSingle(),p=await profile();if(!m&&p.platform_role!=="ADMIN")fail("Vous devez être membre du groupe.");
      const start=raw?new Date(raw):null;if(start&&isNaN(start.getTime()))fail("Date invalide.");
      const room="BIPOCA-"+crypto.randomUUID().replace(/-/g,"").slice(0,16);
      const {data:c,error}=await s.from("core_meetings").insert({group_id:gid,title,room,starts_at:start?.toISOString()||null,created_by:uid}).select("id").single();if(error)fail(error.message);
      const {data:members}=await s.from("core_memberships").select("user_id").eq("group_id",gid).eq("status","ACTIVE").neq("user_id",uid);
      for(const x of members||[]){const {error:ne}=await s.rpc("core_emit_notification",{p_user:x.user_id,p_type:"MEETING",p_title:"📹 "+title,p_body:"Une réunion de groupe est programmée.",p_context:"meeting",p_context_id:c.id});if(ne)fail(ne.message);}
      return {ok:true,id:c.id};
    }
    case "getMeetings":{
      const {data:m}=await s.from("core_memberships").select("group_id").eq("user_id",uid).eq("status","ACTIVE"),{data:p}=await s.from("core_profiles").select("platform_role").eq("id",uid).single();
      const gids=(m||[]).map(x=>x.group_id);if(!gids.length&&p?.platform_role!=="ADMIN")return [];
      let q=s.from("core_meetings").select("id,title,group_id,room,starts_at,created_by,created_at").eq("status","ACTIVE").gte("created_at",new Date(Date.now()-86400000).toISOString()).order("starts_at");
      if(p?.platform_role!=="ADMIN")q=q.in("group_id",gids);const {data,error}=await q;if(error)fail(error.message);
      const g=[...new Set((data||[]).map(x=>x.group_id))],u=[...new Set((data||[]).map(x=>x.created_by))];
      const {data:groups}=g.length?await s.from("core_groups").select("id,name").in("id",g):{data:[]},{data:users}=u.length?await s.from("core_public_profiles").select("id,display_name").in("id",u):{data:[]};
      return (data||[]).map(x=>({id:x.id,title:x.title,groupName:groups?.find(y=>y.id===x.group_id)?.name||"Groupe",url:"https://meet.jit.si/"+x.room,startsAt:x.starts_at||"",by:users?.find(y=>y.id===x.created_by)?.display_name||"Membre",canEnd:x.created_by===uid||p?.platform_role==="ADMIN"}));
    }
    case "endMeeting":{
      const id=txt(a[0],100),p=await profile(),{data:m,error:me}=await s.from("core_meetings").select("id,created_by").eq("id",id).eq("status","ACTIVE").maybeSingle();if(me||!m)fail("Réunion introuvable.");
      if(m.created_by!==uid&&p.platform_role!=="ADMIN")fail("Seul l’organisateur ou un administrateur peut terminer la réunion.");
      const {error}=await s.from("core_meetings").update({status:"ENDED"}).eq("id",id);if(error)fail(error.message);return {ok:true};
    }
    case "startCall":{
      const other=txt(a[0],100),type=txt(a[1],10);if(type!=="voice"&&type!=="video")fail("Type d’appel invalide.");
      const {data:allowed,error:ae}=await s.rpc("core_can_message",{p_other:other});if(ae||allowed!==true)fail("Vous ne pouvez pas appeler ce membre.");
      const {count,error:ce}=await s.from("core_calls").select("id",{count:"exact",head:true}).eq("caller_id",uid).gte("created_at",new Date(Date.now()-3600000).toISOString());if(ce)fail(ce.message);if((count||0)>=10)fail("Trop d’appels en une heure. Réessayez plus tard.");
      const room="BIPOCA-call-"+crypto.randomUUID().replace(/-/g,"").slice(0,16),{data:c,error}=await s.from("core_calls").insert({caller_id:uid,callee_id:other,call_type:type,room}).select("id").single();if(error)fail(error.message);
      const {data:p}=await s.from("core_profiles").select("display_name").eq("id",uid).single();
      const {error:ne}=await s.rpc("core_emit_notification",{p_user:other,p_type:"CALL",p_title:"📞 "+(p?.display_name||"Appel entrant")+(type==="video"?" (appel vidéo)":" (appel vocal)"),p_body:"Appel entrant",p_context:"call",p_context_id:c.id});if(ne)fail(ne.message);
      return {id:c.id,url:"https://meet.jit.si/"+room+(type==="voice"?"#config.startWithVideoMuted=true":"")};
    }
    case "respondCall":{
      const id=txt(a[0],100),accept=a[1]===true,{data:c,error:ce}=await s.from("core_calls").select("id,room,call_type,created_at,status").eq("id",id).eq("callee_id",uid).maybeSingle();if(ce||!c||c.status!=="RINGING")fail("Appel introuvable ou déjà traité.");
      if(Date.now()-new Date(c.created_at).getTime()>90000){await s.from("core_calls").update({status:"MISSED"}).eq("id",id);fail("Cet appel a expiré.");}
      const {error}=await s.from("core_calls").update({status:accept?"ACCEPTED":"DECLINED"}).eq("id",id);if(error)fail(error.message);
      return {ok:true,url:accept?"https://meet.jit.si/"+c.room+(c.call_type==="voice"?"#config.startWithVideoMuted=true":""):""};
    }
    case "pollNews":{
      const {data:c,error}=await s.from("core_calls").select("id,caller_id,call_type,created_at").eq("callee_id",uid).eq("status","RINGING").gte("created_at",new Date(Date.now()-60000).toISOString());if(error)fail(error.message);
      const ids=(c||[]).map(x=>x.caller_id),{data:users}=ids.length?await s.from("core_public_profiles").select("id,display_name").in("id",ids):{data:[]};
      const {count,error:ne}=await s.from("core_notifications").select("id",{count:"exact",head:true}).eq("user_id",uid).is("read_at",null);if(ne)fail(ne.message);
      return {fresh:(c||[]).length>0||(count||0)>0,unread:count||0,calls:(c||[]).map(x=>({id:x.id,from:users?.find(y=>y.id===x.caller_id)?.display_name||"Membre",fromId:x.caller_id,type:x.call_type}))};
    }
    default: fail("Action RPC non migrée.");
  }
}
