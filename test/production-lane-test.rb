# ABOUTME: Exercises the Production lane through the locked Fastlane runtime and real Git checks.
# ABOUTME: Replaces signing and Play upload boundaries so no release is built or published.

require "fastlane"
require "fileutils"
require "open3"
require "stringio"
require "tmpdir"

Fastlane.load_actions
FastlaneCore::UI.ui_object.instance_variable_set(:@log, Logger.new(StringIO.new))

class ReleaseLane < Fastlane::FastFile
  attr_reader :events

  def initialize(root, &build)
    @events = []
    @build = build
    super(File.join(root, "fastlane/Fastfile"))
  end

  def sh(*command, chdir:)
    return super(*command, chdir: chdir) unless command == ["./scripts/build-release.sh"]
    @events << :build
    Dir.chdir(chdir) { @build.call } if @build
    ""
  end

  def upload_to_play_store(**)
    @events << :upload
  end
end

def git(*args)
  output, status = Open3.capture2e("git", *args)
  abort output unless status.success?
  output.strip
end

def run_lane(root, options, error: nil, events: [], &build)
  release = ReleaseLane.new(root, &build)
  actual_error = nil
  begin
    release.runner.execute(:production, :android, options)
  rescue StandardError => failure
    actual_error = failure.message
  end
  abort "FAIL expected error #{error.inspect}, got #{actual_error.inspect}" unless error ? actual_error&.include?(error) : actual_error.nil?
  abort "FAIL expected external actions #{events.inspect}, got #{release.events.inspect}" unless release.events == events
end

project = File.expand_path("..", __dir__)
Dir.mktmpdir("production-lane-test") do |root|
  FileUtils.mkdir_p(["#{root}/fastlane/metadata/android/sr/changelogs", "#{root}/scripts"])
  FileUtils.cp("#{project}/fastlane/Fastfile", "#{root}/fastlane/Fastfile")
  FileUtils.cp("#{project}/scripts/check-release.rb", "#{root}/scripts/check-release.rb")
  File.write("#{root}/pubspec.yaml", "version: 1.2.3+7\n")
  File.write("#{root}/.gitignore", "/build/\n/android/key.properties\n")
  Dir.chdir(root) do
    git("init", "-q")
    git("config", "user.name", "Release lane test")
    git("config", "user.email", "release-lane@example.invalid")
    git("config", "tag.gpgSign", "false")
    git("add", ".")
    git("-c", "commit.gpgsign=false", "commit", "-qm", "Prepare release version")
    incomplete = git("rev-parse", "HEAD")
    File.write("fastlane/metadata/android/sr/changelogs/7.txt", "Ispravke za prikaz polena.\n")
    git("add", ".")
    git("-c", "commit.gpgsign=false", "commit", "-qm", "Add Serbian release notes")
    commit = git("rev-parse", "HEAD")
    git("-c", "tag.gpgSign=false", "tag", "-a", "v1.2.3+7", "-m", "Release 1.2.3+7")
    options = {version: "1.2.3+7"}

    run_lane(root, {}, error: "version")
    run_lane(root, {version: "1.2.4+8"}, error: "Cannot resolve release commit")
    run_lane(root, {version: "1.2.3"}, error: "positive build number")
    File.write("source.txt", "uncommitted source\n")
    run_lane(root, options, error: "uncommitted or untracked")
    File.delete("source.txt")
    run_lane(root, options, events: [:build, :upload])
    run_lane(root, options, error: "uncommitted or untracked", events: [:build]) { File.write("source.txt", "build changed source\n") }
    File.delete("source.txt")
    run_lane(root, options, error: "Release commit changed", events: [:build]) { git("tag", "-f", "v1.2.3+7", incomplete) }
    run_lane(root, options, error: "Release commit changed")
    git("tag", "-f", "v1.2.3+7", commit)
    run_lane(root, options, error: "Checkout HEAD does not match", events: [:build]) { git("checkout", "-q", "--detach", incomplete) }
  end
end
puts "PASS real Fastlane Production lane blocks build/upload when release provenance fails"
