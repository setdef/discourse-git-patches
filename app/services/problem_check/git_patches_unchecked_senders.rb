# frozen_string_literal: true

# Warns admins that anyone could post as a member, on a forum that takes email
# into a category and has no mail server's checks to go by. Discourse may still
# be safe, when a mail receiver checks senders first, which it can't tell.
class ProblemCheck::GitPatchesUncheckedSenders < ProblemCheck
  def self.enabled?
    SiteSetting.git_patches_enabled && SiteSetting.email_in &&
      Category.where.not(email_in: [nil, ""]).exists?
  end

  def call
    problem if SiteSetting.email_in_authserv_id.blank?
  end
end
