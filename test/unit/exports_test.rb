require "test_helper"

class ExportsTest < ActiveSupport::TestCase
  def board(sections, description = "About")
    Retro.new(:name => "Team R&amp;D", :description => description).tap do |retro|
      sections.each do |name, messages|
        section = retro.sections.build(:name => CGI.escapeHTML(name))
        messages.each { |message| section.points.build(:message => CGI.escapeHTML(message)) }
      end
    end
  end

  def pages(retro)
    RetroPdf.new(retro).render.scan(%r{/Type /Page\b}).size
  end

  def workbook(retro)
    files = {}
    Zip::InputStream.open(StringIO.new(RetroSpreadsheet.new(retro).render)) do |zip|
      while (entry = zip.get_next_entry)
        files[entry.name] = zip.read
      end
    end
    files
  end

  def sheet_names(retro)
    Nokogiri::XML(workbook(retro)["xl/workbook.xml"]).remove_namespaces!.xpath("//sheet/@name").map(&:value)
  end

  def texts(retro)
    Nokogiri::XML(workbook(retro)["xl/sharedStrings.xml"]).remove_namespaces!.xpath("//t").map(&:text)
  end

  def test_pdf_takes_any_language
    ["Привет", "sličnog sadržaja", "ครูเริ่ด", "שלום", "عمل برنامج", "日本語", "한국어", "हिन्दी", "→ ✓", "🎉👍🏽", "a\u200Bb"].each do |message|
      assert RetroPdf.new(board("S" => [message])).render.start_with?("%PDF"), message
    end
  end

  def test_pdf_without_a_description
    assert RetroPdf.new(board({ "S" => ["a"] }, nil)).render.start_with?("%PDF")
  end

  def test_pdf_carries_a_long_note_over_to_more_pages
    assert_equal 1, pages(board("S" => ["short"]))
    assert_operator pages(board("S" => ["word " * 3000])), :>, 5
  end

  def test_pdf_splits_a_note_without_losing_any_of_it
    note = (1..2000).map { |number| "w#{number}" }.join(" ") + "\n\n" + "x" * 5000
    parts = RetroPdf.new(nil).send(:split, note)
    assert_operator parts.size, :>, 1
    assert_equal note.gsub(/\s/, ""), parts.join.gsub(/\s/, "")
  end

  def test_pdf_parts_the_texts_of_a_merged_note
    rows = RetroPdf.new(nil).send(:note_rows, "first\n---------------\nsecond\n---------------\n")
    assert_equal [["first", nil], ["second", :merged]], rows
    assert_equal [["", nil]], RetroPdf.new(nil).send(:note_rows, "")
  end

  def test_pdf_is_branded
    pdf = RetroPdf.new(board("S" => ["a"])).render
    assert_match "https://ideaboardz.com", pdf
    assert_match "/Creator", pdf
  end

  def test_arabic_letters_join
    # Beginning, middle and end shapes, then lam and alef as one letter.
    assert_equal "\uFECB\uFEE4\uFEDE", ArabicLetters.join("عمل")
    assert_equal "\uFEFB", ArabicLetters.join("لا")
  end

  def test_english_and_numbers_keep_their_direction_in_right_to_left_text
    # Prawn reverses the whole line when it draws it.
    text = PdfText.new("גרסה 2.5 של Rails")
    assert text.rtl?
    assert_equal "Rails לש 2.5 הסרג", text.text.reverse
  end

  def test_excel_sheet_names_are_ones_excel_accepts
    names = sheet_names(board("Pros / Cons: [a]" => [], "Same" => [], "same" => [], "???" => [], "" => [],
      "A very long section name that goes on" => [], "A very long section name that goes on too" => []))
    assert_equal 7, names.map(&:downcase).uniq.size
    names.each do |name|
      assert_includes 1..31, name.length
      assert_no_match(%r{[\\/?*:\[\]]}, name)
    end
  end

  def test_excel_holds_plain_text
    found = texts(board("Pros & Cons" => ["Tom & Jerry", "=SUM(1+1)", "a\u0001b", "🎉 Привет"]))
    assert_includes found, "Pros & Cons"
    assert_includes found, "Tom & Jerry"
    assert_includes found, "ab"
    assert_includes found, "🎉 Привет"
    assert_empty workbook(board("S" => ["=SUM(1+1)"])).values.grep(/<f>/)
  end

  def test_excel_splits_a_note_too_long_for_a_cell
    found = texts(board("S" => ["y" * 40_000]))
    assert_operator found.map(&:length).max, :<=, 32_767
    assert_equal 40_000, found.join.count("y")
  end
end
