# frozen_string_literal: true

require "mail"
require_relative "../../lib/git_patches/mail_reader"
require_relative "quick_git"

# The emails in spec/fixtures/emails, and the patches in them.
module FixtureEmail
  DIRECTORY = File.expand_path("../fixtures/emails", __dir__)

  def self.raw(name) = File.read(File.join(DIRECTORY, "#{name}.eml"), encoding: "UTF-8")

  def self.body(name) = raw(name).partition("\n\n").last

  def self.patch(name)
    arrival = GitPatches::Arrival.new(bytes: raw(name).b, source: :pop3_poll)
    GitPatches::MailReader.patch(raw(name).scrub, arrival)
  end

  # The Email::Receiver of an email that Discourse polled.
  def self.receiver(raw) = Email::Receiver.new(raw.b, source: :pop3_poll)

  # What Discourse keeps of the patch in the email.
  def self.saved(name) = GitPatches::SavedPatch.dump(patch(name))
end
