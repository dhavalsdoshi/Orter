// Helpers for sticky text, and the board's filter and sort controls.

// Stickies are stored in two forms: a new one has its special characters encoded, an edited one doesn't.
// So text is always decoded once and encoded again before it goes into the page. Never decide from the
// text itself that it is already encoded: "&amp; <img ...>" looks encoded and would run as HTML.
jQuery.extend({
  htmlDecode: function (str) {
    // &amp; comes last, or "&amp;lt;" would be decoded twice.
    return String(str == null ? '' : str).replace(/&lt;/g, '<').replace(/&gt;/g, '>')
      .replace(/&quot;/g, '"').replace(/&#39;/g, '\'').replace(/&amp;/g, '&');
  },

  htmlEncode: function (str) {
    return String(str == null ? '' : str).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }
});

var $U = {};

// Motion for stickies: a named CSS animation that plays once, and an exit that runs before removal.
// With reduced motion turned on, nothing animates and removals happen at once.
$U.ANIMATIONS = 'anim-peel anim-pop anim-land anim-merge anim-vote';
$U.reducedMotion = function () {
  return !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
};
$U.animate = function (element, name) {
  if (!element || !element.length || !name || $U.reducedMotion()) { return; }
  element.removeClass($U.ANIMATIONS);
  void element.get(0).offsetWidth; // restart the animation if the same one is still set
  element.addClass('anim-' + name).one('animationend', function () {
    $(this).removeClass('anim-' + name);
  });
};
$U.animateOut = function (element, done) {
  if (!element || !element.length) { done(); return; }
  if ($U.reducedMotion()) { done(); return; }
  element.removeClass($U.ANIMATIONS).addClass('anim-out');
  setTimeout(done, 260);
};

// Shows only the stickies whose text contains what is typed in the search box.
$U.filterStickies = function () {
  var text = String($('#search').val() || '').toLowerCase();
  $('.points .sticky').each(function () {
    var matches = text.length === 0 || (this.textContent || '').toLowerCase().indexOf(text) >= 0;
    $(this).toggle(matches);
  });
  $U.packStickies();
};

// Packs each section's stickies like a masonry wall: every sticky keeps one
// column and its own height, and the next sticky moves up into the space under
// a shorter one instead of waiting for the tallest note in the row.
// The grid has 4px rows; each sticky spans as many as its height plus the gap.
// Notes are placed in order, so sorting by votes or time still reads left to right.
$U.PACK_ROW = 4;
$U.PACK_GAP = 12;
$U.packStickies = function (points) {
  $(points || '.section .points').each(function () {
    this.classList.add('isPacked');
    $(this).children('.sticky').each(function () {
      if (this.style.display === 'none') { return; }
      // offsetHeight is the laid-out height, unaffected by the add/move animations' transforms.
      this.style.gridRowEnd = 'span ' + Math.ceil((this.offsetHeight + $U.PACK_GAP) / $U.PACK_ROW);
    });
  });
};

// Re-packs a section whenever its stickies change, its width changes or web fonts finish loading.
$U.watchPacking = function () {
  var queued = [];
  var schedule = function (points) {
    if (queued.indexOf(points) >= 0) { return; }
    queued.push(points);
    if (queued.length === 1) {
      window.requestAnimationFrame(function () {
        var batch = queued; queued = [];
        batch.forEach(function (p) { $U.packStickies(p); });
      });
    }
  };
  $('.section .points').each(function () {
    var points = this, width = 0;
    if (window.MutationObserver) {
      new MutationObserver(function () { schedule(points); }).observe(points, {
        childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ['class']
      });
    }
    if (window.ResizeObserver) {
      new ResizeObserver(function () {
        var now = Math.round(points.getBoundingClientRect().width);
        if (now !== width) { width = now; schedule(points); }
      }).observe(points);
    }
    $U.packStickies(points);
  });
  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(function () { $U.packStickies(); });
  }
};

// Shows one section, or all of them, as chosen in "View Section".
$U.filterSection = function () {
  var $retroSectionId = $('#retro_section_id');
  if ($retroSectionId.length > 0) {
    var filterSectionId = $retroSectionId.val();
    if (filterSectionId) {
      $('.section').hide();
      $('#section' + filterSectionId).addClass('filtered full').show();
    } else {
      $('.section.filtered').removeClass('full');
      $('.section').show();
    }
  }
};

// Orders the stickies in each section by votes (most first) or by when they were created.
$U.sortStickies = function () {
  var byVotes = $('#sortBy').val() == 'votes';
  var votes = function (sticky) { return parseInt($(sticky).find('.voteCount .count').text(), 10) || 0; };
  var id = function (sticky) { return parseInt($(sticky).attr('data-id'), 10) || 0; };

  $('.section .points').each(function () {
    var current = $(this).children('.sticky').get();
    var sorted = current.slice().sort(function (a, b) {
      return byVotes ? votes(b) - votes(a) : id(a) - id(b);
    });
    var changed = sorted.some(function (sticky, i) { return sticky !== current[i]; });
    if (changed) { $(this).append(sorted); }
  });
};
