/**
 * GLOBAL BIPOCA ALLIANCES — compatibility RPC bridge.
 *
 * Default is LEGACY to preserve the currently deployed Apps Script frontend.
 * Switch only after the corresponding RPC actions have been tested:
 *   window.GB_RPC_MODE = 'supabase';
 *
 * The legacy TOKEN is never treated as Supabase authentication.
 */
(function (global) {
  'use strict';

  var RPC_ENDPOINT = '/api/rpc';
  var mode = function () {
    return global.GB_RPC_MODE === 'supabase' ? 'supabase' : 'legacy';
  };

  function legacyRpc(name, args) {
    return new Promise(function (resolve, reject) {
      if (!global.google || !global.google.script || !global.google.script.run) {
        reject(new Error('Le service historique Google Apps Script est indisponible.'));
        return;
      }
      var runner = global.google.script.run
        .withSuccessHandler(resolve)
        .withFailureHandler(reject);
      runner.api(typeof global.TOKEN !== 'undefined' ? global.TOKEN : null, name, args);
    });
  }

  function supabaseRpc(name, args) {
    return fetch(RPC_ENDPOINT, {
      method: 'POST',
      credentials: 'same-origin',
      headers: { 'Content-Type': 'application/json', 'Accept': 'application/json' },
      body: JSON.stringify({ name: name, args: args })
    }).then(async function (response) {
      var payload;
      try { payload = await response.json(); }
      catch (_) { throw new Error('Le serveur a retourné une réponse invalide.'); }
      if (!response.ok) throw new Error(payload.error || payload.message || 'Service temporairement indisponible.');
      return Object.prototype.hasOwnProperty.call(payload, 'result') ? payload.result : payload;
    });
  }

  function rpc(name) {
    var args = Array.prototype.slice.call(arguments, 1);
    if (typeof name !== 'string' || !name.trim()) {
      return Promise.reject(new Error('Nom de fonction RPC invalide.'));
    }
    return mode() === 'supabase' ? supabaseRpc(name, args) : legacyRpc(name, args);
  }

  global.rpc = rpc;
})(window);
