/**
 * GLOBAL BIPOCA ALLIANCES — Apps Script compatibility shim for the migrated frontend.
 *
 * This file deliberately contains NO Apps Script transport and NO legacy fallback.
 * The old UI's rpc(name, ...args) and google.script.run...api(token,name,args)
 * call shapes are adapted to the authenticated Next.js /api/rpc endpoint.
 *
 * The old browser TOKEN is ignored: authentication is exclusively the Supabase
 * SSR cookie session, verified by the server route.
 */
(function (global) {
  'use strict';

  var RPC_ENDPOINT = '/api/rpc';

  function request(name, args) {
    if (typeof name !== 'string' || !name.trim()) {
      return Promise.reject(new Error('Nom de fonction RPC invalide.'));
    }
    return fetch(RPC_ENDPOINT, {
      method: 'POST',
      credentials: 'same-origin',
      headers: { 'Content-Type': 'application/json', 'Accept': 'application/json' },
      cache: 'no-store',
      body: JSON.stringify({ name: name, args: Array.isArray(args) ? args : [] })
    }).then(async function (response) {
      var payload;
      try { payload = await response.json(); }
      catch (_) { throw new Error('Le serveur a retourné une réponse invalide.'); }
      if (!response.ok) {
        var error = new Error(payload.error || payload.message || 'Service temporairement indisponible.');
        error.code = payload.code || 'RPC_ERROR';
        error.status = response.status;
        throw error;
      }
      return Object.prototype.hasOwnProperty.call(payload, 'result') ? payload.result : payload;
    });
  }

  // Native bridge used by the original HTML's existing rpc() wrapper.
  var runner = {
    _success: null,
    _failure: null,
    withSuccessHandler: function (fn) { this._success = typeof fn === 'function' ? fn : null; return this; },
    withFailureHandler: function (fn) { this._failure = typeof fn === 'function' ? fn : null; return this; },
    api: function (_legacyBrowserToken, name, args) {
      var success = this._success;
      var failure = this._failure;
      this._success = null;
      this._failure = null;
      var task = request(name, args);
      task.then(function (value) { if (success) success(value); })
        .catch(function (error) { if (failure) failure(error); else setTimeout(function () { throw error; }, 0); });
      return task;
    }
  };

  // Compatibility surface only; no Google Apps Script network calls are made.
  global.google = global.google || {};
  global.google.script = global.google.script || {};
  global.google.script.run = runner;

  // Preferred API for newly migrated modules.
  global.gbRpc = request;
})(window);
