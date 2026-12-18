# frozen_string_literal: true

# lib/debug_log.rb: development output (form contents, DNIs among them) stays
# out of a production server's log unless CBGP_DEBUG asks for it.
RSpec.describe 'debug_log' do
  around do |example|
    saved = ENV.to_h.slice('CBGP_DEBUG', 'RACK_ENV')
    example.run
  ensure
    %w[CBGP_DEBUG RACK_ENV].each { |k| saved.key?(k) ? ENV[k] = saved[k] : ENV.delete(k) }
  end

  it 'is silent in production' do
    ENV['RACK_ENV'] = 'production'
    ENV.delete('CBGP_DEBUG')
    expect { debug_log('PARAMS: 00000000T') }.not_to output.to_stderr
  end

  it 'writes in production when CBGP_DEBUG is on' do
    ENV['RACK_ENV'] = 'production'
    ENV['CBGP_DEBUG'] = 'true'
    expect { debug_log('x') }.to output("x\n").to_stderr
  end

  it 'writes in development unless CBGP_DEBUG turns it off' do
    ENV['RACK_ENV'] = 'development'
    ENV.delete('CBGP_DEBUG')
    expect { debug_log('x') }.to output("x\n").to_stderr
    ENV['CBGP_DEBUG'] = '0'
    expect { debug_log('x') }.not_to output.to_stderr
  end
end
