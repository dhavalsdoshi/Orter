// Shows how many people have this board open, live, and to someone logged in, the names of the others who are. On the board page, only when the feature is on.
// If the connection can't be made, or is refused because the server is full, nothing shows and the board works as usual.
//= require actioncable
(function () {
  var HIDDEN_FOR = 60 * 1000;
  var MOST_FACES = 5;
  var meta = function (name) { return document.querySelector('meta[name="' + name + '"]').getAttribute('content'); };
  var box = document.querySelector('.collaborators');
  var faces = box.querySelectorAll('.face');
  var list = box.querySelector('.collaboratorNames'); // only for someone logged in
  var you = null;
  var latestTurn = 0;

  // The names of the others who are logged in. Guests are never sent any.
  var othersIn = function (names) {
    var others = (names || []).slice();
    if (others.indexOf(you) >= 0) { others.splice(others.indexOf(you), 1); }
    return others;
  };

  var showNames = function (count, others) {
    var rest = count - 1 - others.length;
    var lines = [you + ' (you)'].concat(others);
    if (rest > 0) { lines.push('and ' + rest + (rest === 1 ? ' other' : ' others')); }
    list.textContent = '';
    lines.forEach(function (line) {
      var item = document.createElement('li');
      item.textContent = line;
      list.appendChild(item);
    });
  };

  // One person is only you, so there is nobody to show.
  var show = function (count, names) {
    var others = othersIn(names);
    var known = you ? [you].concat(others) : [];
    box.hidden = count < 2;
    faces.forEach(function (face, index) {
      face.hidden = index >= Math.min(count, MOST_FACES);
      if (known[index]) { face.setAttribute('data-letter', Array.from(known[index].trim())[0].toUpperCase()); } else { face.removeAttribute('data-letter'); }
    });
    box.querySelector('.collaboratorCount').textContent = count + ' here';
    if (list) { showNames(count, others); }
  };

  var consumer = ActionCable.createConsumer('/cable');
  consumer.subscriptions.create({ channel: 'CollaboratorsChannel', id: meta('retroId'), name: meta('retroName') }, {
    connected: function () {
      latestTurn = 0;
      this.perform('who_is_here');
    },
    received: function (data) {
      if (data.turn < latestTurn) { return; } // an older message that arrived late
      latestTurn = data.turn;
      if (data.you) { you = data.you; }
      show(data.count, data.names);
    },
    disconnected: function () { show(0); },
    rejected: function () { consumer.disconnect(); }
  });

  // A tab left in the background gives up its connection after a minute, and gets it back when it is looked at.
  var leaving = null;
  document.addEventListener('visibilitychange', function () {
    clearTimeout(leaving);
    if (document.hidden) {
      leaving = setTimeout(function () { consumer.disconnect(); show(0); }, HIDDEN_FOR);
    } else {
      consumer.connect();
    }
  });
})();
