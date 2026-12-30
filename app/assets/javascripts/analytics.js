// Counts what people do, as events such as "board_create" in Google Analytics.
// The choice is one of the site's own options, such as a theme. Never pass anything people typed:
// not a board's or section's name, a sticky or a search.
var $a = {
  trackEvent: function (resource, action, choice) {
    if (typeof window.gtag !== 'function') { return; } // only the live site has it
    window.gtag('event', resource + '_' + action, choice ? { choice: choice } : {});
  }
};
