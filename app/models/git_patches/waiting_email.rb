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
    ANSWER = "git_patches_limit_reached"

    # Other patches of the sender wait, and this one goes behind them.
    class OthersWait < StandardError
    end

    # Discourse's record of the last try, or nil while there is none.
    belongs_to :incoming_email, optional: true

    # Those that it's time to receive, in the order in which they were sent. A limit is on
    # a sender, so while it lasts for one of their emails, it does for the others.
    scope :due,
          -> do
            limited = where("try_at > ?", Time.zone.now).select(:user_id)
            where
              .not(user_id: limited)
              .or(where("created_at <= ?", LONGEST.ago))
              .order(:sent_at, :id)
          end

    # arrival: the Arrival of the email.
    # mail: its Mail::Message.
    # Returns one that isn't saved.
    def self.of(arrival, mail)
      new(
        bytes: arrival.bytes,
        encoding: arrival.bytes.encoding.name,
        source: arrival.source,
        sent_at: mail.date,
        created_at: Time.zone.now,
      )
    end

    # Has Discourse receive each that is due, and still is when its turn comes. One that
    # fails keeps no other from its turn. No two calls may run at once.
    def self.receive_due
      due.ids.each do |id|
        due.where(id: id).each(&:receive)
      rescue StandardError => e
        Discourse.warn_exception(e, message: "Failed to post a patch that waited")
      end
    end

    # Has Discourse receive the email, as it did when the email arrived.
    def receive
      email = String.new(bytes, encoding: encoding)
      Email::Processor.process!(email, source: source&.to_sym, git_patches_waiting: self)
    end

    # Yields, for Discourse to receive the email again, unless the email has its post
    # already.
    # text: the email, as Email::Receiver has it.
    # Raises what the block raises.
    def try_again(text)
      unless posted?(text)
        forget_last_try
        yield
      end
      delete
    rescue RateLimiter::LimitExceeded
      raise
    rescue StandardError
      delete
      raise
    end

    # Has the email wait until a limit is over, or refuses it when that takes too long.
    # limit: the RateLimiter::LimitExceeded.
    # record: the IncomingEmail that Discourse has made of the email.
    def wait_for(limit, record)
      over = limit.available_in.seconds.from_now
      return refuse(limit, record) if limit.available_in.negative? || over > created_at + LONGEST
      wait_until(over, record)
      Jobs.enqueue_in(limit.available_in, :git_patches_receive_waiting)
    end

    # An error on Discourse's record of the email would have it among those refused.
    def wait_until(time, record)
      update!(user_id: record.user_id, incoming_email: record, try_at: time)
      record.update_columns(error: nil)
    end

    private

    # Discourse doesn't make a post of an email that it has a record of.
    def forget_last_try
      transaction do
        last = incoming_email
        update!(incoming_email: nil)
        last&.delete
      end
    end

    # Whether Discourse has made a post of the email, or put it in the review queue, as it
    # has when the forum stopped just after. Discourse saves the email with either.
    def posted?(text)
      Post.with_deleted.exists?(user_id: user_id, raw_email: text) ||
        ReviewableQueuedPost.where(target_created_by_id: user_id).exists?(
          ["payload->>'raw_email' = ?", text],
        )
    end

    # Answers the sender once a day, as Discourse does for each of its reasons, so that no
    # two programs answer each other without end.
    def refuse(limit, record)
      about = { former_title: record.subject, reason: limit.description }
      answer = RejectionMailer.send_rejection(ANSWER, record.from_address, about)
      record.update!(rejection_message: answer.body.to_s)
      if first_today?(record)
        Jobs.enqueue(:git_patches_answer, to: record.from_address, about: about)
      end
      delete
    end

    # Several patches can be refused at one moment, and Redis tells only one of them so.
    def first_today?(record)
      key = "git_patches_answered_#{record.user_id}_#{Time.zone.today}"
      Discourse.redis.set(key, record.id, nx: true, ex: 25.hours.to_i)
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
