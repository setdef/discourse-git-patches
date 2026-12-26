# frozen_string_literal: true

module GitPatches
  # A program that this process starts, and everything that the program starts,
  # none of which outlives the wait for it.
  class ChildProcess
    # Runs the command, and waits for it and for everything that it starts to end.
    #
    # Returns its Process::Status, or nil when that takes longer. The command and
    # the options are Process.spawn's. Nothing the command starts is left, even when
    # something stops the thread that waits.
    def self.run(*command, seconds:, **options)
      Thread.handle_interrupt(Object => :never) do
        child = new(command, options)
        begin
          ended = Thread.handle_interrupt(Object => :immediate) { child.ended?(seconds) }
        ensure
          status = child.stop
        end
        status if ended
      end
    end

    # Starts the command, with its options.
    def initialize(command, options)
      @running, held = IO.pipe
      @pid = Process.spawn(*command, held => held, :pgroup => true, **options)
    ensure
      held.close
      @running.close unless @pid
    end

    # Whether all of it ends within so many seconds. The system closes a pipe that
    # all of it holds when the last of it ends, which doesn't reap it.
    def ended?(seconds) = !@running.wait_readable(seconds).nil?

    # Kills what is left, and returns the command's Process::Status. The system gives
    # the command's ID to nothing else before it's reaped, so it's reaped last.
    def stop
      kill
      Process.wait2(@pid).last
    ensure
      @running.close
    end

    private

    def kill
      Process.kill(:KILL, -@pid)
    rescue Errno::ESRCH, Errno::EPERM
      # All of it has ended.
    end
  end
end
