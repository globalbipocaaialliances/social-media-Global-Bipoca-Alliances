import type { SupabaseClient } from "@supabase/supabase-js";
const tx=(v:unknown,n=2000)=>typeof v==="string"?v.trim().slice(0,n):"";
function bad(m:string): never { throw new Error(m); }
export async function executeEventsRpc(s:SupabaseClient,uid:string,name:string,a:unknown[]):Promise<unknown>{
 const me=async()=>{const {data,error}=await s.from("core_profiles").select("id,platform_role,account_status").eq("id",uid).single();if(error||!data||data.account_status!=="ACTIVE")bad("Profil actif introuvable.");return data;};
 switch(name){
  case "createEvent":{
   const f=(a[0]||{}) as Record<string,unknown>,gid=tx(f.groupId,100),title=tx(f.title,120),description=tx(f.description,1000),location=tx(f.location,120),raw=tx(f.startsAt,50),capacity=Math.max(0,Math.min(1000,Math.floor(Number(f.capacity)||0)));
   if(title.length<3)bad("Donnez un titre d’au moins 3 caractères.");
   const start=new Date(raw);if(!raw||isNaN(start.getTime())||start.getTime()<Date.now())bad("Choisissez une date et une heure à venir.");
   const p=await me();
   if(gid){const {data:g,error}=await s.from("core_groups").select("id,status").eq("id",gid).maybeSingle();if(error||!g||g.status!=="ACTIVE")bad("Groupe introuvable.");
    const {data:m}=await s.from("core_memberships").select("id").eq("group_id",gid).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();if(!m&&p.platform_role!=="ADMIN")bad("Vous devez être membre du groupe.");
   }else if(p.platform_role!=="ADMIN")bad("Seul un administrateur peut créer un événement ouvert à tous.");
   const {data:e,error}=await s.from("core_events").insert({group_id:gid||null,title,description,location,starts_at:start.toISOString(),capacity,created_by:uid}).select("id").single();if(error)bad(error.message);
   if(gid){const {data:members}=await s.from("core_memberships").select("user_id").eq("group_id",gid).eq("status","ACTIVE").eq("muted",false).neq("user_id",uid);
    for(const member of members||[]){const {error:ne}=await s.rpc("core_emit_notification",{p_user:member.user_id,p_type:"EVENT",p_title:"📅 "+title,p_body:gid,p_context:"event_created",p_context_id:e.id});if(ne)bad(ne.message);}
   }
   return {ok:true,id:e.id};
  }
  case "getEvents":{
   const p=await me(),cutoff=new Date(Date.now()-7200000).toISOString();
   const {data:events,error}=await s.from("core_events").select("id,group_id,title,description,location,starts_at,capacity,created_by").eq("status","ACTIVE").gt("starts_at",cutoff).order("starts_at");if(error)bad(error.message);
   const ids=(events||[]).map(x=>x.id),gids=[...new Set((events||[]).map(x=>x.group_id).filter(Boolean))],uids=[...new Set((events||[]).map(x=>x.created_by))];
   const [{data:rsvps,error:re},{data:groups},{data:users}]=await Promise.all([
    ids.length?s.from("core_event_rsvps").select("event_id,user_id,status").in("event_id",ids):Promise.resolve({data:[],error:null}),
    gids.length?s.from("core_groups").select("id,name").in("id",gids):Promise.resolve({data:[]}),
    uids.length?s.from("core_public_profiles").select("id,display_name").in("id",uids):Promise.resolve({data:[]})
   ]);if(re)bad(re.message);
   return (events||[]).map(e=>{const going=(rsvps||[]).filter(r=>r.event_id===e.id&&r.status==="GOING"),count=going.length;
    return {id:e.id,title:e.title,description:e.description||"",location:e.location||"",startsAt:e.starts_at,groupName:groups?.find(g=>g.id===e.group_id)?.name||"",count,capacity:e.capacity,going:going.some(r=>r.user_id===uid),full:e.capacity>0&&count>=e.capacity,canEdit:e.created_by===uid||p.platform_role==="ADMIN",by:users?.find(u=>u.id===e.created_by)?.display_name||"Membre"};
   });
  }
  case "rsvpEvent":{
   const id=tx(a[0],100),going=a[1]===true;const {error}=await s.rpc("core_rsvp_event",{p_event:id,p_going:going});if(error)bad(error.message);return {ok:true};
  }
  case "cancelEvent":{
   const id=tx(a[0],100);const {error}=await s.rpc("core_cancel_event",{p_event:id});if(error)bad(error.message);return {ok:true};
  }
  case "getEventAttendees":{
   const id=tx(a[0],100),p=await me();const {data:e,error:ee}=await s.from("core_events").select("id,created_by").eq("id",id).maybeSingle();if(ee||!e)bad("Événement introuvable.");
   if(e.created_by!==uid&&p.platform_role!=="ADMIN")bad("Réservé à l’organisateur et aux administrateurs.");
   const {data:r,error}=await s.from("core_event_rsvps").select("user_id").eq("event_id",id).eq("status","GOING");if(error)bad(error.message);
   const ids=(r||[]).map(x=>x.user_id),{data:users}=ids.length?await s.from("core_public_profiles").select("id,display_name").in("id",ids):{data:[]};
   return (r||[]).map(x=>({id:x.user_id,name:users?.find(u=>u.id===x.user_id)?.display_name||"Membre"}));
  }
  default:bad("Action RPC non migrée.");
 }
}
