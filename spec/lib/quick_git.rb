# frozen_string_literal: true

# The git on macOS's path looks for Git each time it runs, which takes ten times
# as long as what the specs ask of Git.
exec_path = IO.popen(%w[git --exec-path], &:read).chomp
ENV["PATH"] = [exec_path, ENV["PATH"]].join(File::PATH_SEPARATOR)
