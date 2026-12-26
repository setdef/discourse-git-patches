# frozen_string_literal: true

# A signal that asks this process to stop, which it takes when it can stop with nothing
# left behind. An exception from a signal can come as a program is being started or a
# folder removed, and leave either.
class StopRequest
  SIGNALS = %w[INT TERM].freeze

  # The name of the signal that came, such as SIGINT, or nil.
  attr_reader :signal

  # Yields a StopRequest, and returns what the block returns. When a signal came, exits
  # instead, once the block has ended, with 128 and the signal's number, as a shell says
  # of a process that the signal ended. A process can't count on ending itself by a
  # signal: Linux drops one with no handler in the first process of a container.
  def self.watch
    request = new
    request.listen
    result = yield(request)
    request.signal ? exit(status(request.signal)) : result
  end

  # The exit status for a signal, by its name.
  def self.status(name) = 128 + Signal.list.fetch(name.delete_prefix("SIG"))

  # Notes the first signal that comes, and exits at a second.
  def listen
    SIGNALS.each { |name| Signal.trap(name) { note(name) } }
  end

  private

  def note(name)
    @signal = "SIG#{name}"
    SIGNALS.each { |each| Signal.trap(each) { exit!(self.class.status("SIG#{each}")) } }
  end
end
