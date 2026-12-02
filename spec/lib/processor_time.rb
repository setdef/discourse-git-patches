# frozen_string_literal: true

# The processor time that something takes, in seconds, with that of the programs that it
# runs. Other work on the machine doesn't change it much.
module ProcessorTime
  def self.of
    before = now
    yield
    now - before
  end

  def self.now = Process.times.to_a.sum
  private_class_method :now
end
