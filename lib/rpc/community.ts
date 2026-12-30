import type { SupabaseClient } from "@supabase/supabase-js";

const tx=(v:unknown,n=5000)=>typeof v==="string"?v.trim().slice(0,n):"";
const bad=(m:string):never=>{throw new Error(m);};

export async function executeCommunityRpc(s:SupabaseClient,uid:string,name:string,a:unknown[]):Promise<unknown>{
 const profile=async()=>{const {data,error}=await s.from("core_profiles").select("id,platform_role,region,account_status").eq("id",uid).single();if(error||!data||data.account_status!=="ACTIVE")bad("Profil actif introuvable.");return data;};
 switch(name){
  case "createPoll":{
   const gid=tx(a[0],100),question=tx(a[1],200),options=Array.isArray(a[2])?a[2].map(x=>tx(x,80)).filter(Boolean):[];
   if(question.length<3)bad("Posez une question d’au moins 3 caractères.");
   if(options.length<2||options.length>6)bad("Indiquez entre 2 et 6 choix.");
   const {data:g,error:ge}=await s.from("core_groups").select("id,post_mode,status").eq("id",gid).maybeSingle();if(ge||!g||g.status!=="ACTIVE")bad("Groupe introuvable.");
   const p=await profile();const {data:m}=await s.from("core_memberships").select("id").eq("group_id",gid).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();
   if(!m&&p.platform_role!=="ADMIN")bad("Vous devez être membre du groupe.");
   if(g.post_mode==="ADMINS"&&p.platform_role!=="ADMIN")bad("Seuls les administrateurs peuvent publier dans ce groupe.");
   const {data:poll,error}=await s.from("core_polls").insert({group_id:gid,question,options,created_by:uid}).select("id").single();if(error)bad(error.message);return {ok:true,id:poll.id};
  }
  case "getPolls":{
   const gid=tx(a[0],100),p=await profile();const {data:member}=await s.from("core_memberships").select("id").eq("group_id",gid).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();
   if(!member&&p.platform_role!=="ADMIN")bad("Vous devez être membre du groupe.");
   const {data:polls,error}=await s.from("core_polls").select("id,question,options,created_by,status,created_at").eq("group_id",gid).neq("status","REMOVED").order("created_at",{ascending:false}).limit(10);if(error)bad(error.message);
   const ids=(polls||[]).map(x=>x.id);const {data:votes,error:ve}=ids.length?await s.from("core_poll_votes").select("poll_id,user_id,option_index").in("poll_id",ids):{data:[],error:null};if(ve)bad(ve.message);
   return (polls||[]).map(x=>{const opts=Array.isArray(x.options)?x.options:[],vs=(votes||[]).filter(v=>v.poll_id===x.id);
    return {id:x.id,question:x.question,options:opts,counts:opts.map((_:unknown,i:number)=>vs.filter(v=>v.option_index===i).length),total:vs.length,mine:vs.find(v=>v.user_id===uid)?.option_index??-1,closed:x.status==="CLOSED",canClose:x.created_by===uid||p.platform_role==="ADMIN"};
   });
  }
  case "votePoll":{
   const id=tx(a[0],100),index=Number(a[1]);if(!Number.isInteger(index)||index<0)bad("Choix invalide.");
   const {data:poll,error:pe}=await s.from("core_polls").select("id,group_id,options,status").eq("id",id).maybeSingle();if(pe||!poll||poll.status!=="ACTIVE")bad("Sondage introuvable ou terminé.");
   const opts=Array.isArray(poll.options)?poll.options:[];if(index>=opts.length)bad("Choix invalide.");
   const {data:member}=await s.from("core_memberships").select("id").eq("group_id",poll.group_id).eq("user_id",uid).eq("status","ACTIVE").maybeSingle();
   const p=await profile();if(!member&&p.platform_role!=="ADMIN")bad("Vous devez être membre du groupe.");
   const {error}=await s.from("core_poll_votes").upsert({poll_id:id,user_id:uid,option_index:index,created_at:new Date().toISOString()},{onConflict:"poll_id,user_id"});if(error)bad(error.message);return {ok:true};
  }
  case "closePoll":{
   const id=tx(a[0],100),p=await profile();const {data:poll,error:pe}=await s.from("core_polls").select("id,created_by").eq("id",id).eq("status","ACTIVE").maybeSingle();if(pe||!poll)bad("Sondage introuvable ou terminé.");
   if(poll.created_by!==uid&&p.platform_role!=="ADMIN")bad("Seul l’auteur ou un administrateur peut terminer le sondage.");
   const {error}=await s.from("core_polls").update({status:"CLOSED"}).eq("id",id);if(error)bad(error.message);return {ok:true};
  }
  case "createOpportunity":{
   const f=(a[0]||{}) as Record<string,unknown>,title=tx(f.title,120),body=tx(f.body,1500),category=tx(f.category,30),region=tx(f.region,60),link=tx(f.link,300),p=await profile();
   if(title.length<4||body.length<10)bad("Le titre doit comporter 4 caractères et la description 10 caractères minimum.");
   if(!["EMPLOI","BENEVOLAT","FORMATION","EVENEMENT","AUTRE"].includes(category))bad("Choisissez une catégorie.");
   if(link&&!/^https:\/\//i.test(link))bad("Le lien doit commencer par https://");
   const {data:o,error}=await s.from("core_opportunities").insert({title,body,category,region,link,created_by:uid,status:p.platform_role==="ADMIN"?"ACTIVE":"PENDING"}).select("status").single();if(error)bad(error.message);return {ok:true,status:o.status};
  }
  case "getOpportunities":{
   const category=tx(a[0],30),regionOnly=a[1]===true,p=await profile();let q=s.from("core_opportunities").select("id,title,body,category,region,link,created_by,created_at").eq("status","ACTIVE").order("created_at",{ascending:false}).limit(60);
   if(category)q=q.eq("category",category);if(regionOnly&&p.region)q=q.eq("region",p.region);
   const {data,error}=await q;if(error)bad(error.message);
   const ids=[...new Set((data||[]).map(x=>x.created_by))],{data:users}=ids.length?await s.from("core_public_profiles").select("id,display_name").in("id",ids):{data:[]};
   return (data||[]).map(x=>({id:x.id,title:x.title,body:x.body,category:x.category,region:x.region||"",link:x.link||"",by:users?.find(u=>u.id===x.created_by)?.display_name||"Membre",createdAt:x.created_at,canClose:x.created_by===uid||p.platform_role==="ADMIN"}));
  }
  case "closeOpportunity":{
   const id=tx(a[0],100),p=await profile();const {data:o,error:oe}=await s.from("core_opportunities").select("id,created_by,status").eq("id",id).in("status",["ACTIVE","PENDING"]).maybeSingle();if(oe||!o)bad("Opportunité introuvable.");
   if(o.created_by!==uid&&p.platform_role!=="ADMIN")bad("Action non autorisée.");
   const {error}=await s.from("core_opportunities").update({status:"CLOSED"}).eq("id",id);if(error)bad(error.message);return {ok:true};
  }
  case "reviewOpportunity":{
   const id=tx(a[0],100),approve=a[1]===true,p=await profile();if(p.platform_role!=="ADMIN")bad("Action réservée à un administrateur.");
   const {data:o,error:oe}=await s.from("core_opportunities").select("id").eq("id",id).eq("status","PENDING").maybeSingle();if(oe||!o)bad("Opportunité introuvable ou déjà traitée.");
   const {error}=await s.from("core_opportunities").update({status:approve?"ACTIVE":"REJECTED"}).eq("id",id);if(error)bad(error.message);return {ok:true};
  }
  default:bad("Action RPC non migrée.");
 }
}
