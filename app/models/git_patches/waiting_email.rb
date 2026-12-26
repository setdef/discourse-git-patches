# frozen_string_literal: true

module GitPatches
  # An email with a patch, which waits until its sender may post again by Discourse's
  # limits. It has the email as Discourse was given it, for Discourse to receive again. It
  # is there only while the email waits, and goes when Discourse's record of the email does.
  class WaitingEmail < ActiveRecord::Base
    self.table_name = "git_patches_waiting_emails"

    # The longest that an email waits. A patch is a post, or refused, within an hour of its
    # arrival, and this leaves time for the mail server that Discourse polls, and for the
    # last try.
    LONGEST = 50.minutes

    # What Discourse calls the answer to the sender of a refused patch.
    ANSWER = :git_patches_limit_reached
    private_constant :ANSWER

    # Those that it's time to receive, in the order in which they were sent.
    scope :due,
          -> do
            where("try_at <= ? OR created_at <= ?", Time.zone.now, LONGEST.ago).order(:sent_at, :id)
          end

    # arrival: the Arrival of the email.
    # mail: its Mail::Message.
    # Returns one that isn't saved.
    def self.of(arrival, mail)
      new(
        bytes: arrival.bytes.b,
        encoding: arrival.bytes.encoding.name,
        source: arrival.source,
        sent_at: mail.date,
        created_at: Time.zone.now,
      )
    end

    # Returns the limit on the emails of the user that wait, for another to wait behind them,
    # or nil when none waits.
    def self.limit_on(user)
      try_at = where(user_id: user.id).pick(:try_at)
      RateLimiter::LimitExceeded.new([try_at - Time.zone.now, 0].max) if try_at
    end

    # Has Discourse receive each that is due, unless another job does. One that fails keeps
    # no other from its turn.
    def self.receive_due
      due.ids.each do |id|
        DistributedMutex.synchronize("git_patches_waiting_email_#{id}") do
          due.find_by(id: id)&.receive
        end
      rescue StandardError => e
        Discourse.warn_exception(e, message: "Failed to post a patch that waited")
      end
    end

    # Has Discourse receive the email, as it did when the email arrived.
    def receive
      email = bytes.dup.force_encoding(encoding)
      Email::Processor.process!(email, source: source&.to_sym, git_patches_waiting: self)
    end

    # Yields, for Discourse to receive the email again, unless the email has its post
    # already.
    # text: the email, as Email::Receiver has it.
    # Returns what the block returns. Raises what the block raises.
    def try_again(text)
      unless posted?(text)
        forget_last_try
        post = yield
      end
      delete
      post
    rescue RateLimiter::LimitExceeded
      raise
    rescue StandardError
      delete
      raise
    end

    # Has the email wait until a limit is over, or refuses it when that takes too long.
    # limit: the RateLimiter::LimitExceeded.
    # record: the IncomingEmail that Discourse has made of the email.
    def wait(limit, record)
      over = limit.available_in.seconds.from_now
      update!(user_id: record.user_id, incoming_email_id: record.id, try_at: over)
      return refuse(limit, record) if limit.available_in.negative? || over > created_at + LONGEST
      self.class.where(user_id: user_id).update_all(try_at: over)
      record.update_columns(error: nil)
      Jobs.enqueue_in(limit.available_in, :git_patches_receive_waiting)
    end

    private

    # Discourse doesn't make a post of an email that it has a record of.
    def forget_last_try
      transaction do
        last = IncomingEmail.where(id: incoming_email_id)
        update_columns(incoming_email_id: nil)
        last.delete_all
      end
    end

    # Whether Discourse has made a post of the email, or put it in the review queue, as it
    # has when the forum stopped just after. Discourse saves the email with either.
    def posted?(text)
      queued = ReviewableQueuedPost.where(target_created_by_id: user_id)
      Post
        .with_deleted
        .where("updated_at >= ?", created_at)
        .exists?(user_id: user_id, raw_email: text) ||
        queued.exists?(["payload->>'raw_email' = ?", text])
    end

    # Answers the sender once a day, as Discourse does for each of its reasons, so that no
    # two programs answer each other without end. When the answer can't be sent, the email
    # stays, to be refused again.
    def refuse(limit, record)
      args = { former_title: record.subject, reason: limit.description }
      answer = RejectionMailer.send_rejection(ANSWER, record.from_address, args)
      text = answer.body.to_s
      Email::Sender.new(answer, ANSWER).send unless answered_today?(record.from_address)
      record.update!(rejection_message: text)
      delete
    rescue StandardError => e
      Discourse.warn_exception(e, message: "Failed to answer the sender of a patch")
    end

    def answered_today?(address)
      EmailLog.exists?(email_type: ANSWER, to_address: address, created_at: Time.zone.now.all_day)
    end
  end
end

# == Schema Information
#
# Table name: git_patches_waiting_emails
#
#  id                :bigint           not null, primary key
#  bytes             :binary           not null
#  encoding          :string           not null
#  sent_at           :datetime         not null
#  source            :string
#  try_at            :datetime         not null
#  created_at        :datetime         not null
#  incoming_email_id :integer
#  user_id           :integer          not null
#
# Indexes
#
#  index_git_patches_waiting_emails_on_incoming_email_id  (incoming_email_id)
#  index_git_patches_waiting_emails_on_user_id            (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (incoming_email_id => incoming_emails.id) ON DELETE => cascade
#
