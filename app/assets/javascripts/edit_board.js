// The "Edit board" window, which only the board's creator gets.
$(function () {
  var dialog = document.querySelector('.editBoardDialog');
  if (!dialog) { return; }

  var form = $(dialog).find('form');
  var sections = form.find('.editSections');
  var addButton = form.find('.addSectionButton');
  var maxSections = Number(dialog.getAttribute('data-max-sections'));
  var colours = ['blue', 'orange', 'yellow', 'green', 'purple', 'aqua'];
  var added = 0;

  // Section colours go by position, as on the board.
  var refresh = function () {
    sections.children('.editSection').each(function (index) {
      $(this).removeClass(colours.join(' ')).addClass(colours[index % colours.length]);
      $(this).children('input').attr('aria-label', 'Section ' + (index + 1) + ' title');
    });
    addButton.prop('hidden', sections.children('.editSection').length >= maxSections);
  };

  var open = function () {
    if (dialog.showModal) { dialog.showModal(); } else { dialog.setAttribute('open', ''); }
    dialog.querySelector('#boardName').focus();
  };

  // Closing without saving puts everything back.
  var reset = function () {
    form[0].reset();
    form.find('.editSection.isNew, .fieldError, .editError').remove();
    form.find('input').removeClass('invalid').removeAttr('aria-invalid aria-describedby');
    refresh();
  };

  $('.editBoardButton').on('click', open);
  form.find('.confirmCancel').on('click', function () {
    if (dialog.close) { dialog.close(); } else { dialog.removeAttribute('open'); reset(); }
  });
  dialog.addEventListener('close', reset);

  addButton.on('click', function () {
    added += 1;
    var row = $('<div class="editSection isNew"></div>');
    $('<input type="text" name="board[new_sections][]" maxlength="200" placeholder="Section title" autocomplete="off">')
      .attr('id', 'newSection' + added).appendTo(row);
    $('<button type="button" class="removeNewSection" title="Remove" aria-label="Remove this new section">&times;</button>')
      .on('click', function () {
        row.remove();
        refresh();
        addButton.trigger('focus');
      }).appendTo(row);
    sections.append(row);
    refresh();
    row.children('input').trigger('focus');
  });

  form.on('blur', 'input[required]', function () { $F.check(this); });
  form.on('input', 'input.invalid', function () { $F.check(this); });
  form.on('submit', function (e) {
    var invalid = form.find('input[required]').filter(function () { return !$F.check(this); });
    if (invalid.length) {
      e.preventDefault();
      invalid[0].focus();
      return;
    }
    $a.trackEvent('board', 'edit', $('meta[name="retroId"]').attr('content'));
    form.find('.confirmOk').prop('disabled', true).text('Saving...');
  });

  refresh();
  // The server turned a change down: show why.
  if (form.find('.editError').length) { open(); }
});
