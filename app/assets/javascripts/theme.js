// On every page, without jQuery: the button that switches between the light and dusk themes.
(function () {
  var root = document.documentElement;
  var button = document.querySelector('.themeSwitch');
  var bar = document.querySelector('meta[name="theme-color"]');

  var isDusk = function () { return root.getAttribute('data-theme') === 'dusk'; };
  var show = function (dusk) {
    if (dusk) { root.setAttribute('data-theme', 'dusk'); } else { root.removeAttribute('data-theme'); }
    bar.setAttribute('content', dusk ? '#14122E' : '#FFFFFF');
  };

  // Kept for a year in a cookie, so that the server sends the next page in the same theme.
  button.addEventListener('click', function () {
    var theme = isDusk() ? 'light' : 'dusk';
    document.cookie = 'theme=' + theme + '; path=/; max-age=31536000; samesite=lax' + (location.protocol === 'https:' ? '; secure' : '');
    show(theme === 'dusk');
    if (window.$a) { window.$a.trackEvent('theme', 'choose', theme); }
  });

  // The Back button can bring back a page as it was before the theme changed.
  window.addEventListener('pageshow', function () { show(/(?:^|; )theme=dusk(?:;|$)/.test(document.cookie)); });
})();
