# Arabic letters change shape depending on their neighbours. Fonts normally do this through a
# text shaping engine, which Prawn lacks, so this swaps each letter for the Unicode character
# that already has the right shape.
module ArabicLetters
  # Unicode lists the shapes of a letter side by side, always in this order:
  # alone, at the end of a word, at the start, in the middle. Some letters only have the first one or two.
  SHAPES = [*0xFB50..0xFBB1, *0xFBD3..0xFBE9, *0xFBFC..0xFBFF, *0xFE80..0xFEFC]
    .map { |code| [code].pack('U') }
    .group_by { |shape| shape.unicode_normalize(:nfkc) }
    .freeze

  LAM = "\u0644"
  MARK = /\p{Mn}/
  TATWEEL = "\u0640"

  def self.join(text)
    text.gsub(/[\p{Arabic}\p{Mn}#{TATWEEL}\u200C\u200D]+/) { |word| shape(word) }
  end

  def self.shape(word)
    # Lam followed by alef is written as one letter.
    letters = word.scan(/#{LAM}[\u0622\u0623\u0625\u0627]|./m)
    letters.each_with_index.map { |letter, index|
      shapes = SHAPES[letter]
      next letter unless shapes

      before = joins_next?(neighbour(letters, index, -1))
      after = shapes.size == 4 && joins_previous?(neighbour(letters, index, 1))
      shapes[(after ? 2 : 0) + (before ? 1 : 0)] || shapes.first
    }.join
  end

  # The next letter in a direction, looking past vowel marks.
  def self.neighbour(letters, index, step)
    index += step
    index += step while index >= 0 && letters[index]&.match?(/\A#{MARK}\z/)
    index >= 0 ? letters[index] : nil
  end

  def self.joins_next?(letter)
    letter == TATWEEL || letter == "\u200D" || SHAPES[letter]&.size == 4
  end

  def self.joins_previous?(letter)
    letter == TATWEEL || letter == "\u200D" || SHAPES[letter].to_a.size >= 2
  end
end
