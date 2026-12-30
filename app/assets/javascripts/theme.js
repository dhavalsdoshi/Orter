// On every page, without jQuery: the header's button, which switches to the next theme.
// The themes and their order come from the button itself (app/models/theme.rb), so nothing here names one.
(function () {
  var root = document.documentElement;
  var options = Array.prototype.slice.call(document.querySelectorAll('.themeOption'));
  var ids = options.map(function (option) { return option.getAttribute('data-id'); });

  // The first theme is the default, and has no data-theme.
  var current = function () { return Math.max(0, ids.indexOf(root.getAttribute('data-theme'))); };
  var next = function () { return (current() + 1) % ids.length; };

  var show = function (id) {
    if (ids.indexOf(id) > 0) { root.setAttribute('data-theme', id); } else { root.removeAttribute('data-theme'); }
    options.forEach(function (option, index) { option.hidden = index !== next(); });
    document.querySelectorAll('[data-theme-id]').forEach(function (picture) {
      picture.hidden = picture.getAttribute('data-theme-id') !== ids[current()];
    });
    document.querySelector('meta[name="theme-color"]').setAttribute('content', options[current()].getAttribute('data-bar-colour'));
  };

  // Kept for a year in a cookie, so that the server sends the next page in the same theme.
  document.querySelector('.themeSwitch').addEventListener('click', function () {
    var id = ids[next()];
    document.cookie = 'theme=' + id + '; path=/; max-age=31536000; samesite=lax' + (location.protocol === 'https:' ? '; secure' : '');
    show(id);
    if (window.$a) { window.$a.trackEvent('theme', 'choose', id); }
  });

  // The Back button can bring back a page as it was before the theme changed.
  window.addEventListener('pageshow', function () {
    show((document.cookie.match(/(?:^|; )theme=([a-z-]+)(?:;|$)/) || [])[1]);
  });
})();
