# ABOUTME: Verifies the Flutter release version and Serbian changelog before tagging.
# ABOUTME: Reads both files from the exact Git commit selected for the release.

require "open3"
require "yaml"

def read_committed_file(commit, path, label)
  entry, status = Open3.capture2e("git", "ls-tree", commit, "--", path)
  unless status.success? && entry.start_with?("100644 blob ", "100755 blob ")
    abort "Missing #{label} #{path} in #{commit}. Commit it as a regular file before tagging."
  end

  contents, status = Open3.capture2e("git", "show", "#{commit}:#{path}")
  abort "Cannot read #{path} in #{commit}." unless status.success?
  contents
end

abort "Usage: ruby scripts/check-release.rb <version> <commit>" unless ARGV.length == 2
expected_version, ref = ARGV
version_code = expected_version[/\A\d+\.\d+\.\d+\+([1-9]\d*)\z/, 1]
abort "Expected a release version with a positive build number, for example 1.2.3+8." unless version_code

commit, status = Open3.capture2e("git", "rev-parse", "--verify", "--end-of-options", "#{ref}^{commit}")
abort "Cannot resolve release commit #{ref.inspect}." unless status.success?
commit = commit.strip

pubspec = read_committed_file(commit, "pubspec.yaml", "manifest")
begin
  manifest = YAML.safe_load(pubspec)
rescue Psych::Exception => error
  abort "Cannot parse pubspec.yaml in #{commit}. #{error.message}"
end
version = manifest["version"] if manifest.is_a?(Hash)
abort "Missing version in pubspec.yaml in #{commit}." if version.nil?
unless version == expected_version
  abort "pubspec.yaml has version #{version.inspect}. Expected #{expected_version.inspect} in #{commit}."
end

path = "fastlane/metadata/android/sr/changelogs/#{version_code}.txt"
notes = read_committed_file(commit, path, "changelog")
abort "Empty changelog #{path} in #{commit}. Commit Serbian release notes before tagging." if notes.strip.empty?

puts "Verified #{expected_version} in #{commit} with #{path}."
