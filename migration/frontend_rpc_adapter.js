
/**
 * GLOBAL BIPOCA ALLIANCES
 * Frontend RPC Migration Adapter
 *
 * Migration:
 * Google Apps Script -> Next.js API -> Supabase
 *
 * IMPORTANT:
 * - Préserve les appels rpc(name, ...args) existants.
 * - Ne modifie pas le HTML, le CSS ou les interactions.
 * - TOKEN est conservé pour compatibilité, mais ne constitue
 *   jamais une preuve d'authentification.
 * - L'API doit vérifier la session Supabase côté serveur.
 */

(function (global) {
  'use strict';

  const SUPABASE_URL = 'https://snqrxllemmnbypkilsbl.supabase.co';
  const SUPABASE_KEY = 'sb_publishable_uyxt67IbKRNtzZrRnxz9hw_WCzZQw41';
  const RPC_ENDPOINT = SUPABASE_URL + '/functions/v1/rpc';

  function readSession() {
    try { return { access: localStorage.getItem('bipoca_access') || '', refresh: localStorage.getItem('bipoca_refresh') || '' }; }
    catch (error) { return { access: '', refresh: '' }; }
  }

  function rpc(name) {
    const args = Array.prototype.slice.call(arguments, 1);

    if (typeof name !== 'string' || !name.trim()) {
      return Promise.reject(
        new Error('Nom de fonction RPC invalide.')
      );
    }

    const session = readSession();
    return fetch(RPC_ENDPOINT, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'apikey': SUPABASE_KEY,
        'Authorization': 'Bearer ' + (session.access || SUPABASE_KEY)
      },
      body: JSON.stringify({ name: name, args: args })
    })
    .then(async function (response) {
      let payload = {};

      try {
        payload = await response.json();
      } catch (error) {
        throw new Error(
          'Le serveur a retourné une réponse invalide.'
        );
      }

      if (!response.ok) {
        throw new Error(
          payload.error ||
          payload.message ||
          'Service temporairement indisponible.'
        );
      }

      if (payload && payload.result) {
        if ((name === 'loginWithPassword' || name === 'verifyEmailCode') && payload.result.access_token && payload.result.refresh_token) {
          try {
            localStorage.setItem('bipoca_access', payload.result.access_token);
            localStorage.setItem('bipoca_refresh', payload.result.refresh_token);
          } catch (error) {}
        }
        if (name === 'logout') {
          try { localStorage.removeItem('bipoca_access'); localStorage.removeItem('bipoca_refresh'); } catch (error) {}
        }
        return payload.result;
      }

      return payload;
    });
  }

  // Exposition globale pour conserver les appels existants.
  global.rpc = rpc;

})(window);
