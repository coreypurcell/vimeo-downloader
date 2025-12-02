#!/usr/bin/env ruby

require 'net/http'
require 'json'
require 'uri'
require 'fileutils'
require 'date'
require 'openssl'

class VimeoAPIDownloader
  API_BASE = 'https://api.vimeo.com'

  def initialize(access_token)
    @access_token = access_token
    @download_dir = 'vimeo_downloads'
  end

  def download_all_videos
    puts "Fetching your videos from Vimeo..."
    videos = fetch_all_videos

    puts "Found #{videos.length} video(s) to download\n\n"

    videos.each_with_index do |video, index|
      puts "[#{index + 1}/#{videos.length}] Processing: #{video['name']}"
      download_video(video)
    end

    puts "\n✓ All downloads complete!"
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

  def download_video(video)
    title = sanitize_filename(video['name'])
    uploaded_time = DateTime.parse(video['created_time'])
    date_folder = uploaded_time.strftime('%Y-%m-%d')
    player_url = video['player_embed_url']

    target_dir = File.join(@download_dir, date_folder)
    FileUtils.mkdir_p(target_dir)

    if Dir.glob(File.join(target_dir, "#{title}.*")).any?
      puts "  ↷ Already exists, skipping"
      return
    end

    puts "  ↓ Extracting download URL..."

    download_url = get_download_url(player_url)

    unless download_url
      puts "  ⚠ Could not extract download URL"
      return
    end

    filename = "#{title}.mp4"
    filepath = File.join(target_dir, filename)

    puts "  ↓ Downloading..."
    download_file(download_url, filepath)

    File.utime(uploaded_time.to_time, uploaded_time.to_time, filepath)

    puts "  ✓ Complete"
  end

  def get_download_url(player_url)
    uri = URI(player_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE

    request = Net::HTTP::Get.new(uri.request_uri)
    response = http.request(request)

    return nil unless response.is_a?(Net::HTTPSuccess)

    html = response.body

    start_match = html.match(/window\.playerConfig\s*=\s*/)
    return nil unless start_match

    begin
      start_pos = start_match.end(0)

      bracket_count = 0
      end_pos = start_pos
      in_string = false
      escape_next = false

      html[start_pos..-1].each_char.with_index(start_pos) do |char, idx|
        if escape_next
          escape_next = false
          next
        end

        if char == '\\'
          escape_next = true
          next
        end

        if char == '"' && !escape_next
          in_string = !in_string
          next
        end

        next if in_string

        if char == '{'
          bracket_count += 1
        elsif char == '}'
          bracket_count -= 1
          if bracket_count == 0
            end_pos = idx + 1
            break
          end
        end
      end

      config_str = html[start_pos...end_pos]
      config_str.gsub!(/\\u0026/, '&')

      config = JSON.parse(config_str)

      progressive_files = config.dig('request', 'files', 'progressive')
      return nil unless progressive_files && !progressive_files.empty?

      best_file = progressive_files.max_by { |f| f['width'].to_i * f['height'].to_i }
      best_file['url']
    rescue JSON::ParserError => e
      puts "  ⚠ JSON parse error: #{e.message}"
      nil
    end
  end

  def download_file(url, filepath)
    uri = URI(url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_NONE

    request = Net::HTTP::Get.new(uri.request_uri)

    http.request(request) do |response|
      unless response.is_a?(Net::HTTPSuccess)
        puts "  ⚠ Download failed: HTTP #{response.code}"
        return
      end

      total_size = response['content-length'].to_i
      downloaded = 0

      File.open(filepath, 'wb') do |file|
        response.read_body do |chunk|
          file.write(chunk)
          downloaded += chunk.size

          if total_size > 0
            percent = (downloaded.to_f / total_size * 100).round(1)
            print "\r  Progress: #{percent}%"
          end
        end
      end
      print "\r" + " " * 50 + "\r"
    end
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

  def sanitize_filename(filename)
    filename.gsub(/[^\w\s\-.]/, '_').gsub(/\s+/, '_').strip[0, 200]
  end
end

if __FILE__ == $0
  if ARGV.empty?
    puts "Usage: ruby vimeo_api_downloader.rb <ACCESS_TOKEN>"
    puts ""
    puts "This script downloads all your Vimeo videos using direct API access."
    puts "Videos must be set to unlisted or public for this to work."
    puts ""
    puts "If videos are private, run vimeo_set_unlisted.rb first."
    exit 1
  end

  access_token = ARGV[0]

  begin
    downloader = VimeoAPIDownloader.new(access_token)
    downloader.download_all_videos
  rescue => e
    puts "\n✗ Error: #{e.message}"
    puts e.backtrace.first(5)
    exit 1
  end
end
