# frozen_string_literal: true

# The jobs that have Discourse receive email and answer it, run as Sidekiq runs them, each
# at its time, while the clock is frozen.
module EmailJobs
  CLASSES = [Jobs::ProcessEmail, Jobs::GitPatchesReceiveWaiting, Jobs::GitPatchesAnswer].freeze

  # Queues the email as Discourse does one that a mail server delivers.
  def deliver(raw)
    GitPatches::DeliveredEmails.new(Discourse.redis).add(raw.b)
    text = GitPatches::Conversion.text_of(raw.b)
    Jobs.enqueue(:process_email, mail: text, retry_on_rate_limit: true, source: "handle_mail")
  end

  # Receives the email as Discourse does one that it polls for.
  def poll(raw) = Email::Processor.process!(raw.b, source: :pop3_poll)

  # Runs what is queued for now, and what that queues for now.
  def work_off
    while (klass, job = queued.find { |_, waiting| time_of(waiting) <= Time.now.to_f })
      klass.jobs.delete(job)
      klass.new.perform(job["args"].first)
    end
  end

  # Runs what is queued for each moment until the time is over.
  def work_for(duration)
    finish = duration.from_now
    work_off
    while (time = queued.map { |_, job| time_of(job) }.min) && time <= finish.to_f
      freeze_time Time.zone.at(time)
      work_off
    end
    freeze_time finish
  end

  # Lets the time pass with nothing but the job of each minute, as after Redis was emptied.
  def work_each_minute_for(duration)
    work_off
    duration.in_minutes.to_i.times do
      forget_jobs
      freeze_time 1.minute.from_now
      receive_waiting
    end
  end

  def receive_waiting = Jobs::GitPatchesReceiveWaiting.new.perform({})

  def forget_jobs = CLASSES.each(&:clear)

  private

  def queued = CLASSES.flat_map { |klass| klass.jobs.map { |job| [klass, job] } }

  def time_of(job) = job["at"] || 0
end
