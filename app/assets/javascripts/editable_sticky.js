// The window that opens when a sticky is clicked: edit its text, vote it up or delete it.
var EditableSticky = function (sticky) {
  this.sticky = sticky;
  this.dialog = $('#largeStickyDialog');
};

EditableSticky.COLOURS = 'yellow orange green purple aqua blue';

EditableSticky.prototype.show = function () {
  var thisSticky = this;
  var colorOfSticky = this.sticky.element.parents('.section').attr('data-color');
  this.dialog.closest('.ui-dialog').removeClass(EditableSticky.COLOURS).addClass(colorOfSticky);

  this.dialog.find('.stickyText').val(this.sticky.decodedText());
  this.dialog.find('.voteCountContainer .count').html(this.sticky.votes);
  this.dialog.find('.removeStickyButton').off('click').on('click', function () {
    var afterwards = {
      you: 'You can restore it later from Deleted stickies.',
      someone: 'Only the board’s owner can bring it back.'
    }[$('meta[name="boardOwner"]').attr('content')] || 'This can’t be undone.';
    $C.confirm({
      title: 'Delete this sticky?',
      message: 'It is removed for everyone on this board. ' + afterwards,
      notes: [{ text: thisSticky.sticky.decodedText(), colour: colorOfSticky, votes: thisSticky.sticky.votes }],
      confirmText: 'Delete',
      danger: true,
      onConfirm: function () {
        thisSticky.sticky.remove();
        thisSticky.dialog.dialog('close');
      }
    });
  });
  this.dialog.find('textarea').off('blur').on('blur', function () {
    thisSticky.edit_message(String($(this).val()).trim());
  });
  this.dialog.find('.voteStickyButton').off('click').on('click', function () {
    thisSticky.upVote();
  });
  this.dialog.dialog('option', 'beforeClose', function () {
    thisSticky.dialog.find('textarea').trigger('blur');
  });
  this.dialog.dialog('open');
};

EditableSticky.prototype.edit_message = function (value) {
  var thisSticky = this;
  var oldmessage = this.sticky.text;
  // Closing the window blurs the text box a second time; there is nothing to save if the text is unchanged.
  if (value === oldmessage || value === this.sticky.decodedText()) { return; }
  this.sticky.update(value);
  this.dialog.find('.stickyUpdated').text('Updating...').addClass('show');
  this.sticky.edit({ 'message': value, 'oldmessage': oldmessage }, function () {
    thisSticky.dialog.find('.stickyUpdated').text('Updated');
    setTimeout(function () { thisSticky.dialog.find('.stickyUpdated').removeClass('show'); }, 2000);
  });
};

EditableSticky.prototype.upVote = function () {
  var thisSticky = this;
  this.dialog.find('.voteUpdated').text('Updating...').addClass('show');
  this.sticky.edit_vote(this.sticky.votes + 1, function () {
    $('.count', thisSticky.dialog).text(thisSticky.sticky.votes);
    $('.voteUpdated', thisSticky.dialog).text('Updated');
    setTimeout(function () { $('.voteUpdated', thisSticky.dialog).removeClass('show'); }, 2000);
  });
};
