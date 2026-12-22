# frozen_string_literal: true

require 'tmpdir'
require 'fileutils'

# The pictures the MCP tools draw, kept on the server behind a short link that outlives the agent's own cache.
RSpec.describe Mcp::ImageStore do
  let(:png) { "\x89PNG\r\n\x1a\npicture".b }
  let(:dir) { Dir.mktmpdir('cbgp-image-store') }
  let(:now) { Time.utc(2026, 12, 22, 12) }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with('APP_BASE_URL').and_return('https://staff.example.org/')
    allow(ENV).to receive(:[]).with('MCP_IMAGE_DIR').and_return(dir)
    described_class.instance_variable_set(:@pruned_at, nil)
  end

  after { FileUtils.rm_rf(dir) }

  def key_of(url)
    url[%r{/mcp/images/(.+)\.png\z}, 1]
  end

  describe '.save' do
    it 'keeps the picture under a random UUID and gives a short link on the public address' do
      url = described_class.save(png, now: now)
      expect(url).to match(%r{\Ahttps://staff\.example\.org/mcp/images/\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\.png\z})
      expect(url.length).to be < 100 # short enough for an agent to copy without garbling it
      expect(File.binread(File.join(dir, "#{key_of(url)}.png"))).to eq(png)
      expect(Dir.children(dir)).to eq(["#{key_of(url)}.png"]) # no temporary file left behind
    end

    it 'never gives the same link twice' do
      expect(described_class.save(png, now: now)).not_to eq(described_class.save(png, now: now))
    end

    it 'creates the folder if it is missing' do
      allow(ENV).to receive(:[]).with('MCP_IMAGE_DIR').and_return(File.join(dir, 'new'))
      expect(described_class.save(png, now: now)).to be_a(String)
    end

    it 'gives no link, and raises an alert, without a public address (a localhost link would be useless)' do
      allow(ENV).to receive(:[]).with('APP_BASE_URL').and_return(nil)
      expect(CBGP::FailureAlerts).to receive(:report).with(hash_including(what: /could not be kept/))
      expect { expect(described_class.save(png, now: now)).to be_nil }.to output(/APP_BASE_URL is not set/).to_stderr
      expect(Dir.children(dir)).to be_empty
    end

    it 'gives no link, and raises an alert, when the folder cannot be written' do
      allow(File).to receive(:binwrite).and_raise(Errno::EACCES)
      expect(CBGP::FailureAlerts).to receive(:report).with(hash_including(details: array_including(/not writable \(EACCES\)/)))
      expect { expect(described_class.save(png, now: now)).to be_nil }.to output(/not writable/).to_stderr
    end
  end

  describe '.find' do
    it 'finds a kept picture by its key' do
      key = key_of(described_class.save(png, now: now))
      expect(File.binread(described_class.find(key, now: now))).to eq(png)
    end

    it 'says missing for an unknown key, or anything that is not a UUID' do
      expect(described_class.find('00000000-0000-0000-0000-000000000000', now: now)).to eq(:missing)
      expect(described_class.find('../../etc/passwd', now: now)).to eq(:missing)
      expect(described_class.find(nil, now: now)).to eq(:missing)
    end

    it 'says expired, and deletes it, once a picture is older than a year' do
      key = key_of(described_class.save(png, now: now))
      path = File.join(dir, "#{key}.png")
      FileUtils.touch(path, mtime: now - (366 * 86_400))
      expect(described_class.find(key, now: now)).to eq(:expired)
      expect(File.exist?(path)).to be(false)
    end

    it 'still serves a picture just under a year old' do
      key = key_of(described_class.save(png, now: now))
      FileUtils.touch(File.join(dir, "#{key}.png"), mtime: now - (364 * 86_400))
      expect(described_class.find(key, now: now)).to end_with("#{key}.png")
    end
  end

  describe '.prune' do
    it 'deletes pictures older than a year when a new one is saved, and keeps the rest' do
      old = File.join(dir, "#{SecureRandom.uuid}.png")
      young = File.join(dir, "#{SecureRandom.uuid}.png")
      [old, young].each { |p| File.binwrite(p, png) }
      FileUtils.touch(old, mtime: now - (400 * 86_400))
      FileUtils.touch(young, mtime: now - (10 * 86_400))
      described_class.save(png, now: now)
      expect(File.exist?(old)).to be(false)
      expect(File.exist?(young)).to be(true)
    end

    it 'runs at most once an hour' do
      described_class.prune(now)
      old = File.join(dir, "#{SecureRandom.uuid}.png")
      File.binwrite(old, png)
      FileUtils.touch(old, mtime: now - (400 * 86_400))
      described_class.prune(now + 60)
      expect(File.exist?(old)).to be(true)
      described_class.prune(now + 3601)
      expect(File.exist?(old)).to be(false)
    end
  end

  describe '.path?' do
    it 'matches only a picture link, whole' do
      expect(described_class.path?("/mcp/images/#{SecureRandom.uuid}.png")).to be(true)
      expect(described_class.path?('/mcp/images/not-a-uuid.png')).to be(false)
      expect(described_class.path?("/mcp/images/#{SecureRandom.uuid}.png/../../cbgp/dashboard")).to be(false)
      expect(described_class.path?("/x/mcp/images/#{SecureRandom.uuid}.png")).to be(false)
      expect(described_class.path?('/mcp')).to be(false)
    end
  end

  describe '.deliver' do
    it 'gives the link and no image when the picture was kept' do
      url, image = described_class.deliver(png)
      expect(url).to start_with('https://staff.example.org/mcp/images/')
      expect(image).to be_nil
    end

    it 'gives the image block instead when it could not be kept' do
      allow(ENV).to receive(:[]).with('APP_BASE_URL').and_return('')
      allow(CBGP::FailureAlerts).to receive(:report)
      url, image = nil
      expect { url, image = described_class.deliver(png) }.to output.to_stderr
      expect(url).to be_nil
      expect(image).to eq(type: 'image', data: Base64.strict_encode64(png), mimeType: 'image/png')
    end

    it 'gives nothing without a picture' do
      expect(described_class.deliver(nil)).to eq([nil, nil])
    end
  end

  it 'tells the model to show the link as a markdown image, copied exactly' do
    note = described_class.link_note('https://x.org/mcp/images/k.png', 'Timeline')
    expect(note).to include('![Timeline](https://x.org/mcp/images/k.png)', 'exactly', '1 year')
  end
end
