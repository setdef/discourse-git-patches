# frozen_string_literal: true

require_relative "../../db/migrate/20261130000001_rename_git_patches_public_download"

RSpec.describe RenameGitPatchesPublicDownload do
  def rows =
    DB.query_single(
      "SELECT name || '=' || value FROM site_settings WHERE name LIKE 'git_patches_%'",
    )

  it "keeps the files off on a forum that turned them off under the old name" do
    DB.exec(<<~SQL)
      INSERT INTO site_settings (name, data_type, value, created_at, updated_at)
      VALUES ('git_patches_public_download', 5, 'f', NOW(), NOW())
    SQL
    silence_stdout { described_class.new.up }
    expect(rows).to eq(["git_patches_serve_files=f"])
    silence_stdout { described_class.new.down }
    expect(rows).to eq(["git_patches_public_download=f"])
  end
end
