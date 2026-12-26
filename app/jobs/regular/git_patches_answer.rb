# frozen_string_literal: true

module Jobs
  # Sends the answer to the sender of a refused patch. Sidekiq tries again later when the
  # mail server doesn't take it, and no patch waits for that.
  class GitPatchesAnswer < ::Jobs::Base
    # args: the address, as to, and what the answer has to say, as about.
    def execute(args)
      type = GitPatches::WaitingEmail::ANSWER
      about = args[:about].to_h.symbolize_keys
      Email::Sender.new(RejectionMailer.send_rejection(type, args[:to], about), type).send
    end
  end
end
