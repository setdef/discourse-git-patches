# frozen_string_literal: true

require_relative "../../lib/git_patches/email_text"

# Reads a fixture in spec/fixtures/emails into the EmailText a mail parser
# would make of it. The fixtures are 8-bit text with unencoded headers, so
# unfolding the headers is all the decoding they need.
module FixtureEmail
  DIRECTORY = File.expand_path("../fixtures/emails", __dir__)

  def self.raw(name) = File.read(File.join(DIRECTORY, "#{name}.eml"), encoding: "UTF-8")

  def self.load(name)
    head, body = raw(name).split("\n\n", 2)
    headers = head.gsub(/\n[ \t]+/, " ").lines.to_h { |line| line.chomp.split(": ", 2) }
    GitPatches::EmailText.new(
      from: headers["From"],
      date: headers["Date"],
      subject: headers["Subject"],
      body: body,
    )
  end
end
