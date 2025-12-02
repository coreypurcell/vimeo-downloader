# Vimeo Downloader

Download all your Vimeo videos using the Vimeo API, without needing cookies or yt-dlp.

## Features

- Downloads all videos from your Vimeo account
- Preserves original video titles and upload dates
- Organizes videos into folders by upload date (YYYY-MM-DD)
- Sets file timestamps to match original upload dates
- Downloads highest quality available (up to 1080p)
- No external dependencies - pure Ruby with standard library
- No cookies or browser automation required

## Requirements

- Ruby 3.0+
- Vimeo API access token with the following scopes:
  - `private` - to access your private videos
  - `edit` - to change video privacy settings (if using unlisted script)
  - `video_files` - to access video metadata

## Getting a Vimeo API Token

1. Go to https://developer.vimeo.com/apps
2. Create a new app (or use an existing one)
3. Generate a personal access token with the required scopes
4. Copy the token for use with the scripts

## Usage

### Option 1: Download Private Videos (Recommended)

If your videos are private, you need to temporarily set them to unlisted:

```bash
# 1. Set all private videos to unlisted
ruby vimeo_set_unlisted.rb YOUR_ACCESS_TOKEN

# 2. Download all videos
ruby vimeo_api_downloader.rb YOUR_ACCESS_TOKEN

# 3. (Optional) Restore videos to private
ruby vimeo_set_unlisted.rb YOUR_ACCESS_TOKEN --restore
```

### Option 2: Download Already Unlisted/Public Videos

If your videos are already unlisted or public:

```bash
ruby vimeo_api_downloader.rb YOUR_ACCESS_TOKEN
```

## Scripts

### vimeo_api_downloader.rb

Downloads all videos from your Vimeo account.

**Features:**
- Extracts direct download URLs from Vimeo's player config
- Downloads highest quality MP4 available
- Shows progress for each download
- Skips already downloaded videos
- Organizes by upload date

**Output structure:**
```
vimeo_downloads/
├── 2024-01-15/
│   ├── Video_Title_1.mp4
│   └── Video_Title_2.mp4
├── 2024-02-20/
│   └── Another_Video.mp4
└── ...
```

### vimeo_set_unlisted.rb

Changes privacy settings for your videos.

**Commands:**
```bash
# Show what would change (dry run)
ruby vimeo_set_unlisted.rb YOUR_TOKEN --dry-run

# Set all private videos to unlisted
ruby vimeo_set_unlisted.rb YOUR_TOKEN

# Restore all unlisted videos to private
ruby vimeo_set_unlisted.rb YOUR_TOKEN --restore
```

## How It Works

1. Uses Vimeo API to list all videos in your account
2. For each video, fetches the player embed page
3. Extracts the player configuration JSON from the HTML
4. Finds progressive download URLs (direct MP4 links)
5. Downloads the highest quality version
6. Sets file modification time to match upload date

## Privacy & Security

- All API calls are made directly to Vimeo
- No third-party services involved
- Access token is only used for Vimeo API authentication
- Videos are downloaded directly from Vimeo's CDN

## Troubleshooting

**"No download available for this video"**
- Video must be set to unlisted or public
- Run `vimeo_set_unlisted.rb` first if videos are private

**"API request failed: 429"**
- Rate limit hit - wait 60 seconds and try again
- Script automatically handles rate limiting

**"Could not extract download URL"**
- Video may still be processing on Vimeo
- Try again later

## License

MIT

## Contributing

Contributions welcome! Please open an issue or pull request.
