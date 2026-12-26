# frozen_string_literal: true

# A line that Cutter writes each release's version into, known by the literal text
# before the version and after it, as .config/cutter.yml lists them. Cutter isn't a
# gem to load, and `cutter lint` doesn't look for these lines, so this class follows
# the rule under Declarations in Cutter's release reference.
class VersionLine
  # A version that Cutter can compare with the next one: three numbers, or a
  # pre-release that Cutter makes, as SemVer, RubyGems, or Python writes it.
  NUMBER = "(?:0|[1-9][0-9]*)"
  READABLE = /\A#{NUMBER}\.#{NUMBER}\.#{NUMBER}(?:(?:-|\.pre\.)beta\.#{NUMBER}|b#{NUMBER})?\z/

  # texts: `before`, the text right before the version, `after`, the text right after
  # it, or an empty one where the version ends its line, and optionally `below`, the
  # start of the line that this one is looked for under.
  # optional: whether to look in the whole text when no line starts that way.
  def initialize(texts, optional: false)
    @before, @after, @below = texts.values_at("before", "after", "below")
    @optional = optional
    ending = @after.empty? ? "\\r?$" : Regexp.escape(@after.b)
    start = @before.empty? ? "^" : Regexp.escape(@before.b)
    @pattern = Regexp.new("#{start}([0-9][0-9A-Za-z.+-]*?)#{ending}".b)
  end

  # Returns what the first such line of the text states as the version, or nil.
  def stated(text) = section(text.b)[@pattern, 1]

  # Returns the line with the version in it, for a person to read.
  def example(version)
    place = @after.empty? ? " at the end of a line" : ""
    under = @below ? ", below the line that starts with `#{@below}`" : ""
    "`#{@before}#{version}#{@after}`#{place}#{under}"
  end

  private

  # A section ends at the next line that is indented as its first one is, and
  # starts with the same character.
  def section(text)
    return text unless @below
    lines = text.lines
    heading = @below.b.lstrip
    first = lines.index { |line| line.lstrip.start_with?(heading) }
    return @optional ? text : "" unless first
    boundary = lines[first][/\A[ \t]*/] + heading[0]
    lines.drop(first + 1).take_while { |line| !line.start_with?(boundary) }.join
  end
end
