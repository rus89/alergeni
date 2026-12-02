# ABOUTME: Exercises both Play lanes with the locked Fastlane runtime and isolated Git fixtures.
# ABOUTME: Runs real release checks, metadata generation and Supply; replaces signing, ASO and Play boundaries.

# Caller credentials, release settings, Git configuration and build context must not affect this test.
ENV.keys.grep(/\A(?:SUPPLY_|GIT_|ASO_TOOL\z|TEST_ASO_FAIL\z)/).each { |key| ENV.delete(key) }
ENV["GIT_CONFIG_NOSYSTEM"] = "1"
ENV["GIT_CONFIG_GLOBAL"] = File::NULL
ENV["FASTLANE_MAX_NUMBER_OF_THREADS"] = "1"
ENV["FASTLANE_OPT_OUT_USAGE"] = "true"
ENV["FASTLANE_SKIP_UPDATE_CHECK"] = "true"

require "fastlane"
require "supply"
require "supply/options"
require "fileutils"
require "open3"
require "stringio"
require "tmpdir"

Fastlane.load_actions
FastlaneCore::UI.ui_object.instance_variable_set(:@log, Logger.new(StringIO.new))

class FakePlay
  attr_reader :events, :metadata
  attr_accessor :fail_metadata

  def initialize(events, version_codes: [5, 6])
    @events = events
    @track = AndroidPublisher::Track.new(
      track: "production",
      releases: version_codes.map.with_index { |code, index| AndroidPublisher::TrackRelease.new(version_codes: [code.to_s], status: index.zero? ? "completed" : "inProgress") }
    )
  end

  def begin_edit(package_name:)
    raise "Wrong application" unless package_name == EXPECTED_PACKAGE
    @events << :begin
  end

  def track_version_codes(track)
    raise "Wrong track" unless track == "production"
    @events << :read_versions
    @track.releases.flat_map(&:version_codes)
  end

  def abort_current_edit
    @events << :abort
  end

  def tracks(track)
    raise "Wrong track" unless track == "production"
    @events << :tracks
    [@track]
  end

  def upload_bundle(path)
    raise "Wrong bundle" unless path.end_with?("/build/app/outputs/bundle/release/app-release.aab") && File.read(path) == "signed fixture"
    @events << :bundle
    7
  end

  def update_track(track, value)
    raise "Unexpected release mutation" unless track == "production" && value.releases.one? && value.releases.first.version_codes == [7] && value.releases.first.status == "completed"
    @track = value
    @events << :track_update
  end

  def listing_for_language(language)
    raise "Wrong locale" unless language == "sr"
    @events << :listing
    listing = Struct.new(:title, :short_description, :full_description).new
    play = self
    listing.define_singleton_method(:save) { play.save_listing(self) }
    listing
  end

  def save_listing(listing)
    raise "Rejected metadata fixture" if fail_metadata
    @metadata = [listing.title, listing.short_description, listing.full_description]
    @events << :metadata
  end

  def upload_image(image_path:, image_type:, language:)
    raise "Wrong image" unless File.file?(image_path) && language == "sr"
    @events << image_type.to_sym
  end

  def clear_screenshots(image_type:, language:)
    raise "Wrong screenshot type" unless image_type == "phoneScreenshots" && language == "sr"
    @events << :clear_screenshots
  end

  def upload_changelogs(track, name)
    raise "Wrong changelog" unless name == "production" && track.releases.first.release_notes.first.text == "Ispravke i poboljšanja aplikacije.\n"
    @events << :changelog
  end

  def commit_current_edit!
    @events << :commit
  end
end

# Keep the actual actions, option resolution, uploader, worker and file reads; replace only network I/O.
class << Supply::Client
  attr_accessor :test_client
  def make_from_config
    test_client || raise("No fake Play client configured")
  end
end

class ReleaseLane < Fastlane::FastFile
  def initialize(root, events, &build)
    @events = events
    @build = build
    super(File.join(root, "fastlane/Fastfile"))
  end

  def sh(*command, chdir:)
    if command == ["./scripts/build-release.sh"]
      @events << :build
      FileUtils.mkdir_p(File.join(chdir, "build/app/outputs/bundle/release"))
      File.write(File.join(chdir, "build/app/outputs/bundle/release/app-release.aab"), "signed fixture")
      Dir.chdir(chdir) { @build.call } if @build
      return ""
    end
    @events << :verify if command.first(2) == ["ruby", "scripts/check-release.rb"]
    @events << :check if command[1] == "check"
    @events << :check_sources if command[1] == "check-sources"
    @events << :sync if command == ["./scripts/sync-play-metadata.sh"]
    super(*command, chdir: chdir)
  end
end

def git(*args)
  output, status = Open3.capture2e("git", "-c", "core.hooksPath=#{File::NULL}", *args)
  abort output unless status.success?
  output.strip
end

def run_lane(root, lane = :production, options = {version: "1.2.3+7"}, error: nil, events: [], version_codes: [5, 6], fail_metadata: false, &build)
  actual_events = []
  play = FakePlay.new(actual_events, version_codes: version_codes)
  play.fail_metadata = fail_metadata
  Supply::Client.test_client = play
  Fastlane::Actions.lane_context.clear
  # The action also discovers binaries from previous Gradle actions.
  Fastlane::Actions.lane_context[Fastlane::Actions::SharedValues::GRADLE_AAB_OUTPUT_PATH] = File.join(root, "ambient.aab") if lane == :listing
  actual_error = nil
  begin
    ReleaseLane.new(root, actual_events, &build).runner.execute(lane, :android, options)
  rescue StandardError => failure
    actual_error = failure.message
  end
  abort "FAIL #{lane}: expected error #{error.inspect}, got #{actual_error.inspect}" unless error ? actual_error&.include?(error) : actual_error.nil?
  abort "FAIL #{lane}: expected actions #{events.inspect}, got #{actual_events.inspect}" unless actual_events == events
  if actual_events.include?(:metadata)
    expected = %w[title short_description full_description].map { |field| File.read("#{root}/fastlane/metadata/android/sr/#{field}.txt") }
    abort "FAIL generated Serbian metadata not uploaded" unless play.metadata == expected
  end
ensure
  Supply::Client.test_client = nil
end

project = File.expand_path("..", __dir__)
EXPECTED_PACKAGE = "com.serbiaOpenData.udahni"
ASO_APP = "udahni"
Dir.mktmpdir("production-lane-test") do |root|
  FileUtils.mkdir_p(["#{root}/fastlane/metadata/android/sr/changelogs", "#{root}/scripts", "#{root}/aso", "#{root}/assets/screenshots/store/phone"])
  %w[fastlane/Fastfile scripts/check-release.rb scripts/sync-play-metadata.sh aso/sr.json aso/sr-full-description.txt].each do |path|
    FileUtils.cp("#{project}/#{path}", "#{root}/#{path}")
  end
  File.write("#{root}/pubspec.yaml", "version: 1.2.3+7\n")
  File.write("#{root}/.gitignore", "/build/\n/android/key.properties\n")
  File.write("#{root}/ambient.aab", "must never upload")
  File.write("#{root}/assets/screenshots/store/phone/01.png", "image fixture")
  FileUtils.mkdir_p("#{root}/fastlane/metadata/android/sr/images")
  File.write("#{root}/fastlane/metadata/android/sr/images/icon.png", "icon fixture")
  tool = File.join(root, "scripts/aso-fixture")
  File.write(tool, <<~SCRIPT)
    #!/usr/bin/env ruby
    expected = [#{ASO_APP.inspect}, "--app-dir", #{root.inspect}]
    expected += ["--locale", "sr", "--fields", "title", "short_description", "full_description"] if ARGV.first == "check"
    abort "Unexpected ASO arguments: \#{ARGV.inspect}" unless %w[check check-sources].include?(ARGV.first) && ARGV.drop(1) == expected
    abort "Rejected \#{ARGV.first} fixture" if ENV["TEST_ASO_FAIL"] == ARGV.first
  SCRIPT
  File.chmod(0o755, tool)
  ENV["ASO_TOOL"] = tool
  Dir.chdir(root) do
    git("init", "-q", "-b", "main")
    git("config", "user.name", "Release lane test")
    git("config", "user.email", "release-lane@example.invalid")
    git("add", ".")
    git("-c", "commit.gpgsign=false", "commit", "-qm", "Prepare release version")
    incomplete = git("rev-parse", "HEAD")
    File.write("fastlane/metadata/android/sr/changelogs/6.txt", "Previous release notes must stay unchanged.\n")
    File.write("fastlane/metadata/android/sr/changelogs/7.txt", "Ispravke i poboljšanja aplikacije.\n")
    # Generate and commit metadata so release provenance checks see a clean checkout.
    output, status = Open3.capture2e("./scripts/sync-play-metadata.sh")
    abort output unless status.success?
    git("add", ".")
    git("-c", "commit.gpgsign=false", "commit", "-qm", "Add Serbian release notes and metadata")
    commit = git("rev-parse", "HEAD")
    git("-c", "tag.gpgSign=false", "tag", "-a", "v1.2.3+7", "-m", "Release 1.2.3+7")
    options = {version: "1.2.3+7"}
    checks = [:check, :check_sources, :sync]
    metadata = [:listing, :metadata, :icon, :clear_screenshots, :phoneScreenshots]
    production = [:verify, :build, :verify] + checks + [:begin, :bundle, :tracks, :track_update, :tracks] + metadata + [:changelog, :commit]
    listing = checks + [:begin, :read_versions, :abort, :begin, :tracks] + metadata + [:commit]

    # A normal metadata-only upload must work without caller-supplied version codes, even with two releases.
    run_lane(root, :listing, {}, events: listing)
    ENV["SUPPLY_AAB"] = File.join(root, "ambient.aab")
    ENV["SUPPLY_VERSION_CODE"] = "999"
    run_lane(root, :listing, {}, events: listing)
    ENV.delete("SUPPLY_AAB")
    ENV["SUPPLY_AAB_PATHS"] = File.join(root, "ambient.aab")
    run_lane(root, :listing, {}, events: listing)
    ENV.delete("SUPPLY_AAB_PATHS")
    ENV.delete("SUPPLY_VERSION_CODE")
    ENV["SUPPLY_TRACK_PROMOTE_TO"] = "beta"
    run_lane(root, :listing, {}, error: "SUPPLY_TRACK_PROMOTE_TO")
    ENV.delete("SUPPLY_TRACK_PROMOTE_TO")
    run_lane(root, :listing, {}, version_codes: [], error: "No active production release", events: checks + [:begin, :read_versions, :abort])

    run_lane(root, :production, {}, error: "version")
    run_lane(root, :production, {version: "1.2.4+8"}, error: "Cannot resolve release commit", events: [:verify])
    run_lane(root, :production, {version: "1.2.3"}, error: "positive build number", events: [:verify])
    File.write("source.txt", "uncommitted source\n")
    run_lane(root, error: "uncommitted or untracked", events: [:verify])
    File.delete("source.txt")
    run_lane(root, events: production)
    ENV["SUPPLY_SKIP_UPLOAD_AAB"] = "true"
    ENV["SUPPLY_SKIP_UPLOAD_CHANGELOGS"] = "true"
    run_lane(root, events: production)
    ENV.delete("SUPPLY_SKIP_UPLOAD_AAB")
    ENV.delete("SUPPLY_SKIP_UPLOAD_CHANGELOGS")

    [:production, :listing].each do |lane|
      prefix = lane == :production ? [:verify, :build, :verify] : []
      ENV.delete("ASO_TOOL")
      run_lane(root, lane, options, error: "Set ASO_TOOL", events: prefix)
      ENV["ASO_TOOL"] = "#{root}/missing-aso"
      run_lane(root, lane, options, error: "does not point to a file", events: prefix)
      ENV["ASO_TOOL"] = tool
      ENV["TEST_ASO_FAIL"] = "check"
      run_lane(root, lane, options, error: "Rejected check fixture", events: prefix + [:check])
      ENV["TEST_ASO_FAIL"] = "check-sources"
      run_lane(root, lane, options, error: "Rejected check-sources fixture", events: prefix + [:check, :check_sources])
      ENV.delete("TEST_ASO_FAIL")
    end
    File.rename("aso/sr-full-description.txt", "aso/sr-full-description.hidden")
    run_lane(root, :listing, {}, error: "sr-full-description.txt", events: checks)
    File.rename("aso/sr-full-description.hidden", "aso/sr-full-description.txt")
    run_lane(root, :listing, {}, fail_metadata: true, error: "Rejected metadata fixture", events: checks + [:begin, :read_versions, :abort, :begin, :tracks, :listing])
    run_lane(root, error: "Build fixture failed", events: [:verify, :build]) { raise "Build fixture failed" }
    run_lane(root, error: "uncommitted or untracked", events: [:verify, :build, :verify]) { File.write("source.txt", "build changed source\n") }
    File.delete("source.txt")
    run_lane(root, error: "Release commit changed", events: [:verify, :build, :verify]) { git("tag", "-f", "v1.2.3+7", incomplete) }
    run_lane(root, error: "Release commit changed", events: [:verify])
    git("tag", "-f", "v1.2.3+7", commit)
    run_lane(root, error: "Checkout HEAD does not match", events: [:verify, :build, :verify]) { git("checkout", "-q", "--detach", incomplete) }
  end
end
puts "PASS real Fastlane #{Fastlane::VERSION}: production provenance, both listing gates, metadata-only upload and failure boundaries (no network)"
