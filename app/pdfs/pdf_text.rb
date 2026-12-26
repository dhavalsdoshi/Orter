# Prepares a sticky's text for Prawn, which draws characters one by one from left to right:
# it neither joins Arabic letters nor lays out right-to-left text by itself.
class PdfText
  RTL = '\p{Hebrew}\p{Arabic}'
  LTR = '[[\p{L}\p{N}]&&[^\p{Hebrew}\p{Arabic}]]|[\p{N}]'
  LTR_RUN = /(?:#{LTR})(?:[^#{RTL}\n]*(?:#{LTR}))?/
  RTL_RUN = /[#{RTL}](?:(?:(?!#{LTR})[^\n])*[#{RTL}])?/
  BRACKETS = ['()[]{}<>«»', ')(][}{><»«']

  # Marks that steer layout and have no picture of their own: joiners, direction marks,
  # emoji variation selectors and skin tones, and control characters.
  INVISIBLE = /[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF\uFE00-\uFE0F\u{1F3FB}-\u{1F3FF}]|[[:cntrl:]&&[^\n]]/

  # In Hindi the short i is typed after its letter but written before it.
  HINDI_SHORT_I = /((?:[\u0915-\u0939\u0958-\u095F]\u093C?\u094D)*[\u0915-\u0939\u0958-\u095F]\u093C?)\u093F/

  attr_reader :text

  # Takes the text as stored, with its HTML escaping.
  def initialize(stored)
    clean = CGI.unescapeHTML(stored.to_s).scrub('').unicode_normalize(:nfc)
    clean = clean.gsub(/\r\n?/, "\n").gsub("\t", '    ')
    @rtl = clean.scan(/[#{RTL}]/).size > clean.scan(/[\p{L}&&[^#{RTL}]]/).size
    drawn = ArabicLetters.join(clean).gsub(INVISIBLE, '').gsub(HINDI_SHORT_I, "\u093F\\1")
    @text = order(drawn)
  end

  def rtl?
    @rtl
  end

  private

  # In a right-to-left cell Prawn reverses every line, so words and numbers that read left to right
  # are reversed here first and come out the right way round. In a left-to-right cell it is the
  # right-to-left words that need reversing.
  def order(text)
    return text.gsub(RTL_RUN) { |run| run.scan(/\X/).reverse.join.tr(*BRACKETS) } unless rtl?

    text.split(/(#{LTR_RUN})/).each_with_index.map { |part, index|
      index.odd? ? part.reverse : part.tr(*BRACKETS).gsub(/\p{L}\p{M}+/, &:reverse)
    }.join
  end
end
