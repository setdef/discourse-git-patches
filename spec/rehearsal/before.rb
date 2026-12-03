# frozen_string_literal: true

# Run by bin/rehearse-upgrade with an old version of this plugin: makes a forum,
# posts invented patch emails to it, and does to some posts what people do.

FIXTURES = "/plugin/spec/fixtures/emails"

Jobs.run_immediately!
ActionMailer::Base.delivery_method = :test
SiteSetting.email_in = true
SiteSetting.title = "Rehearsal"

category =
  Category.create!(
    name: "Patches",
    user: Discourse.system_user,
    email_in: "patches@example.com",
    email_in_allow_strangers: true,
  )
category.set_permissions(everyone: :full)
category.save!

def receive(fixture, as:)
  raw = File.binread("#{FIXTURES}/#{fixture}.eml")
  raw = yield raw if block_given?
  raw = raw.sub(/^Message-ID: .*\n/i, "").sub(/^To:/, "Message-ID: <#{as}@example.com>\nTo:")
  raw = raw.sub(/^Subject: (.*)$/) { "Subject: #{Regexp.last_match(1)} (#{as})" }
  post = Email::Receiver.new(raw).process!
  post.custom_fields["rehearsal"] = as
  post.save_custom_fields
  post
end

%w[single other_author fences markup sent_other_author sent_long_line sent_binary].each do |name|
  receive(name, as: name)
end
receive(:sent_utf8_quoted, as: "encoded")
receive(:sent_latin1, as: "latin1")
receive(:sent_utf8, as: "tea") { |raw| raw.sub("+Zo".b, "+茶 Zo".b) }

edited = receive(:single, as: "edited")
PostRevisor.new(edited).revise!(
  Discourse.system_user,
  { raw: edited.raw.sub("Hello", "Goodbye") },
  skip_validations: true,
)
retyped = receive(:single, as: "retyped")
PostRevisor.new(retyped).revise!(
  Discourse.system_user,
  { raw: retyped.raw.sub("reads warmer", "is warmer") },
  skip_validations: true,
)
replied = receive(:single, as: "replied")
PostRevisor.new(replied).revise!(
  Discourse.system_user,
  { raw: "#{replied.raw}\n\nApplied, thank you." },
  skip_validations: true,
)
deleted = receive(:single, as: "deleted")
PostDestroyer.new(Discourse.system_user, deleted).destroy

SiteSetting.git_patches_enabled = false
receive(:single, as: "trimmed")
SiteSetting.git_patches_enabled = true
receive(:reply, as: "reply")
SiteSetting.git_patches_public_download = false

Post
  .with_deleted
  .where(via_email: true)
  .find_each do |post|
    post.custom_fields["rehearsal_raw"] = post.raw
    post.custom_fields["rehearsal_cooked"] = post.cooked
    post.custom_fields["rehearsal_version"] = post.version.to_s
    post.save_custom_fields
  end
puts "Posted #{Post.with_deleted.where(via_email: true).count} emails"
