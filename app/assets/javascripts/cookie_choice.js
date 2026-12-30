// On every page, without jQuery: the banner that asks before Google Analytics is used.
// The answer is kept for six months in the "analytics" cookie, and then we ask again.
(function () {
  var SIX_MONTHS = 180 * 24 * 60 * 60;
  var banner = document.querySelector('.cookieBanner');
  var now = banner.querySelector('.cookieNow');
  var openedFrom = null;

  var choice = function () { return (document.cookie.match(/(?:^|; )analytics=(yes|no)(?:;|$)/) || [])[1]; };

  // window.siteAnalytics is only there on the live site.
  var apply = function () {
    if (!window.siteAnalytics) { return; }
    if (choice() === 'yes') { window.siteAnalytics.start(); } else { window.siteAnalytics.stop(); }
  };

  // Google Analytics leaves its cookies on the whole domain, so both forms are removed.
  var removeAnalyticsCookies = function () {
    document.cookie.split('; ').forEach(function (cookie) {
      var name = cookie.split('=')[0];
      if (!/^(_ga|_gid|_gat|__utm)/.test(name)) { return; }
      var expired = name + '=; path=/; max-age=0';
      document.cookie = expired;
      document.cookie = expired + '; domain=' + location.hostname.replace(/^www\./, '');
    });
  };

  banner.querySelectorAll('[data-analytics]').forEach(function (button) {
    button.addEventListener('click', function () {
      document.cookie = 'analytics=' + button.getAttribute('data-analytics') + '; path=/; max-age=' + SIX_MONTHS +
        '; samesite=lax' + (location.protocol === 'https:' ? '; secure' : '');
      apply();
      if (choice() !== 'yes') { removeAnalyticsCookies(); }
      banner.hidden = true;
      if (openedFrom) { openedFrom.focus(); openedFrom = null; }
    });
  });

  document.querySelectorAll('.cookieSettings').forEach(function (button) {
    button.addEventListener('click', function () {
      now.hidden = !choice();
      now.textContent = choice() === 'yes' ? 'You accepted this before.' : 'You declined this before.';
      openedFrom = button;
      banner.hidden = false;
      banner.focus();
    });
  });

  // Also runs when the Back button brings back a page from before the answer.
  window.addEventListener('pageshow', function (event) {
    if (event.persisted) { apply(); banner.hidden = !!choice(); }
  });

  apply();
  banner.hidden = !!choice();
})();
