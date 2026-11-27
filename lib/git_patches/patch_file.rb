# frozen_string_literal: true

module GitPatches
  # A patch as a `git format-patch` file for `git am`: `From:`, `Date:`, and
  # `Subject:` headers, the message, a `---` line, and the diff. It has no
  # other header of the email the patch came in.
  class PatchFile
    def initialize(patch)
      @patch = patch
    end

    def to_s
      headers = { "From" => @patch.author.to_s, "Date" => @patch.date, "Subject" => @patch.subject }
      head = headers.filter_map { |name, value| "#{name}: #{one_line(value)}\n" if present?(value) }
      message = @patch.message.empty? ? "" : "#{@patch.message}\n"
      "#{head.join}\n#{message}---\n#{@patch.diff}"
    end

    private

    def present?(value) = !value.to_s.strip.empty?

    def one_line(value) = value.to_s.gsub(/\s*[\r\n]+\s*/, " ").strip
  end
end
