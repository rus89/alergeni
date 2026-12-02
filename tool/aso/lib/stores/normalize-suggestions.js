// ABOUTME: Adapts Google Play's empty autocomplete result for scraper 10.1.4.
// ABOUTME: Leaves populated results and unexpected response shapes to the scraper.
'use strict';

// Play uses a null text-suggestion list for some prefixes. Scraper 10.1.4
// handles an empty list but tries to call .map() on this equivalent response.
function normalizeEmptySuggestions (response) {
  const prefix = response.body.slice(0, 5); // Play RPC's anti-XSSI prefix
  const rpc = JSON.parse(response.body.slice(5));
  const data = JSON.parse(rpc[0][2]);
  if (Array.isArray(data?.[0]) && data[0][0] === null) {
    data[0][0] = [];
    rpc[0][2] = JSON.stringify(data);
    response.body = prefix + JSON.stringify(rpc);
  }
  return response;
}

module.exports = normalizeEmptySuggestions;
