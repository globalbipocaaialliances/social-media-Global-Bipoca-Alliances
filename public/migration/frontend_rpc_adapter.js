/* GLOBAL BIPOCA ALLIANCES — GitHub Pages / Supabase Edge RPC bridge. */
(function (global) {
  'use strict';
  var BASE='https://snqrxllemmnbypkilsbl.supabase.co';
  var KEY='sb_publishable_uyxt67IbKRNtzZrRnxz9hw_WCzZQw41';
  var RPC=BASE+'/functions/v1/rpc', REFRESH=BASE+'/auth/v1/token?grant_type=refresh_token';
  var A='gb_supabase_access_token', R='gb_supabase_refresh_token';
  function get(k){try{return localStorage.getItem(k)||'';}catch(_){return '';}}
  function clear(){try{localStorage.removeItem(A);localStorage.removeItem(R);}catch(_){}}
  function save(x){if(!x||!x.access_token||!x.refresh_token)throw new Error('Session Supabase incomplète.');try{localStorage.setItem(A,x.access_token);localStorage.setItem(R,x.refresh_token);}catch(_){throw new Error('Stockage de session indisponible dans ce navigateur.');}}
  async function renew(){var rt=get(R);if(!rt){clear();return false;}var res=await fetch(REFRESH,{method:'POST',headers:{'Content-Type':'application/json','apikey':KEY},body:JSON.stringify({refresh_token:rt}),cache:'no-store'});var data=await res.json().catch(function(){return {};});if(!res.ok||!data.access_token){clear();return false;}save(data);return true;}
  async function call(name,args,retried){
    var headers={'Content-Type':'application/json','Accept':'application/json','apikey':KEY},token=get(A);
    if(token)headers.Authorization='Bearer '+token;
    var res;try{res=await fetch(RPC,{method:'POST',mode:'cors',headers:headers,body:JSON.stringify({name:name,args:Array.isArray(args)?args:[]}),cache:'no-store'});}catch(_){throw new Error('Connexion à Supabase impossible. Vérifiez Internet et réessayez.');}
    var data=await res.json().catch(function(){return {};});
    if(res.status===401&&!retried&&get(R)){if(await renew())return call(name,args,true);}
    if(!res.ok){var e=new Error(data.error||data.message||('Erreur Supabase ('+res.status+')'));e.status=res.status;e.code=data.code||'SUPABASE_RPC_ERROR';throw e;}
    var result=Object.prototype.hasOwnProperty.call(data,'result')?data.result:data;
    if((name==='loginWithPassword'||name==='verifyEmailCode')&&result&&result.access_token)save(result);
    if(name==='logout')clear();
    return result;
  }
  global.gbRpc=function(name,args){if(typeof name!=='string'||!name.trim())return Promise.reject(new Error('Nom RPC invalide.'));return call(name,args,false);};
  global.gbSupabaseSession={clear:clear,hasSession:function(){return !!get(A);}};
})(window);
