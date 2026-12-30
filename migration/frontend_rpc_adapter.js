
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

  const RPC_ENDPOINT = '/api/rpc';

  function rpc(name) {
    const args = Array.prototype.slice.call(arguments, 1);

    if (typeof name !== 'string' || !name.trim()) {
      return Promise.reject(
        new Error('Nom de fonction RPC invalide.')
      );
    }

    return fetch(RPC_ENDPOINT, {
      method: 'POST',
      credentials: 'same-origin',
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json'
      },
      body: JSON.stringify({
        token: typeof TOKEN !== 'undefined' ? TOKEN : null,
        name: name,
        args: args
      })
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

      if (
        payload &&
        Object.prototype.hasOwnProperty.call(payload, 'result')
      ) {
        return payload.result;
      }

      return payload;
    });
  }

  // Exposition globale pour conserver les appels existants.
  global.rpc = rpc;

})(window);
