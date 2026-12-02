# frozen_string_literal: true

# Warns admins who have Discourse check senders that it skips the check for a
# category that is a mailing list mirror and takes email.
class ProblemCheck::GitPatchesMirrorSkipsSenderCheck < ProblemCheck
  def self.enabled?
    SiteSetting.git_patches_enabled && SiteSetting.email_in &&
      SiteSetting.email_in_authserv_id.present?
  end

  def call
    mirrors = Category.where(mailinglist_mirror: true).where.not(email_in: [nil, ""])
    problem if mirrors.exists?
  end
end
