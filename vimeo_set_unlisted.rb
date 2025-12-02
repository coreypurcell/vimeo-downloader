#!/usr/bin/env ruby

require 'net/http'
require 'json'
require 'uri'
require 'openssl'

class VimeoPrivacyManager
  API_BASE = 'https://api.vimeo.com'

  def initialize(access_token)
    @access_token = access_token
  end

  def set_all_to_unlisted(dry_run: false)
    puts "Fetching your videos from Vimeo..."
    videos = fetch_all_videos

    private_videos = videos.select { |v| v['privacy']['view'] == 'disable' }

    puts "Found #{videos.length} total video(s)"
    puts "Found #{private_videos.length} private video(s) (privacy: disable)\n\n"

    if private_videos.empty?
      puts "No private videos to update!"
      return
    end

    if dry_run
      puts "DRY RUN - Would update these videos to unlisted:"
      private_videos.each do |video|
        puts "  - #{video['name']} (#{video['link']})"
      end
      puts "\nRun without --dry-run to actually update the videos."
      return
    end

    puts "Updating #{private_videos.length} videos to unlisted...\n\n"

    private_videos.each_with_index do |video, index|
      puts "[#{index + 1}/#{private_videos.length}] #{video['name']}"

      begin
        update_privacy(video['uri'], 'unlisted')
        puts "  ✓ Updated to unlisted"
      rescue => e
        puts "  ✗ Failed: #{e.message}"
      end
    end

    puts "\n✓ All updates complete!"
  end

  def restore_all_to_private(dry_run: false)
    puts "Fetching your videos from Vimeo..."
    videos = fetch_all_videos

    unlisted_videos = videos.select { |v| v['privacy']['view'] == 'unlisted' }

    puts "Found #{videos.length} total video(s)"
    puts "Found #{unlisted_videos.length} unlisted video(s)\n\n"

    if unlisted_videos.empty?
      puts "No unlisted videos to restore!"
      return
    end

    if dry_run
      puts "DRY RUN - Would restore these videos to private:"
      unlisted_videos.each do |video|
        puts "  - #{video['name']} (#{video['link']})"
      end
      puts "\nRun without --dry-run to actually restore the videos."
      return
    end

    puts "Restoring #{unlisted_videos.length} videos to private...\n\n"

    unlisted_videos.each_with_index do |video, index|
      puts "[#{index + 1}/#{unlisted_videos.length}] #{video['name']}"

      begin
        update_privacy(video['uri'], 'disable')
        puts "  ✓ Restored to private"
      rescue => e
        puts "  ✗ Failed: #{e.message}"
      end
    end

    puts "\n✓ All restorations complete!"
  end

  private

  def fetch_all_videos
    videos = []
    page = 1
    per_page = 50

    loop do
      uri = URI("#{API_BASE}/me/videos?page=#{page}&per_page=#{per_page}")
      response = make_request(uri)
      data = JSON.parse(response.body)

      break if data['data'].empty?

      videos.concat(data['data'])

      break if data['paging']['next'].nil?

      page += 1
    end

    videos
  end

  def update_privacy(video_uri, privacy_setting)
    uri = URI("#{API_BASE}#{video_uri}")

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE

    request = Net::HTTP::Patch.new(uri)
    request['Authorization'] = "Bearer #{@access_token}"
    request['Accept'] = 'application/vnd.vimeo.*+json;version=3.4'
    request['Content-Type'] = 'application/json'

    request.body = {
      privacy: {
        view: privacy_setting
      }
    }.to_json

    response = http.request(request)

    unless response.is_a?(Net::HTTPSuccess)
      raise "API request failed: #{response.code} - #{response.body}"
    end

    response
  end

  def make_request(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE

    request = Net::HTTP::Get.new(uri)
    request['Authorization'] = "Bearer #{@access_token}"
    request['Accept'] = 'application/vnd.vimeo.*+json;version=3.4'

    response = http.request(request)

    unless response.is_a?(Net::HTTPSuccess)
      raise "API request failed: #{response.code} - #{response.body}"
    end

    response
  end
end

if __FILE__ == $0
  if ARGV.empty?
    puts "Usage: ruby vimeo_set_unlisted.rb <ACCESS_TOKEN> [--dry-run] [--restore]"
    puts ""
    puts "Options:"
    puts "  (no flags)   - Set all private videos to unlisted"
    puts "  --dry-run    - Show what would be changed without actually changing"
    puts "  --restore    - Restore all unlisted videos back to private"
    puts ""
    puts "Examples:"
    puts "  ruby vimeo_set_unlisted.rb YOUR_TOKEN --dry-run"
    puts "  ruby vimeo_set_unlisted.rb YOUR_TOKEN"
    puts "  ruby vimeo_set_unlisted.rb YOUR_TOKEN --restore"
    exit 1
  end

  access_token = ARGV[0]
  dry_run = ARGV.include?('--dry-run')
  restore = ARGV.include?('--restore')

  begin
    manager = VimeoPrivacyManager.new(access_token)

    if restore
      manager.restore_all_to_private(dry_run: dry_run)
    else
      manager.set_all_to_unlisted(dry_run: dry_run)
    end
  rescue => e
    puts "\n✗ Error: #{e.message}"
    exit 1
  end
end
