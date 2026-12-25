// Helpers for sticky text, and the board's filter and sort controls.

jQuery.extend({
  isHtmlEncoded: function (str) {
    if (str == null) { return false; }
    return /&amp;|&lt;|&gt;|&#39;/.test(str);
  },

  htmlDecode: function (str) {
    if ($.isHtmlEncoded(str))
      return str.replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&#39;/g, '\'');
    return str;
  },

  htmlEncode: function (str) {
    if (!$.isHtmlEncoded(str))
      return str.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/'/g, '&#39;');
    return str;
  }
});

var $U = {};

// Shows only the stickies whose text contains what is typed in the search box.
$U.filterStickies = function () {
  var text = String($('#search').val() || '').toLowerCase();
  $('.points .sticky').each(function () {
    var matches = text.length === 0 || (this.textContent || '').toLowerCase().indexOf(text) >= 0;
    $(this).toggle(matches);
  });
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
