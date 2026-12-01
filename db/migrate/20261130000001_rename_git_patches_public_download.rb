# frozen_string_literal: true

class RenameGitPatchesPublicDownload < ActiveRecord::Migration[8.0]
  def up
    rename "git_patches_public_download", "git_patches_serve_files"
  end

  def down
    rename "git_patches_serve_files", "git_patches_public_download"
  end

  private

  def rename(old, new)
    execute "UPDATE site_settings SET name = '#{new}' WHERE name = '#{old}'"
  end
end
