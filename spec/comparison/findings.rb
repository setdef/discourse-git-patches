# frozen_string_literal: true

# What a comparison of emails with git am has found, and what it says at its end. The
# last line starts with Verdict, and tells a disagreement from anything else that stops
# a comparison.
class Findings
  # The most emails that a verdict lists: an issue has to have room for it.
  LISTED = 5_000

  DIFFERENT = "offered, and DIFFERENT"

  # What the plugin says of a patch when Git crashes, hangs, or can't write. A slow
  # computer would else compare fewer patches than a fast one, and pass.
  GIT_FAILED = "not offered: git"

  # Git failed as the plugin read an email.
  class GitFailed < StandardError
  end

  # numbers: the emails to compare.
  # again: the command that compares one of them again, with NUMBER for its number.
  # stop: a StopRequest, whose signal stops it between two emails.
  # out: where it writes.
  def initialize(numbers, again:, stop:, out: $stdout)
    @numbers = numbers
    @again = again
    @stop = stop
    @out = out
    @counts = Hash.new(0)
    @different = []
  end

  # Yields the number of each email, and takes from the block the way that it came, its
  # bytes, and what became of it. Then says what it found, whether it compared them all
  # or something stopped it, and returns the exit status: 0 when every offered patch is
  # as git am has it, 1 when one differs, and 2 when there is no verdict.
  def gather
    @numbers.each do |number|
      email = yield(number)
      break if @stop.signal
      add(number, *email)
    end
    report
  rescue StandardError => e
    @out.puts e.full_message(highlight: false) unless @stop.signal
    report(e)
  end

  # Says why no email is compared, and returns the exit status.
  def refuse(why) = report(why: why)

  private

  def add(number, way, bytes, outcome)
    raise GitFailed, "on email #{number}" if outcome == GIT_FAILED
    @counts[outcome] += 1
    @different << [number, way, bytes] if outcome == DIFFERENT
  end

  def compared = @counts.values.sum

  def applied? = @counts.keys.grep(/the same/).any?

  # Returns the exit status.
  def report(error = nil, why: nil)
    stopped = @stop.signal || described(error)
    @out.puts
    @counts.sort.each { |outcome, count| @out.puts "#{count.to_s.rjust(6)} #{outcome}" }
    @different.each { |email| show(*email) }
    @out.puts "", "To compare one of them again:", @again if @different.any?
    @out.puts "", "Verdict after #{compared} of #{@numbers.size} emails: #{verdict(stopped, why)}"
    @out.flush
    return 1 if @different.any?
    stopped || !applied? ? 2 : 0
  end

  def described(error) = error && "#{error.class}: #{error.message.split.join(" ")}"

  def show(number, way, bytes)
    @out.puts "", "== #{number}, #{way}", bytes.inspect.gsub("\\n", "\n")
  end

  def verdict(stopped, why)
    return interrupted(stopped) if stopped
    return "none compared. #{why}" if why
    return "#{differing} from git am: #{numbers_listed}" if @different.any?
    return "no offered patch differs from git am." if applied?
    "none is offered and applied, so nothing was compared."
  end

  def interrupted(stopped)
    stopped = "stopped by #{stopped}"
    return "#{stopped}, not by a disagreement. None differed so far." if @different.empty?
    "#{stopped}, and #{differing} from git am: #{numbers_listed}"
  end

  def differing = "#{@different.size} #{@different.size == 1 ? "differs" : "differ"}"

  def numbers_listed
    numbers = @different.first(LISTED).map(&:first).join(" ")
    more = @different.size - LISTED
    more.positive? ? "#{numbers} and #{more} more, which are above" : numbers
  end
end
