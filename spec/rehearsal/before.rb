# frozen_string_literal: true

# Run by bin/rehearse-upgrade with an old version of this plugin: makes a forum,
# posts invented patch emails to it, and does to some posts what people do.

FIXTURES = "/plugin/spec/fixtures/emails"

# What the old version calls the setting that serves patch files: v0.1.0 and v0.1.1
# call it git_patches_public_download, and v0.2.0 git_patches_serve_files.
SERVES_FILES =
  %i[git_patches_public_download git_patches_serve_files].find do |name|
    SiteSetting.has_setting?(name)
  end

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
  raw = raw.sub(/^Message-ID: .*\n/i, "").sub(/^To:/) { "Message-ID: <#{as}@example.com>\nTo:" }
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
receive(:sent_utf8, as: "tea") { |raw| raw.sub("+Zo".b) { "+茶 Zo".b } }

def revise(post, raw)
  version = post.version
  PostRevisor.new(post).revise!(Discourse.system_user, { raw: raw }, skip_validations: true)
  raise "The edit of post #{post.id} was not made" if post.reload.version == version
end

# v0.1.0 and v0.1.1 put the diff in the text of a post, where someone can edit it.
# Later versions save the patch apart from the text, where no one can.
edited = receive(:single, as: "edited")
revise(edited, edited.raw.sub("Hello", "Goodbye")) if edited.raw.include?("diff --git")
retyped = receive(:single, as: "retyped")
revise(retyped, retyped.raw.sub("reads warmer", "is warmer"))
replied = receive(:single, as: "replied")
revise(replied, "#{replied.raw}\n\nApplied, thank you.")
deleted = receive(:single, as: "deleted")
PostDestroyer.new(Discourse.system_user, deleted).destroy

SiteSetting.git_patches_enabled = false
receive(:single, as: "trimmed")
SiteSetting.git_patches_enabled = true
receive(:reply, as: "reply")
SiteSetting.public_send("#{SERVES_FILES}=", false)

Post
  .with_deleted
  .where(via_email: true)
  .find_each do |post|
    post.custom_fields["rehearsal_raw"] = post.raw
    post.custom_fields["rehearsal_cooked"] = post.cooked
    post.custom_fields["rehearsal_version"] = post.version.to_s
    post.custom_fields["rehearsal_patch"] = post.custom_fields["git_patch"].to_json
    post.save_custom_fields
  end
puts "Posted #{Post.with_deleted.where(via_email: true).count} emails"
