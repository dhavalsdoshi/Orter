// One live connection for the page. A tab left in the background gives it up after a minute, and gets it
// back when it is looked at.
var $L = (function () {
  var HIDDEN_FOR = 60 * 1000;
  var meta = function (name) { return document.querySelector('meta[name="' + name + '"]').getAttribute('content'); };
  var consumer = ActionCable.createConsumer('/cable');

  var leaving = null;
  document.addEventListener('visibilitychange', function () {
    clearTimeout(leaving);
    if (document.hidden) {
      leaving = setTimeout(function () { consumer.disconnect(); }, HIDDEN_FOR);
    } else {
      consumer.connect();
    }
  });

  return {
    // Listens to one of the server's channels about this board.
    follow: function (channel, handlers) {
      return consumer.subscriptions.create({ channel: channel, id: meta('retroId'), name: meta('retroName') }, handlers);
    }
  };
})();
