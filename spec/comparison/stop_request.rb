# frozen_string_literal: true

# A signal that asks this process to stop, which it takes when it can stop with nothing
# left behind. An exception from a signal can come as a program is being started or a
# folder removed, and leave either.
class StopRequest
  SIGNALS = %w[INT TERM].freeze

  # The name of the signal that came, such as SIGINT, or nil.
  attr_reader :signal

  # Yields a StopRequest, and returns what the block returns. When a signal came, ends
  # the process by it instead, once the block has ended.
  def self.watch
    request = new
    request.listen
    result = yield(request)
    request.signal ? request.obey : result
  end

  # Notes the first signal that comes, and lets a second one end the process.
  def listen
    SIGNALS.each { |name| Signal.trap(name) { note(name) } }
  end

  # Ends the process by the signal that came.
  def obey
    $stdout.flush
    Process.kill(@signal.delete_prefix("SIG"), Process.pid)
    # The signal can take a moment to end the process.
    sleep
  end

  private

  def note(name)
    @signal = "SIG#{name}"
    SIGNALS.each { |each| Signal.trap(each, "SYSTEM_DEFAULT") }
  end
end
